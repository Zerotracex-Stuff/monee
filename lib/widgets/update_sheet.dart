import 'dart:io';

import 'package:flutter/material.dart';

import '../app_version.dart';
import '../data/app_state.dart';
import '../data/update_service.dart';
import '../theme/app_theme.dart';
import 'ui.dart';

/// Test hook replacing the live GitHub check used by the automatic prompt.
Future<AppUpdate?> Function()? autoUpdateChecker;

/// Quiet delay after a cold open before the automatic update check runs.
Duration autoUpdatePromptDelay = const Duration(milliseconds: 1500);

/// Opens the manual update sheet: checks GitHub Releases, shows release notes
/// and downloads + launches the APK installer when a newer version exists.
Future<void> showUpdateSheet(BuildContext context) {
  return showGlassSheet<void>(context, (_) => const _UpdateSheet());
}

/// Opens the already-fetched update sheet shown on app open. Closing it in any
/// way (Later, back or swipe down) snoozes this version for 24 hours.
Future<void> showAvailableUpdateSheet(
  BuildContext context,
  AppState app,
  AppUpdate update,
) async {
  await showGlassSheet<void>(
    context,
    (_) => _UpdateSheet(initialUpdate: update, auto: true),
  );
  if (!context.mounted) return;
  await app.updateSettings(app.settings.copyWith(
    updateSkippedVersion: update.version,
    updateSkippedAt: DateTime.now().toUtc().toIso8601String(),
  ));
}

/// Silently checks for a newer release and opens the dismissible update sheet
/// when one is available and not snoozed. Network failures stay silent.
Future<bool> maybeAutoPromptForUpdate(BuildContext context, AppState app) async {
  if (app.settings.demoMode || !app.unlocked) return false;
  AppUpdate? update;
  try {
    final checker = autoUpdateChecker;
    update = await (checker ?? () => UpdateService().checkForUpdate())();
  } catch (_) {
    return false;
  }
  if (update == null) return false;
  if (!isNewerVersion(update.version, kAppVersion)) return false;
  if (isUpdateSnoozed(app.settings, update.version)) return false;
  if (!context.mounted || !app.unlocked) return false;
  await showAvailableUpdateSheet(context, app, update);
  return true;
}

class _UpdateSheet extends StatefulWidget {
  final AppUpdate? initialUpdate;

  /// True for the dismissible prompt shown automatically on app open.
  final bool auto;

  const _UpdateSheet({this.initialUpdate, this.auto = false});

  @override
  State<_UpdateSheet> createState() => _UpdateSheetState();
}

class _UpdateSheetState extends State<_UpdateSheet> {
  final UpdateService _service = UpdateService();

