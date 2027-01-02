import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../app_version.dart';
import 'models.dart';

/// A newer GitHub release that can be downloaded and installed in place.
class AppUpdate {
  final String version;
  final String tag;
  final String notes;
  final String releaseUrl;
  final String apkUrl;
  final String apkName;
  final int apkSize;
  final String? sha256;
  final DateTime? publishedAt;

  const AppUpdate({
    required this.version,
    required this.tag,
    required this.notes,
    required this.releaseUrl,
    required this.apkUrl,
    required this.apkName,
    required this.apkSize,
    this.sha256,
    this.publishedAt,
  });
}

class UpdateException implements Exception {
  final String message;
  const UpdateException(this.message);

  @override
  String toString() => message;
}

/// Parses `v1.2.3` (or `1.2.3`, `v1.2.3-beta`) into numeric parts.
List<int>? parseVersion(String raw) {
  var value = raw.trim();
  if (value.startsWith('v') || value.startsWith('V')) value = value.substring(1);
  final match = RegExp(r'^(\d+)\.(\d+)(?:\.(\d+))?').firstMatch(value);
  if (match == null) return null;
  return [
    int.parse(match.group(1)!),
    int.parse(match.group(2)!),
    int.parse(match.group(3) ?? '0'),
  ];
}

/// Returns true when [candidate] is a newer semantic version than [current].
bool isNewerVersion(String candidate, String current) {
  final a = parseVersion(candidate);
  final b = parseVersion(current);
  if (a == null || b == null) return false;
  for (var i = 0; i < 3; i++) {
    if (a[i] != b[i]) return a[i] > b[i];
  }
  return false;
}

/// How long tapping Later on the automatic update prompt keeps the same
/// version quiet before it is offered again on a later app open.
const Duration kUpdateSnoozeDuration = Duration(hours: 24);

/// True when [version] was dismissed with Later less than 24 hours ago.
bool isUpdateSnoozed(AppSettings settings, String version, {DateTime? now}) {
  if (settings.updateSkippedVersion != version) return false;
  final skipped = DateTime.tryParse(settings.updateSkippedAt ?? '');
  if (skipped == null) return false;
  final elapsed = (now ?? DateTime.now()).toUtc().difference(skipped.toUtc());
  return !elapsed.isNegative && elapsed < kUpdateSnoozeDuration;
}

String formatBytes(int bytes) {
  if (bytes <= 0) return '0 MB';
  final mb = bytes / (1024 * 1024);
  if (mb >= 10) return '${mb.toStringAsFixed(0)} MB';
  return '${mb.toStringAsFixed(1)} MB';
}

class UpdateService {
  static const String _channelName = 'monee/updater';

  /// Checks the latest GitHub release and returns it only when it is newer
  /// than the running build, otherwise returns null.
  Future<AppUpdate?> checkForUpdate() async {
    final latest = await fetchLatest();
    if (latest == null) return null;
    return isNewerVersion(latest.version, kAppVersion) ? latest : null;
  }

  /// Fetches the latest published GitHub release with an APK asset.
  Future<AppUpdate?> fetchLatest() async {
    final client = http.Client();
    try {
      final response = await client
          .get(
            Uri.parse('https://api.github.com/repos/$kGitHubRepo/releases/latest'),
            headers: const {
              'Accept': 'application/vnd.github+json',
              'X-GitHub-Api-Version': '2022-11-28',
              'User-Agent': 'Monee/$kAppVersion',
            },
          )
          .timeout(const Duration(seconds: 18));
      if (response.statusCode == 404) return null;
      if (response.statusCode == 403) {
        throw const UpdateException('GitHub is rate-limiting update checks. Try again in a little while.');
      }
      if (response.statusCode != 200) {
        throw UpdateException('GitHub returned ${response.statusCode}. Try again shortly.');
      }
      final data = jsonDecode(response.body);
      if (data is! Map<String, dynamic>) {
        throw const UpdateException('Unexpected response while checking for updates.');
      }
      if (data['draft'] == true || data['prerelease'] == true) return null;
      final tag = (data['tag_name'] ?? '').toString().trim();
      final parts = parseVersion(tag);
      if (parts == null) return null;
      final version = '${parts[0]}.${parts[1]}.${parts[2]}';

      Map<String, dynamic>? apk;
      final assets = data['assets'];
      if (assets is List) {
        for (final raw in assets) {
          if (raw is! Map) continue;
          final asset = Map<String, dynamic>.from(raw);
          final name = (asset['name'] ?? '').toString().toLowerCase();
          if (!name.endsWith('.apk')) continue;
          if (apk == null || name.startsWith('monee-')) apk = asset;
        }
      }
      if (apk == null) return null;
      final url = (apk['browser_download_url'] ?? '').toString();
      if (url.isEmpty) return null;

      String? sha256;
      final digest = apk['digest']?.toString() ?? '';
      if (digest.startsWith('sha256:')) sha256 = digest.substring(7);

      final rawNotes = (data['body'] ?? '').toString().trim();
      final published = DateTime.tryParse((data['published_at'] ?? '').toString());
      return AppUpdate(
        version: version,
        tag: tag,
        notes: rawNotes,
        releaseUrl: (data['html_url'] ?? 'https://github.com/$kGitHubRepo/releases/tag/$tag').toString(),
        apkUrl: url,
        apkName: (apk['name'] ?? 'Monee-$tag.apk').toString(),
        apkSize: (apk['size'] as num?)?.toInt() ?? 0,
        sha256: sha256,
        publishedAt: published,
      );
    } on UpdateException {
      rethrow;
    } on TimeoutException {
      throw const UpdateException('The update check timed out. Check your connection and try again.');
    } on SocketException {
      throw const UpdateException('No connection. Connect to the internet and try again.');
    } on http.ClientException {
      throw const UpdateException('Network error while checking for updates. Try again.');
    } on FormatException {
      throw const UpdateException('Could not read the update information from GitHub.');
    } finally {
      client.close();
    }
  }

