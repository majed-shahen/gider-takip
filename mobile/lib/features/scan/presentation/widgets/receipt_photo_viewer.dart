import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import 'scan_icon_button.dart';
import '../../../../core/l10n/l10n.dart';

/// Opens the receipt photo full screen, to compare the items with the paper.
/// [photo]: the bytes just taken (Tarama Sonucu) or a signed link to the
/// saved photo (receipt detail).
Future<void> showReceiptPhoto(BuildContext context, ImageProvider photo) {
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => ReceiptPhotoViewer(photo: photo),
    ),
  );
}

/// The photo on a dark page: pinch to zoom (up to 5×), drag to move,
/// double-tap to zoom in on a spot and back out.
class ReceiptPhotoViewer extends StatefulWidget {
  const ReceiptPhotoViewer({super.key, required this.photo});

  final ImageProvider photo;

  @override
  State<ReceiptPhotoViewer> createState() => _ReceiptPhotoViewerState();
}

class _ReceiptPhotoViewerState extends State<ReceiptPhotoViewer> {
  final _transform = TransformationController();
  Offset _doubleTapAt = Offset.zero;

  static const double _maxScale = 5;
  static const double _doubleTapScale = 2.5;

  @override
  void dispose() {
    _transform.dispose();
    super.dispose();
  }

  void _toggleZoom() {
    final zoomed = _transform.value.getMaxScaleOnAxis() > 1;
    if (zoomed) {
      _transform.value = Matrix4.identity();
      return;
    }
    // Scale around the tapped point, so that spot stays under the finger.
    const s = _doubleTapScale;
    _transform.value = Matrix4.diagonal3Values(s, s, 1)
      ..setTranslationRaw(
        -_doubleTapAt.dx * (s - 1),
        -_doubleTapAt.dy * (s - 1),
        0,
      );
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppColors.scanBackground,
        body: SafeArea(
          child: Stack(
            children: [
              Positioned.fill(
                child: GestureDetector(
                  onDoubleTapDown: (details) =>
                      _doubleTapAt = details.localPosition,
                  onDoubleTap: _toggleZoom,
                  child: InteractiveViewer(
                    transformationController: _transform,
                    maxScale: _maxScale,
                    child: Center(
                      child: Image(
                        image: widget.photo,
                        fit: BoxFit.contain,
                        gaplessPlayback: true,
                        errorBuilder: (context, error, stack) =>
                            const SizedBox.shrink(),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: AppSpacing.screenPaddingH,
                top: AppSpacing.screenPaddingTop,
                child: ScanIconButton(
                  icon: Icons.close,
                  semanticLabel: context.l10n.commonClose,
                  onTap: () => Navigator.of(context).pop(),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: AppSpacing.screenPaddingBottom,
                child: IgnorePointer(
                  child: Text(
                    context.l10n.receiptPinchHint,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.small.copyWith(
                      color: AppColors.scanHint,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
