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

  static Future<UpiLaunchOutcome> openUpiPay(String uri) async {
    try {
      final result = await _channel.invokeMethod<String>('openUpiPay', {'uri': uri});
      return parseUpiLaunchResult(result);
    } on PlatformException {
      return UpiLaunchOutcome.failed;
    } on MissingPluginException {
      return UpiLaunchOutcome.failed;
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
