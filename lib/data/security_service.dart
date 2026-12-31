import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Native Android bridges for biometric unlock and hiding the app in the
/// recents switcher. Every call is a safe no-op on other platforms and in
/// tests where the platform channel is not registered.
class SecurityService {
  SecurityService._();
  static final SecurityService instance = SecurityService._();
  static const MethodChannel _channel = MethodChannel('monee/security');

  bool get _supported => !kIsWeb && Platform.isAndroid;

  Future<bool> canAuthenticate() async {
    if (!_supported) return false;
    try {
      final ok = await _channel.invokeMethod<bool>('canAuthenticate');
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> authenticate({
    String title = 'Unlock Monee',
    String subtitle = 'Confirm your fingerprint or face',
  }) async {
    if (!_supported) return false;
    try {
      final ok = await _channel.invokeMethod<bool>('authenticate', {
        'title': title,
        'subtitle': subtitle,
      });
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> setSecureScreen(bool enabled) async {
    if (!_supported) return;
    try {
      await _channel.invokeMethod<void>('setSecureScreen', {'enabled': enabled});
    } catch (_) {
      // Older builds or tests may not expose the channel.
    }
  }
}
