import 'dart:async';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../data/upi.dart';
import '../data/upi_launcher.dart';
import '../theme/app_theme.dart';
import '../widgets/ui.dart';

/// Full-screen UPI QR scanner. Pops with the parsed [UpiPaymentRequest] once
/// a valid code is read, and keeps scanning past unrelated QR codes.
class ScanPayScreen extends StatefulWidget {
  const ScanPayScreen({super.key});

  @override
  State<ScanPayScreen> createState() => _ScanPayScreenState();
}

class _ScanPayScreenState extends State<ScanPayScreen> with WidgetsBindingObserver {
  late MobileScannerController _controller = _newController();
  bool _handled = false;
  bool _busy = false;
  bool _openedSettings = false;
  String? _notice;
  Timer? _noticeTimer;

  MobileScannerController _newController() => MobileScannerController(
        autoStart: true,
        formats: const [BarcodeFormat.qrCode],
        detectionSpeed: DetectionSpeed.normal,
      );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _noticeTimer?.cancel();
    unawaited(_controller.dispose());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!mounted || _handled) return;
    if (state == AppLifecycleState.resumed) {
      if (_openedSettings) {
        _openedSettings = false;
        _retryCamera();
        return;
      }
      _ensureCameraRunning();
      return;
    }
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused) {
      if (_controller.value.isRunning) {
        unawaited(_controller.stop().catchError((Object _) {}));
      }
    }
  }

  void _ensureCameraRunning() {
    if (!mounted || _handled || _busy) return;
    final value = _controller.value;
    if (value.hasCameraPermission && value.isInitialized && !value.isStarting && !value.isRunning) {
      unawaited(_controller.start().catchError((Object _) {}));
    }
  }

  /// Retries opening the camera after the person returns from Android
  /// settings. Calling start again asks for permission once more, so a newly
  /// granted camera permission takes effect without leaving the scanner.
  void _retryCamera() {
    if (!mounted || _handled || _busy) return;
    final value = _controller.value;
    if (value.isStarting || value.isRunning) return;
    if (mounted) setState(() => _notice = null);
    unawaited(_controller.start().catchError((Object _) {}));
  }

  Future<void> _openSettings() async {
    _openedSettings = true;
    await UpiLauncher.openAppSettings();
  }

  void _showNotice(String message) {
    _noticeTimer?.cancel();
    if (_notice != message) {
      Haptics.error();
      if (mounted) setState(() => _notice = message);
    }
    _noticeTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _notice = null);
    });
  }

  void _onDetect(BarcodeCapture capture) {
    if (_handled) return;
    for (final barcode in capture.barcodes) {
      final raw = barcode.rawValue;
      if (raw == null || raw.trim().isEmpty) continue;
      final request = parseUpiQr(raw);
      if (request == null) {
        _showNotice('Not a UPI payment QR');
        continue;
      }
      _finish(request);
      return;
    }
  }

  void _finish(UpiPaymentRequest request) {
    if (_handled) return;
    _handled = true;
    Haptics.success();
    Navigator.of(context).pop(request);
  }

  Future<void> _scanFromGallery() async {
    if (_busy || _handled) return;
    setState(() {
      _busy = true;
      _notice = null;
    });
    _noticeTimer?.cancel();
    try {
      XFile? picked;
      try {
        picked = await ImagePicker().pickImage(
          source: ImageSource.gallery,
          maxWidth: 2400,
          imageQuality: 95,
        );
      } catch (_) {
        if (mounted) _showNotice('Could not open the photo picker');
        return;
      }
      if (picked == null || !mounted || _handled) return;

      BarcodeCapture? capture;
      try {
        capture = await _controller.analyzeImage(picked.path, formats: const [BarcodeFormat.qrCode]);
      } on MobileScannerBarcodeException {
        capture = null;
      } on UnsupportedError {
        capture = null;
      } catch (_) {
        if (mounted) _showNotice('Could not read that image. Try another photo.');
        return;
      }
      if (!mounted || _handled) return;
      if (capture == null || capture.barcodes.isEmpty) {
        _showNotice('No QR code found in that image');
        return;
      }
      String? raw;
      for (final barcode in capture.barcodes) {
        final value = barcode.rawValue;
        if (value != null && value.trim().isNotEmpty) {
          raw = value;
          break;
        }
      }
      if (raw == null) {
        _showNotice('No QR code found in that image');
        return;
      }
      final request = parseUpiQr(raw);
      if (request == null) {
        _showNotice('Not a UPI payment QR');
        return;
      }
      _finish(request);
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        _ensureCameraRunning();
      }
    }
  }

  Widget _buildScannerError(BuildContext context, MobileScannerException error) {
    final denied = error.errorCode == MobileScannerErrorCode.permissionDenied;
    return ColoredBox(
      color: Colors.black,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.08),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  denied ? Icons.no_photography_rounded : Icons.videocam_off_rounded,
                  color: Colors.white.withValues(alpha: 0.86),
                  size: 32,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                denied ? 'Camera access needed' : 'Camera unavailable',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: 'Sora',
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                denied
                    ? 'Allow camera access in Android settings to scan a QR code live, or choose a QR image from your gallery.'
                    : 'You can still scan a saved QR image using the gallery button below.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  height: 1.45,
                  color: Colors.white.withValues(alpha: 0.68),
                ),
              ),
              if (denied) ...[
                const SizedBox(height: 18),
                GradientButton(
                  label: 'Open settings',
                  icon: Icons.settings_rounded,
                  expand: false,
                  height: 48,
                  onPressed: _openSettings,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(
            key: ObjectKey(_controller),
            controller: _controller,
            onDetect: _onDetect,
            fit: BoxFit.cover,
            errorBuilder: _buildScannerError,
            placeholderBuilder: (_) => const ColoredBox(
              color: Colors.black,
              child: Center(
                child: CircularProgressIndicator(strokeWidth: 2.4, color: MoneeColors.mint),
              ),
            ),
          ),
          IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [0, 0.24, 0.7, 1],
                  colors: [
                    Colors.black.withValues(alpha: 0.76),
                    Colors.black.withValues(alpha: 0.0),
                    Colors.black.withValues(alpha: 0.0),
                    Colors.black.withValues(alpha: 0.82),
                  ],
                ),
              ),
            ),
          ),
          ValueListenableBuilder<MobileScannerState>(
            valueListenable: _controller,
            builder: (context, scannerState, _) {
              final hasError = scannerState.error != null;
              return SafeArea(
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                      child: Row(
                        children: [
                          _RoundButton(
                            icon: Icons.close_rounded,
                            tooltip: 'Close scanner',
                            onTap: () => Navigator.of(context).maybePop(),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Scan & pay',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontFamily: 'Sora',
                                    fontSize: 19,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Point at a UPI QR code',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: Colors.white.withValues(alpha: 0.7),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          _TorchButton(controller: _controller, enabled: !hasError),
                        ],
                      ),
                    ),
                    Expanded(
                      child: hasError
                          ? const SizedBox.shrink()
                          : Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 246,
                                    height: 246,
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(alpha: 0.06),
                                      borderRadius: BorderRadius.circular(30),
                                      border: Border.all(
                                        color: MoneeColors.mint.withValues(alpha: 0.92),
                                        width: 2.5,
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: MoneeColors.mint.withValues(alpha: 0.16),
                                          blurRadius: 24,
                                          spreadRadius: 1,
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 18),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(alpha: 0.45),
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
                                    ),
                                    child: const Text(
                                      'Align the QR inside the frame',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (_notice != null) ...[
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                              decoration: BoxDecoration(
                                color: const Color(0xE61C1F22),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: MoneeColors.coral.withValues(alpha: 0.5)),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.error_outline_rounded, size: 18, color: MoneeColors.coral),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      _notice!,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w500,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                          ],
                          Material(
                            color: const Color(0xE61C1F22),
                            shape: StadiumBorder(
                              side: BorderSide(color: Colors.white.withValues(alpha: 0.18)),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              customBorder: const StadiumBorder(),
                              onTap: _busy || _handled ? null : _scanFromGallery,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (_busy)
                                      const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(strokeWidth: 2, color: MoneeColors.mint),
                                      )
                                    else
                                      const Icon(Icons.photo_library_rounded, size: 19, color: Colors.white),
                                    const SizedBox(width: 9),
                                    Text(
                                      _busy ? 'Reading image…' : 'Choose from gallery',
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Monee never asks for your UPI PIN.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: Colors.white.withValues(alpha: 0.55),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final bool active;

  const _RoundButton({
    required this.icon,
    required this.tooltip,
    this.onTap,
    this.active = false,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: active ? MoneeColors.mint.withValues(alpha: 0.22) : Colors.black.withValues(alpha: 0.42),
        shape: CircleBorder(
          side: BorderSide(
            color: active ? MoneeColors.mint.withValues(alpha: 0.55) : Colors.white.withValues(alpha: 0.18),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap == null
              ? null
              : () {
                  Haptics.tap();
                  onTap!();
                },
          child: SizedBox(
            width: 44,
            height: 44,
            child: Icon(
              icon,
              size: 21,
              color: onTap == null ? Colors.white.withValues(alpha: 0.35) : Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}

class _TorchButton extends StatelessWidget {
  final MobileScannerController controller;
  final bool enabled;

  const _TorchButton({required this.controller, required this.enabled});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<MobileScannerState>(
      valueListenable: controller,
      builder: (context, state, _) {
        final on = state.torchState == TorchState.on || state.torchState == TorchState.auto;
        final available = enabled && state.torchState != TorchState.unavailable && state.isRunning;
        return _RoundButton(
          icon: on ? Icons.flashlight_on_rounded : Icons.flashlight_off_rounded,
          tooltip: on ? 'Turn off torch' : 'Turn on torch',
          active: on && available,
          onTap: available ? () => unawaited(controller.toggleTorch()) : null,
        );
      },
    );
  }
}
