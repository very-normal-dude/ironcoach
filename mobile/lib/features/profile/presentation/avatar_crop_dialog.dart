import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/iron_button.dart';

/// Opens an interactive dark circular crop dialog using [InteractiveViewer]
/// and captures the framed square via [RenderRepaintBoundary.toImage].
Future<Uint8List?> showAvatarCropDialog(
  BuildContext context, {
  required Uint8List imageBytes,
  required AppStrings strings,
}) {
  return showDialog<Uint8List>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _AvatarCropDialog(imageBytes: imageBytes, strings: strings),
  );
}

class _AvatarCropDialog extends StatefulWidget {
  const _AvatarCropDialog({required this.imageBytes, required this.strings});

  final Uint8List imageBytes;
  final AppStrings strings;

  @override
  State<_AvatarCropDialog> createState() => _AvatarCropDialogState();
}

class _AvatarCropDialogState extends State<_AvatarCropDialog> {
  static const double _cropBoxSize = 264.0;
  static const double _minScale = 1.0;
  static const double _maxScale = 4.0;

  final GlobalKey _cropBoundaryKey = GlobalKey();
  final TransformationController _transformController =
      TransformationController();

  bool _isDecoding = true;
  bool _isCapturing = false;
  double _displayW = _cropBoxSize;
  double _displayH = _cropBoxSize;

  @override
  void initState() {
    super.initState();
    _decodeImageDimensions();
  }

  void _decodeImageDimensions() {
    ui.decodeImageFromList(widget.imageBytes, (ui.Image image) {
      final imgWidth = image.width.toDouble();
      final imgHeight = image.height.toDouble();
      image.dispose();

      if (!mounted) return;

      double nextW = _cropBoxSize;
      double nextH = _cropBoxSize;
      if (imgWidth > 0 && imgHeight > 0) {
        if (imgHeight > imgWidth) {
          nextW = _cropBoxSize;
          nextH = _cropBoxSize * (imgHeight / imgWidth);
        } else {
          nextH = _cropBoxSize;
          nextW = _cropBoxSize * (imgWidth / imgHeight);
        }
      }

      setState(() {
        _displayW = nextW;
        _displayH = nextH;
        _isDecoding = false;
        _transformController.value = _centeredMatrix(nextW, nextH);
      });
    });
  }

  Matrix4 _centeredMatrix(double displayW, double displayH) {
    final dx = (_cropBoxSize - displayW) / 2;
    final dy = (_cropBoxSize - displayH) / 2;
    return Matrix4.translationValues(dx, dy, 0);
  }

  Matrix4 _clampTransform(Matrix4 matrix) {
    final scale = matrix.getMaxScaleOnAxis().clamp(_minScale, _maxScale);
    final scaledW = _displayW * scale;
    final scaledH = _displayH * scale;
    final minTx = (_cropBoxSize - scaledW).clamp(-double.infinity, 0.0);
    final minTy = (_cropBoxSize - scaledH).clamp(-double.infinity, 0.0);
    final tx = matrix.storage[12].clamp(minTx, 0.0);
    final ty = matrix.storage[13].clamp(minTy, 0.0);

    return Matrix4.identity()
      ..translateByDouble(tx, ty, 0, 1)
      ..scaleByDouble(scale, scale, 1, 1);
  }

  @override
  void dispose() {
    _transformController.dispose();
    super.dispose();
  }

  void _zoomBy(double factor) {
    if (_isDecoding) return;
    final currentScale = _transformController.value.getMaxScaleOnAxis();
    final nextScale = (currentScale * factor).clamp(_minScale, _maxScale);
    final ratio = nextScale / currentScale;
    final center = _cropBoxSize / 2;
    final matrix = Matrix4.copy(_transformController.value)
      ..translateByDouble(center, center, 0, 1)
      ..scaleByDouble(ratio, ratio, 1, 1)
      ..translateByDouble(-center, -center, 0, 1);
    _transformController.value = _clampTransform(matrix);
  }

  void _resetZoom() {
    if (_isDecoding) return;
    _transformController.value = _centeredMatrix(_displayW, _displayH);
  }