  /// Downloads the release APK into the app cache, reporting progress as
  /// (received bytes, total bytes). Returns the downloaded file.
  Future<File> downloadUpdate(
    AppUpdate update, {
    required void Function(int received, int total) onProgress,
  }) async {
    final tmp = await getTemporaryDirectory();
    final file = File(p.join(tmp.path, 'monee-update-${update.version}.apk'));
    try {
      if (await file.exists()) await file.delete();
    } catch (_) {}
    final client = http.Client();
    IOSink? sink;
    try {
      final request = http.Request('GET', Uri.parse(update.apkUrl))
        ..headers['User-Agent'] = 'Monee/$kAppVersion';
      final response = await client.send(request).timeout(const Duration(seconds: 30));
      if (response.statusCode != 200) {
        throw UpdateException('Download failed (HTTP ${response.statusCode}). Try again.');
      }
      final total = response.contentLength ?? update.apkSize;
      final out = file.openWrite();
      sink = out;
      var received = 0;
      var lastReport = DateTime.fromMillisecondsSinceEpoch(0);
      await for (final chunk in response.stream.timeout(const Duration(seconds: 30), onTimeout: (s) => s.addError(TimeoutException('Download timed out')))) {
        out.add(chunk);
        received += chunk.length;
        final now = DateTime.now();
        if (now.difference(lastReport).inMilliseconds >= 90) {
          lastReport = now;
          onProgress(received, total);
        }
      }
      await out.flush();
      await out.close();
      sink = null;
      onProgress(received, total);

      if (update.sha256 != null && update.sha256!.isNotEmpty) {
        final actual = (await sha256.bind(file.openRead()).first).toString();
        if (actual.toLowerCase() != update.sha256!.toLowerCase()) {
          try {
            await file.delete();
          } catch (_) {}
          throw const UpdateException('The downloaded file failed its integrity check. Please try again.');
        }
      }
      return file;
    } on UpdateException {
      rethrow;
    } on TimeoutException {
      try {
        if (sink != null) await sink.close();
        if (await file.exists()) await file.delete();
      } catch (_) {}
      throw const UpdateException('The download timed out. Check your connection and try again.');
    } on SocketException {
      try {
        if (sink != null) await sink.close();
        if (await file.exists()) await file.delete();
      } catch (_) {}
      throw const UpdateException('Connection lost while downloading. Try again.');
    } catch (_) {
      try {
        if (sink != null) await sink.close();
        if (await file.exists()) await file.delete();
      } catch (_) {}
      throw const UpdateException('Could not download the update. Please try again.');
    } finally {
      client.close();
    }
  }

  /// Hands the downloaded APK to Android's package installer.
  /// Returns `started`, `permission_required` or `failed:<reason>`.
  Future<String> installApk(String path) async {
    try {
      const channel = MethodChannel(_channelName);
      final result = await channel.invokeMethod<String>('installApk', {'path': path});
      return result ?? 'failed:no_response';
    } on PlatformException catch (e) {
      return 'failed:${e.message ?? 'platform_error'}';
    } on MissingPluginException {
      return 'failed:unsupported';
    }
  }
}
