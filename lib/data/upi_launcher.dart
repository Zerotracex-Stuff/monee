import 'package:flutter/services.dart';

/// Result of asking Android to open a UPI payment link.
enum UpiLaunchOutcome { started, noApp, invalid, failed }

/// Parses the native bridge's string result into an outcome.
UpiLaunchOutcome parseUpiLaunchResult(String? value) {
  return switch (value) {
    'started' => UpiLaunchOutcome.started,
    'no_app' => UpiLaunchOutcome.noApp,
    'invalid' => UpiLaunchOutcome.invalid,
    _ => UpiLaunchOutcome.failed,
  };
}

/// An installed Android app that can handle UPI payment links.
class UpiAppInfo {
  final String packageName;
  final String label;

  const UpiAppInfo({required this.packageName, required this.label});
}

/// Parses the native list of installed UPI apps, skipping malformed entries.
List<UpiAppInfo> parseUpiAppList(dynamic raw) {
  final apps = <UpiAppInfo>[];
  if (raw is! List) return apps;
  final seen = <String>{};
  for (final item in raw) {
    if (item is! Map) continue;
    final packageName = item['package']?.toString().trim() ?? '';
    if (packageName.isEmpty || !seen.add(packageName)) continue;
    final rawLabel = item['label']?.toString().trim() ?? '';
    apps.add(UpiAppInfo(
      packageName: packageName,
      label: rawLabel.isEmpty ? packageName : rawLabel,
    ));
  }
  return apps;
}

/// Plain-language message for outcomes that prevent leaving Monee.
String upiLaunchErrorMessage(UpiLaunchOutcome outcome) {
  return switch (outcome) {
    UpiLaunchOutcome.noApp =>
      'No UPI app found — install Google Pay, PhonePe, Paytm or your bank’s UPI app',
    UpiLaunchOutcome.invalid => 'This QR code does not contain a valid UPI payment link',
    UpiLaunchOutcome.failed => 'Could not open a UPI app. Please try again.',
    UpiLaunchOutcome.started => '',
  };
}

/// Native bridge to MainActivity for opening any installed UPI app and for
/// sending people to Android's app settings when camera access is denied.
class UpiLauncher {
  static const MethodChannel _channel = MethodChannel('monee/upi');

  static Future<UpiLaunchOutcome> openUpiPay(String uri, {String? packageName}) async {
    try {
      final result = await _channel.invokeMethod<String>('openUpiPay', {
        'uri': uri,
        if (packageName != null && packageName.trim().isNotEmpty) 'package': packageName.trim(),
      });
      return parseUpiLaunchResult(result);
    } on PlatformException {
      return UpiLaunchOutcome.failed;
    } on MissingPluginException {
      return UpiLaunchOutcome.failed;
    }
  }

  /// Lists installed apps that can open `upi://pay` links. Returns an empty
  /// list outside Android or when no UPI app is visible.
  static Future<List<UpiAppInfo>> listUpiApps() async {
    try {
      final result = await _channel.invokeMethod<dynamic>('listUpiApps');
      return parseUpiAppList(result);
    } on PlatformException {
      return const [];
    } on MissingPluginException {
      return const [];
    }
  }

  static Future<void> openAppSettings() async {
    try {
      await _channel.invokeMethod<bool>('openAppSettings');
    } on PlatformException {
      // Nothing else to do; the person can open settings manually.
    } on MissingPluginException {
      // Not available outside Android.
    }
  }
}