  Future<void> _confirmCrop() async {
    if (_isDecoding || _isCapturing) return;
    setState(() => _isCapturing = true);

    ui.Image? captured;
    try {
      final boundary =
          _cropBoundaryKey.currentContext?.findRenderObject()
              as RenderRepaintBoundary?;
      if (boundary == null) {
        if (mounted) Navigator.of(context).pop(widget.imageBytes);
        return;
      }

      // Captures ~310x310 square PNG cleanly on both Web and Android.
      captured = await boundary.toImage(pixelRatio: 1.25);
      final byteData = await captured.toByteData(
        format: ui.ImageByteFormat.png,
      );
      if (!mounted) return;
      if (byteData == null) {
        Navigator.of(context).pop(widget.imageBytes);
        return;
      }
      Navigator.of(context).pop(byteData.buffer.asUint8List());
    } catch (_) {
      if (mounted) {
        Navigator.of(context).pop(widget.imageBytes);
      }
    } finally {
      captured?.dispose();
      if (mounted) {
        setState(() => _isCapturing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = widget.strings;
    final textTheme = Theme.of(context).textTheme;

    return AlertDialog(
      scrollable: true,
      backgroundColor: AppColors.charcoal,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      contentPadding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: const BorderSide(color: AppColors.subtleBorder),
      ),
      title: Text(
        strings.cropAvatarTitle,
        style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            strings.cropAvatarHint,
            textAlign: TextAlign.center,
            style: textTheme.bodySmall?.copyWith(
              color: AppColors.secondaryGray,
            ),
          ),
          const SizedBox(height: 14),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: SizedBox.square(
              dimension: _cropBoxSize,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    RepaintBoundary(
                      key: _cropBoundaryKey,
                      child: SizedBox(
                        width: _cropBoxSize,
                        height: _cropBoxSize,
                        child: ClipRect(
                          child: ColoredBox(
                            color: AppColors.nearBlack,
                            child: _isDecoding
                                ? const Center(
                                    child: CircularProgressIndicator(
                                      color: AppColors.kiwiLime,
                                      strokeWidth: 2.5,
                                    ),
                                  )
                                : InteractiveViewer(
                                    transformationController:
                                        _transformController,
                                    constrained: false,
                                    boundaryMargin: EdgeInsets.zero,
                                    minScale: _minScale,
                                    maxScale: _maxScale,
                                    child: Image.memory(
                                      widget.imageBytes,
                                      width: _displayW,
                                      height: _displayH,
                                      fit: BoxFit.fill,
                                      gaplessPlayback: true,
                                    ),
                                  ),
                          ),
                        ),
                      ),
                    ),
                    const IgnorePointer(
                      child: CustomPaint(painter: _CircularCropGuidePainter()),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                tooltip: strings.zoomOutTooltip,
                onPressed: (_isDecoding || _isCapturing)
                    ? null
                    : () => _zoomBy(0.85),
                icon: const Icon(Icons.zoom_out_rounded),
                color: AppColors.offWhite,
                style: IconButton.styleFrom(
                  backgroundColor: AppColors.nearBlack,
                  side: const BorderSide(color: AppColors.subtleBorder),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: strings.resetCropTooltip,
                onPressed: (_isDecoding || _isCapturing) ? null : _resetZoom,
                icon: const Icon(Icons.center_focus_strong_rounded),
                color: AppColors.kiwiLime,
                style: IconButton.styleFrom(
                  backgroundColor: AppColors.nearBlack,
                  side: const BorderSide(color: AppColors.subtleBorder),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: strings.zoomInTooltip,
                onPressed: (_isDecoding || _isCapturing)
                    ? null
                    : () => _zoomBy(1.2),
                icon: const Icon(Icons.zoom_in_rounded),
                color: AppColors.offWhite,
                style: IconButton.styleFrom(
                  backgroundColor: AppColors.nearBlack,
                  side: const BorderSide(color: AppColors.subtleBorder),
                ),
              ),
            ],
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _isCapturing ? null : () => Navigator.of(context).pop(),
          child: Text(
            strings.cancel,
            style: const TextStyle(color: AppColors.offWhite),
          ),
        ),
        IronButton(
          label: strings.confirmAction,
          icon: Icons.check_rounded,
          height: 42,
          isLoading: _isCapturing,
          onPressed: _isDecoding ? null : _confirmCrop,
        ),
      ],
    );
  }
}

class _CircularCropGuidePainter extends CustomPainter {
  const _CircularCropGuidePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final fullRect = Offset.zero & size;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.shortestSide / 2) - 2;

    final scrimPath = Path.combine(
      PathOperation.difference,
      Path()..addRect(fullRect),
      Path()..addOval(Rect.fromCircle(center: center, radius: radius)),
    );

    canvas.drawPath(
      scrimPath,
      Paint()
        ..color = AppColors.nearBlack.withValues(alpha: 0.62)
        ..style = PaintingStyle.fill,
    );

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = AppColors.kiwiLime
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(covariant _CircularCropGuidePainter oldDelegate) => false;
}
