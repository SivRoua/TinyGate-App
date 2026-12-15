import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:permission_handler/permission_handler.dart';

import '../models/provisioning_code.dart';
import '../theme/app_theme.dart';
import '../widgets/app_buttons.dart';

class ScannerScreen extends StatefulWidget {
  const ScannerScreen({super.key});

  @override
  State<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends State<ScannerScreen>
    with SingleTickerProviderStateMixin {
  late final MobileScannerController _controller;
  late final AnimationController _scanLine;

  bool _handled = false;
  bool _cameraSlow = false;
  bool _analyzingImage = false;
  String? _warning;
  Timer? _warningTimer;
  Timer? _startupTimer;

  @override
  void initState() {
    super.initState();
    _controller = MobileScannerController(
      formats: const [BarcodeFormat.qrCode],
      detectionSpeed: DetectionSpeed.normal,
      detectionTimeoutMs: 500,
    );
    _scanLine = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );
    _armStartupWatchdog();
  }

  void _armStartupWatchdog() {
    _startupTimer?.cancel();
    _startupTimer = Timer(const Duration(seconds: 5), () {
      if (mounted && !_controller.value.isRunning) {
        setState(() => _cameraSlow = true);
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (reduceMotion) {
      _scanLine.stop();
      _scanLine.value = 0.5;
    } else if (!_scanLine.isAnimating) {
      _scanLine.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _warningTimer?.cancel();
    _startupTimer?.cancel();
    _scanLine.dispose();
    unawaited(_controller.dispose());
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_handled) return;
    for (final barcode in capture.barcodes) {
      final raw = barcode.rawValue;
      if (raw == null || raw.isEmpty) continue;
      final code = ProvisioningCode.tryParse(raw);
      if (code != null) {
        _handled = true;
        HapticFeedback.mediumImpact();
        unawaited(_controller.stop());
        Navigator.of(context).pop(code);
        return;
      }
      _showWarning('这不是 TinyGate 配网码，请对准网关 OLED 屏幕');
      return;
    }
  }

  void _showWarning(String message) {
    if (!mounted) return;
    HapticFeedback.selectionClick();
    setState(() => _warning = message);
    _warningTimer?.cancel();
    _warningTimer = Timer(const Duration(milliseconds: 2200), () {
      if (mounted) setState(() => _warning = null);
    });
  }

  /// Still-image path used as a virtual camera: pick a QR screenshot from the
  /// gallery and feed it through the same ML Kit decoder and [_onDetect] flow.
  Future<void> _pickFromGallery() async {
    if (_analyzingImage || _handled) return;
    if (defaultTargetPlatform == TargetPlatform.android) {
      try {
        if (!await Permission.storage.isGranted) {
          await Permission.storage.request();
        }
      } catch (_) {
        // Newer Android versions use the system photo picker without storage permission.
      }
    }
    if (!mounted) return;
    XFile? file;
    try {
      file = await ImagePicker().pickImage(source: ImageSource.gallery);
    } catch (_) {
      _showWarning('无法打开相册，请检查存储权限后重试');
      return;
    }
    if (file == null || !mounted) return;
    setState(() => _analyzingImage = true);
    try {
      try {
        await _controller.stop();
      } catch (_) {}
      final capture = await _controller.analyzeImage(
        file.path,
        formats: const [BarcodeFormat.qrCode],
      );
      if (!mounted) return;
      if (capture == null || capture.barcodes.isEmpty) {
        _showWarning('图片中未识别到二维码，请选择清晰的网关配网码图片');
        try {
          await _controller.start();
        } catch (_) {}
        return;
      }
      _onDetect(capture);
      if (mounted && !_handled) {
        try {
          await _controller.start();
        } catch (_) {}
      }
    } catch (_) {
      if (mounted) {
        _showWarning('图片识别失败，请重试');
        try {
          await _controller.start();
        } catch (_) {}
      }
    } finally {
      if (mounted) setState(() => _analyzingImage = false);
    }
  }

  Future<void> _retryCamera() async {
    if (mounted) {
      setState(() => _cameraSlow = false);
      _armStartupWatchdog();
    }
    try {
      await _controller.start();
    } catch (_) {
      // The controller state surfaces the error through errorBuilder again.
    }
  }

  Future<void> _toggleTorch() async {
    try {
      await _controller.toggleTorch();
    } catch (_) {
      // Torch is unavailable until the camera is running.
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: ValueListenableBuilder<MobileScannerState>(
        valueListenable: _controller,
        builder: (context, state, _) {
          final showSlowHelp = _cameraSlow && !state.isRunning;
          return Stack(
            fit: StackFit.expand,
            children: [
              MobileScanner(
                controller: _controller,
                onDetect: _onDetect,
                errorBuilder: (context, error) => _CameraErrorView(
                  error: error,
                  onRetry: _retryCamera,
                  onManual: () => Navigator.of(context).pop(),
                  onGallery: _analyzingImage ? null : _pickFromGallery,
                ),
                overlayBuilder: (context, constraints) {
                  return IgnorePointer(
                    child: AnimatedBuilder(
                      animation: _scanLine,
                      builder: (context, _) => CustomPaint(
                        painter: _ScannerOverlayPainter(
                          progress: _scanLine.value,
                        ),
                      ),
                    ),
                  );
                },
              ),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 10, 18, 20),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          GlassIconButton(
                            icon: Icons.close_rounded,
                            tooltip: '关闭扫描',
                            darkScaffold: true,
                            onPressed: () => Navigator.of(context).pop(),
                          ),
                          const Spacer(),
                          GlassIconButton(
                            icon: state.torchState == TorchState.on
                                ? Icons.flashlight_on_rounded
                                : Icons.flashlight_off_rounded,
                            tooltip: state.torchState == TorchState.on
                                ? '关闭补光灯'
                                : '打开补光灯',
                            darkScaffold: true,
                            active: state.torchState == TorchState.on,
                            onPressed: _toggleTorch,
                          ),
                        ],
                      ),
                      const Spacer(),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 460),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            AnimatedSwitcher(
                              duration: const Duration(milliseconds: 220),
                              child: _warning == null
                                  ? const _ScanHintPanel(key: ValueKey('hint'))
                                  : _ScanWarningPanel(
                                      key: const ValueKey('warning'),
                                      message: _warning!,
                                    ),
                            ),
                            const SizedBox(height: 10),
                            SecondaryButton(
                              label: _analyzingImage ? '正在识别图片…' : '从相册选择二维码',
                              icon: Icons.photo_library_outlined,
                              loading: _analyzingImage,
                              height: 46,
                              onPressed: _analyzingImage ? null : _pickFromGallery,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (showSlowHelp && state.error == null)
                _CameraErrorView(
                  title: '相机未能启动',
                  message:
                      '相机在预期时间内没有就绪。请检查系统权限；部分机型（如 Smartisan 手机）还需要在「手机管理 → 权限管理 → 拍照和录像」中把 TinyGate 设为「始终允许」，或返回首页手动输入配网码。',
                  icon: Icons.no_photography_outlined,
                  onRetry: _retryCamera,
                  onManual: () => Navigator.of(context).pop(),
                  onGallery: _analyzingImage ? null : _pickFromGallery,
                ),
            ],
          );
        },
      ),
    );
  }
}