  bool _checking = true;
  AppUpdate? _update;
  String? _error;
  bool _downloading = false;
  int _received = 0;
  int _total = 0;
  bool _installing = false;
  bool _needsPermission = false;
  File? _file;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialUpdate;
    if (widget.auto && initial != null) {
      _checking = false;
      _update = initial;
    } else {
      _check();
    }
  }

  Future<void> _check() async {
    if (_downloading) return;
    setState(() {
      _checking = true;
      _error = null;
      _update = null;
      _needsPermission = false;
      _file = null;
      _received = 0;
      _total = 0;
    });
    try {
      final update = await _service.checkForUpdate();
      if (!mounted) return;
      setState(() {
        _checking = false;
        _update = update;
      });
    } on UpdateException catch (e) {
      if (!mounted) return;
      setState(() {
        _checking = false;
        _error = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _checking = false;
        _error = 'Could not check for updates right now. Please try again.';
      });
    }
  }

  Future<void> _downloadAndInstall() async {
    final update = _update;
    if (update == null || _downloading || _installing) return;
    final existing = _file;
    if (existing != null && await existing.exists()) {
      await _install(existing);
      return;
    }
    Haptics.medium();
    setState(() {
      _downloading = true;
      _error = null;
      _needsPermission = false;
      _received = 0;
      _total = update.apkSize;
    });
    try {
      final file = await _service.downloadUpdate(
        update,
        onProgress: (received, total) {
          if (!mounted) return;
          setState(() {
            _received = received;
            if (total > 0) _total = total;
          });
        },
      );
      if (!mounted) return;
      setState(() {
        _file = file;
        _downloading = false;
      });
      await _install(file);
    } on UpdateException catch (e) {
      if (!mounted) return;
      setState(() {
        _downloading = false;
        _error = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _downloading = false;
        _error = 'Could not download the update. Please try again.';
      });
    }
  }

  Future<void> _install(File file) async {
    setState(() {
      _installing = true;
      _error = null;
    });
    final result = await _service.installApk(file.path);
    if (!mounted) return;
    if (result == 'started') {
      setState(() => _installing = false);
      Haptics.success();
    } else if (result == 'permission_required') {
      setState(() {
        _installing = false;
        _needsPermission = true;
      });
    } else {
      final reason = result.replaceFirst('failed:', '');
      setState(() {
        _installing = false;
        _error = reason == 'unsupported'
            ? 'In-app install is only available on Android.'
            : 'Could not open the installer. Try again, or download the APK from the GitHub release.';
      });
    }
  }

  String _cleanNotes(String raw) {
    final lines = raw
        .replaceAll('\r\n', '\n')
        .split('\n')
        .map((line) => line
            .replaceAll(RegExp(r'^#{1,6}\s*'), '')
            .replaceAll('**', '')
            .replaceAll('`', '')
            .trimRight())
        .where((line) => line.trim() != '---')
        .toList();
    final buffer = StringBuffer();
    for (final line in lines) {
      if (line.trim().isEmpty) {
        if (buffer.isNotEmpty && !buffer.toString().endsWith('\n\n')) buffer.write('\n');
        continue;
      }
      buffer.writeln(line.startsWith('- ') ? '• ${line.substring(2)}' : line);
    }
    return buffer.toString().trim();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHeader(
          title: widget.auto ? 'Update available' : 'Updates',
          subtitle: widget.auto
              ? 'Monee $kAppVersion → v${widget.initialUpdate?.version ?? _update?.version ?? ''}'
              : 'Monee $kAppVersion · build $kAppBuild',
          trailing: widget.auto
              ? null
              : GlassIconButton(
                  icon: Icons.refresh_rounded,
                  size: 40,
                  iconSize: 18,
                  tooltip: 'Check again',
                  onTap: _checking || _downloading || _installing ? null : _check,
                ),
        ),
        if (_checking)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 28),
            child: Column(
              children: [
                SizedBox(
                  width: 26,
                  height: 26,
                  child: CircularProgressIndicator(strokeWidth: 2.6, color: colors.primary),
                ),
                const SizedBox(height: 14),
                Text('Checking GitHub for the latest release…', textAlign: TextAlign.center, style: context.texts.bodySmall),
              ],
            ),
          )
        else if (_update == null)
          _StatusCard(
            icon: _error != null ? Icons.cloud_off_rounded : Icons.verified_rounded,
            color: _error != null ? MoneeColors.coral : MoneeColors.mintDeep,
            title: _error != null ? 'Update check failed' : 'You are up to date',
            message: _error ?? 'Monee $kAppVersion is the latest available version.',
          )
        else
          _buildUpdateAvailable(context, _update!),
        if (_error != null && _update != null) ...[
          const SizedBox(height: 12),
          Text(_error!, style: context.texts.bodySmall?.copyWith(color: MoneeColors.coral, height: 1.4)),
        ],
        const SizedBox(height: 14),
        if (_update != null) ...[
          if (_downloading) ...[
            const SizedBox(height: 2),
            _DownloadProgress(received: _received, total: _total),
            const SizedBox(height: 14),
          ] else if (_needsPermission) ...[
            _StatusCard(
              icon: Icons.install_mobile_rounded,
              color: MoneeColors.amber,
              title: 'Allow installs from Monee',
              message: 'In the screen that just opened, turn on "Allow from this source", then come back and tap Install update.',
            ),
            const SizedBox(height: 14),
          ],
          GradientButton(
            label: _downloading
                ? 'Downloading…'
                : _installing
                    ? 'Opening installer…'
                    : _file != null
                        ? 'Install update'
                        : 'Download & install v${_update!.version}',
            icon: _file != null ? Icons.install_mobile_rounded : Icons.system_update_rounded,
            loading: _downloading || _installing,
            onPressed: _downloading || _installing ? null : _downloadAndInstall,
          ),
          if (widget.auto) ...[
            const SizedBox(height: 10),
            SoftButton(
              key: const Key('update-later'),
              label: 'Later',
              onPressed: _downloading || _installing
                  ? null
                  : () => Navigator.of(context).pop(),
            ),
          ],
          const SizedBox(height: 10),
          Text(
            widget.auto
                ? 'Update now or skip — Monee keeps working either way. You can update anytime from Settings → About.'
                : 'Updates come straight from GitHub Releases, are signed with the same key as this build and install in place without losing your data.',
            textAlign: TextAlign.center,
            style: context.texts.bodySmall?.copyWith(fontSize: 11, height: 1.4),
          ),
        ] else if (_error != null) ...[
          GradientButton(
            label: 'Try again',
            icon: Icons.refresh_rounded,
            onPressed: _check,
          ),
        ],
      ],
    );
  }

  Widget _buildUpdateAvailable(BuildContext context, AppUpdate update) {
    final notes = _cleanNotes(update.notes);
    final colors = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GlassCard(
          radius: 22,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: colors.primary.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Icon(Icons.rocket_launch_rounded, size: 21, color: colors.primary),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                'Version ${update.version} is ready',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: context.texts.titleMedium,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: colors.primary.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(Radii.pill),
                              ),
                              child: Text(
                                'NEW',
                                style: context.texts.labelSmall?.copyWith(color: colors.primary, fontSize: 10, fontWeight: FontWeight.w800),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'You have $kAppVersion · ${update.apkSize > 0 ? formatBytes(update.apkSize) : 'APK'}',
                          style: context.texts.bodySmall?.copyWith(fontSize: 11.5),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (notes.isNotEmpty) ...[
                const SizedBox(height: 14),
                Divider(height: 1, color: context.hairline),
                const SizedBox(height: 12),
                Text('What\'s new', style: context.texts.labelSmall?.copyWith(color: colors.onSurfaceVariant)),
                const SizedBox(height: 6),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 208),
                  child: SingleChildScrollView(
                    child: Text(
                      notes,
                      style: context.texts.bodySmall?.copyWith(fontSize: 12, height: 1.5),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _StatusCard extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String message;

  const _StatusCard({
    required this.icon,
    required this.color,
    required this.title,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      radius: 22,
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(icon, size: 21, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: context.texts.titleMedium),
                const SizedBox(height: 3),
                Text(message, style: context.texts.bodySmall?.copyWith(fontSize: 12, height: 1.45)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DownloadProgress extends StatelessWidget {
  final int received;
  final int total;

  const _DownloadProgress({required this.received, required this.total});

  @override
  Widget build(BuildContext context) {
    final fraction = total > 0 ? (received / total).clamp(0.0, 1.0) : null;
    final colors = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(Radii.pill),
          child: LinearProgressIndicator(
            value: fraction,
            minHeight: 7,
            backgroundColor: context.mutedSurface,
            valueColor: AlwaysStoppedAnimation<Color>(colors.primary),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Text(
                fraction == null
                    ? 'Downloading ${formatBytes(received)}…'
                    : 'Downloading ${formatBytes(received)} of ${formatBytes(total)}',
                style: context.texts.bodySmall?.copyWith(fontSize: 11.5),
              ),
            ),
            if (fraction != null)
              Text(
                '${(fraction * 100).round()}%',
                style: context.texts.labelMedium?.copyWith(fontFamily: 'Sora', color: colors.primary),
              ),
          ],
        ),
      ],
    );
  }
}