class _ScanHintPanel extends StatelessWidget {
  const _ScanHintPanel({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.58),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.accent.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: AppColors.accent.withValues(alpha: 0.30),
              ),
            ),
            child: const Icon(
              Icons.qr_code_scanner_rounded,
              color: AppColors.accentBright,
              size: 22,
            ),
          ),
          const SizedBox(width: 13),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '将二维码放入框内',
                  style: TextStyle(
                    fontFamily: AppTypography.sans,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.text,
                  ),
                ),
                SizedBox(height: 3),
                Text(
                  '识别成功后将自动连接网关的 BLE 配网服务',
                  style: TextStyle(
                    fontFamily: AppTypography.sans,
                    fontSize: 12.5,
                    height: 1.45,
                    fontWeight: FontWeight.w500,
                    color: AppColors.muted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ScanWarningPanel extends StatelessWidget {
  const _ScanWarningPanel({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      decoration: BoxDecoration(
        color: const Color(0xE61B1114),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.danger.withValues(alpha: 0.45)),
        boxShadow: [
          BoxShadow(
            color: AppColors.danger.withValues(alpha: 0.18),
            blurRadius: 26,
            spreadRadius: -4,
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.error_outline_rounded,
            color: AppColors.danger,
            size: 22,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontFamily: AppTypography.sans,
                fontSize: 13.5,
                height: 1.4,
                fontWeight: FontWeight.w600,
                color: AppColors.text,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CameraErrorView extends StatelessWidget {
  const _CameraErrorView({
    this.error,
    this.title,
    this.message,
    this.icon,
    required this.onRetry,
    required this.onManual,
    this.onGallery,
  });

  final MobileScannerException? error;
  final String? title;
  final String? message;
  final IconData? icon;
  final VoidCallback onRetry;
  final VoidCallback onManual;
  final VoidCallback? onGallery;

  @override
  Widget build(BuildContext context) {
    final denied =
        error?.errorCode == MobileScannerErrorCode.permissionDenied;
    final resolvedTitle = title ?? (denied ? '需要相机权限' : '无法打开相机');
    final resolvedMessage =
        message ??
        (denied
            ? '请在系统设置中允许 TinyGate 使用相机，然后点击重试。若仍被拦截，请到「手机管理 → 权限管理 → 拍照和录像」中将 TinyGate 设为「始终允许」，或返回首页手动输入配网码。'
            : '相机暂时不可用，请稍后重试；若相机被系统安全策略禁用，请在手机管理的权限管理中允许拍照和录像，或返回首页手动输入配网码。');
    final resolvedIcon =
        icon ??
        (denied ? Icons.no_photography_outlined : Icons.camera_alt_outlined);
    return ColoredBox(
      color: AppColors.bg,
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 76,
                    height: 76,
                    decoration: BoxDecoration(
                      color: AppColors.warning.withValues(alpha: 0.13),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: AppColors.warning.withValues(alpha: 0.30),
                      ),
                    ),
                    child: Icon(
                      resolvedIcon,
                      size: 34,
                      color: AppColors.warning,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    resolvedTitle,
                    textAlign: TextAlign.center,
                    style: AppTypography.heading,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    resolvedMessage,
                    textAlign: TextAlign.center,
                    style: AppTypography.body,
                  ),
                  const SizedBox(height: 24),
                  PrimaryButton(
                    label: '重新尝试',
                    icon: Icons.refresh_rounded,
                    onPressed: onRetry,
                  ),
                  if (onGallery != null) ...[
                    const SizedBox(height: 12),
                    SecondaryButton(
                      label: '从相册选择二维码',
                      icon: Icons.photo_library_outlined,
                      onPressed: onGallery,
                    ),
                  ],
                  const SizedBox(height: 12),
                  SecondaryButton(
                    label: '返回并手动输入',
                    icon: Icons.keyboard_alt_outlined,
                    onPressed: onManual,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ScannerOverlayPainter extends CustomPainter {
  const _ScannerOverlayPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final side = math.min(
      math.min(size.width * 0.72, 272.0),
      size.height * 0.48,
    );
    final center = Offset(size.width / 2, size.height * 0.42);
    final cutout = Rect.fromCenter(center: center, width: side, height: side);
    final rrect = RRect.fromRectAndRadius(cutout, const Radius.circular(28));

    final full = Path()..addRect(Offset.zero & size);
    final hole = Path()..addRRect(rrect);
    final scrim = Path.combine(PathOperation.difference, full, hole);
    canvas.drawPath(
      scrim,
      Paint()..color = Colors.black.withValues(alpha: 0.60),
    );

    // Soft glow around the viewfinder edge.
    canvas.drawRRect(
      rrect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = Colors.white.withValues(alpha: 0.14),
    );

    // Corner brackets.
    const corner = 30.0;
    const stroke = 3.6;
    final bracketPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = AppColors.accentBright;
    final glowPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke + 2
      ..strokeCap = StrokeCap.round
      ..color = AppColors.accent.withValues(alpha: 0.45)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7);

    final left = cutout.left + 2;
    final right = cutout.right - 2;
    final top = cutout.top + 2;
    final bottom = cutout.bottom - 2;

    void drawBrackets(Canvas target, Paint paint) {
      // top-left
      target.drawPath(
        Path()
          ..moveTo(left, top + corner)
          ..lineTo(left, top + 10)
          ..quadraticBezierTo(left, top, left + 10, top)
          ..lineTo(left + corner, top),
        paint,
      );
      // top-right
      target.drawPath(
        Path()
          ..moveTo(right - corner, top)
          ..lineTo(right - 10, top)
          ..quadraticBezierTo(right, top, right, top + 10)
          ..lineTo(right, top + corner),
        paint,
      );
      // bottom-left
      target.drawPath(
        Path()
          ..moveTo(left, bottom - corner)
          ..lineTo(left, bottom - 10)
          ..quadraticBezierTo(left, bottom, left + 10, bottom)
          ..lineTo(left + corner, bottom),
        paint,
      );
      // bottom-right
      target.drawPath(
        Path()
          ..moveTo(right - corner, bottom)
          ..lineTo(right - 10, bottom)
          ..quadraticBezierTo(right, bottom, right, bottom - 10)
          ..lineTo(right, bottom - corner),
        paint,
      );
    }

    drawBrackets(canvas, glowPaint);
    drawBrackets(canvas, bracketPaint);

    // Animated scan line.
    final lineY = cutout.top + 14 + (cutout.height - 28) * progress;
    final lineRect = Rect.fromLTRB(
      cutout.left + 18,
      lineY - 1.1,
      cutout.right - 18,
      lineY + 1.1,
    );
    final linePaint = Paint()
      ..shader = LinearGradient(
        colors: [
          AppColors.accentBright.withValues(alpha: 0),
          AppColors.accentBright.withValues(alpha: 0.92),
          AppColors.accentBright.withValues(alpha: 0),
        ],
      ).createShader(lineRect);
    canvas.drawRect(
      lineRect.inflate(2.5),
      Paint()
        ..color = AppColors.accent.withValues(alpha: 0.28)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );
    canvas.drawRect(lineRect, linePaint);
  }

  @override
  bool shouldRepaint(_ScannerOverlayPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
