import 'dart:convert';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/debug_log.dart';
import '../data/scan_error.dart';
import '../data/scan_photo.dart';
import '../providers/scan_providers.dart';
import 'camera_problem.dart';
import 'widgets/scan_frame.dart';
import 'widgets/scan_icon_button.dart';
import '../../../core/l10n/l10n.dart';

/// Fiş tara (Scan.dc.html): live camera with a frame, shutter and
/// "Galeriden seç". The photo goes through [ScanController]; when it's read,
/// Tarama Sonucu opens.
class ScanScreen extends ConsumerStatefulWidget {
  const ScanScreen({super.key});

  @override
  ConsumerState<ScanScreen> createState() => _ScanScreenState();
}

enum _CameraStatus { starting, ready, problem }

class _ScanScreenState extends ConsumerState<ScanScreen>
    with WidgetsBindingObserver, RestorationMixin {
  CameraController? _camera;
  _CameraStatus _status = _CameraStatus.starting;
  CameraProblem? _problem;
  bool _torchOn = false;
  bool _hasFlash = true;

  /// Taking a picture or picking one from the gallery (until its scan ends).
  bool _capturing = false;

  /// _startCamera is running (initialize can take a moment).
  bool _startingCamera = false;

  /// Photo size for the gallery: big receipts stay readable, files stay
  /// well under the 5 MB limit.
  static const double _galleryMaxWidth = 2000;
  static const double _galleryMaxHeight = 3000;
  static const int _galleryQuality = 85;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startCamera();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _camera?.dispose();
    _pendingScan.dispose();
    super.dispose();
  }

  // --- An open review after Android killed the app (task 49) ---------------

  /// The scan under review (PendingScan as JSON), saved by Android with
  /// this screen while Tarama Sonucu / Faturayı kontrol et is open.
  final _pendingScan = RestorableStringN(null);

  @override
  String get restorationId => 'scan';

  @override
  void restoreState(RestorationBucket? oldBucket, bool initialRestore) {
    registerForRestoration(_pendingScan, 'pending');
    final saved = _pendingScan.value;
    if (saved == null || ref.read(scanControllerProvider) is! ScanIdle) return;
    // The app was killed during a review: open it again. The restored
    // review route finds no scan and closes; the listener in build opens
    // the review again once the photo is back (as after a normal scan).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref
          .read(scanControllerProvider.notifier)
          .restore(
            PendingScan.fromJson(jsonDecode(saved) as Map<String, dynamic>),
          );
    });
  }

  /// Keeps [_pendingScan] in step with the scan: set while a review is
  /// open, cleared once it is saved or left.
  void _savePending(ScanState scan) {
    if (scan is ScanRestoring) return;
    final pending = ref.read(scanControllerProvider.notifier).pending;
    _pendingScan.value = pending == null ? null : jsonEncode(pending.toJson());
  }

  /// The camera may run: no photo is being read or reviewed, and the user
  /// isn't taking a shot or in the gallery. (Coming back from the system
  /// gallery resumes the app; without this the live preview reappeared
  /// while the picked photo was being read.)
  bool get _cameraAllowed {
    final scan = ref.read(scanControllerProvider);
    return !_capturing && scan is! ScanWithPhoto && scan is! ScanRestoring;
  }

  /// The camera is released in the background and opened again on return
  /// (also picks up a permission the user just allowed in Settings).
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive) {
      final camera = _camera;
      // Not while the permission dialog is open (that also makes the app
      // inactive, during initialize()).
      if (camera == null || !camera.value.isInitialized) return;
      _releaseCamera();
    } else if (state == AppLifecycleState.resumed &&
        _camera == null &&
        !_startingCamera &&
        _cameraAllowed &&
        _problem != CameraProblem.noCamera) {
      _startCamera();
    }
  }

  void _releaseCamera() {
    final camera = _camera;
    if (camera == null) return;
    _camera = null;
    camera.dispose();
    if (mounted) {
      setState(() {
        _status = _CameraStatus.starting;
        _torchOn = false;
      });
    }
  }

  /// Back to the live camera after a scan (rejected, failed, or back from
  /// Tarama Sonucu). A camera problem stays on screen with its own button.
  void _resumeCamera() {
    if (!mounted || _camera != null || _startingCamera || !_cameraAllowed) {
      return;
    }
    if (_problem != null) return;
    _startCamera();
  }

  Future<void> _startCamera() async {
    _startingCamera = true;
    setState(() {
      _status = _CameraStatus.starting;
      _problem = null;
      _torchOn = false;
    });
    try {
      final cameras = await ref.read(cameraListProvider)();
      if (cameras.isEmpty) {
        _showProblem(CameraProblem.noCamera);
        return;
      }
      final back = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );
      final camera = CameraController(
        back,
        // ~1080 px wide: small receipt text stays readable (a 350 px photo
        // failed in the accuracy test) and the file stays far below 5 MB.
        ResolutionPreset.veryHigh,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );
      await camera.initialize();
      // Closed, or a scan started meanwhile: the scan's end restarts it.
      if (!mounted || !_cameraAllowed) {
        await camera.dispose();
        return;
      }
      try {
        // The plugin starts in "auto"; the user turns the torch on.
        await camera.setFlashMode(FlashMode.off);
      } on CameraException {
        _hasFlash = false;
      }
      _camera?.dispose();
      _camera = camera;
      setState(() => _status = _CameraStatus.ready);
    } on CameraException catch (error, stack) {
      logError('ScanScreen.camera', error, stack);
      _showProblem(cameraProblemFor(error));
    } catch (error, stack) {
      logError('ScanScreen.camera', error, stack);
      _showProblem(CameraProblem.other);
    } finally {
      _startingCamera = false;
    }
  }

  void _showProblem(CameraProblem problem) {
    if (!mounted) return;
    setState(() {
      _status = _CameraStatus.problem;
      _problem = problem;
    });
  }

  Future<void> _toggleTorch() async {
    final camera = _camera;
    if (camera == null) return;
    final on = !_torchOn;
    try {
      await camera.setFlashMode(on ? FlashMode.torch : FlashMode.off);
      if (mounted) setState(() => _torchOn = on);
    } on CameraException {
      if (mounted) setState(() => _hasFlash = false);
    }
  }

  Future<void> _takePicture() async {
    final camera = _camera;
    if (camera == null || !camera.value.isInitialized || _capturing) return;
    setState(() => _capturing = true);
    try {
      final file = await camera.takePicture();
      final bytes = await file.readAsBytes();
      await _scan(bytes, photoExtension(file.path) ?? 'jpg');
    } on CameraException catch (error, stack) {
      logError('ScanScreen.takePicture', error, stack);
      _showMessage(currentL10n.scanTakeFailed);
    } finally {
      if (mounted) setState(() => _capturing = false);
      // Picker cancelled, or the scan already ended (rejected / failed).
      _resumeCamera();
    }
  }

  Future<void> _pickFromGallery() async {
    if (_capturing) return;
    setState(() => _capturing = true);
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: _galleryMaxWidth,
        maxHeight: _galleryMaxHeight,
        imageQuality: _galleryQuality,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      await _scan(bytes, photoExtension(picked.name));
    } on PlatformException catch (error, stack) {
      logError('ScanScreen.gallery', error, stack);
      _showMessage(currentL10n.scanPickFailed);
    } finally {
      if (mounted) setState(() => _capturing = false);
      // Picker cancelled, or the scan already ended (rejected / failed).
      _resumeCamera();
    }
  }

  Future<void> _scan(Uint8List bytes, String? extension) async {
    if (_torchOn) await _toggleTorch();
    await ref.read(scanControllerProvider.notifier).scanPhoto(bytes, extension);
  }

  void _showMessage(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _openResult() async {
    await context.push(AppRoutes.scanResult);
    // Back without saving: the photo isn't needed any more.
    if (mounted) await ref.read(scanControllerProvider.notifier).discardFound();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(scanControllerProvider, (previous, next) {
      _savePending(next);
      // The still photo replaces the preview: no camera while reading or
      // reviewing; back to the live camera when that's over.
      if (next is ScanWithPhoto) {
        _releaseCamera();
      } else if (previous is ScanWithPhoto) {
        _resumeCamera();
      }
      // A receipt or a bill to review (switching between the two keeps
      // the same review route open).
      if (next is ScanToReview && previous is! ScanToReview) _openResult();
    });
    final scan = ref.watch(scanControllerProvider);
    final reading = scan is ScanReading || scan is ScanRestoring;
    final busy = reading || _capturing;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppColors.scanBackground,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screenPaddingH,
              AppSpacing.screenPaddingTop,
              AppSpacing.screenPaddingH,
              _bottomPadding,
            ),
            child: Column(
              children: [
                _header(context),
                const SizedBox(height: AppSpacing.sectionGap),
                Expanded(child: _preview(scan)),
                const SizedBox(height: AppSpacing.sectionGap),
                _statusLine(scan),
                const SizedBox(height: AppSpacing.sectionGap),
                _controls(busy),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static const double _bottomPadding = 40;

  Widget _header(BuildContext context) {
    return Row(
      children: [
        ScanIconButton(
          icon: Icons.close,
          semanticLabel: context.l10n.commonClose,
          onTap: () => context.pop(),
        ),
        Expanded(
          child: Text(
            context.l10n.scanTitle,
            textAlign: TextAlign.center,
            style: AppTextStyles.sectionTitle.copyWith(
              color: AppColors.surface,
            ),
          ),
        ),
        // Same width either way, so the title stays centered.
        if (_status == _CameraStatus.ready && _hasFlash)
          ScanIconButton(
            icon: _torchOn ? Icons.flash_on : Icons.flash_off,
            semanticLabel: _torchOn
                ? context.l10n.scanFlashOff
                : context.l10n.scanFlashOn,
            onTap: _toggleTorch,
          )
        else
          const SizedBox.square(dimension: AppSpacing.minTouch),
      ],
    );
  }

  Widget _preview(ScanState scan) {
    final camera = _camera;
    final photo = scan is ScanWithPhoto ? scan.photo : null;
    final reading = scan is ScanReading || scan is ScanRestoring;
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppSpacing.heroCardRadius),
      child: ColoredBox(
        color: AppColors.scanSurface,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (photo != null)
              _StillPhoto(photo)
            else ...[
              if (_status == _CameraStatus.ready && camera != null)
                _CoverPreview(camera),
              if (_status == _CameraStatus.starting)
                const Center(
                  child: CircularProgressIndicator(color: AppColors.scanAccent),
                ),
              if (_status == _CameraStatus.problem) _problemView(),
            ],
            if (photo != null || _status != _CameraStatus.problem)
              ScanFrame(reading: reading),
            if (reading) _readingOverlay(),
          ],
        ),
      ),
    );
  }

  Widget _readingOverlay() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(color: AppColors.scanAccent),
          const SizedBox(height: AppSpacing.sectionGap),
          Text(
            context.l10n.scanReading,
            textAlign: TextAlign.center,
            style: AppTextStyles.bodyStrong.copyWith(color: AppColors.surface),
          ),
        ],
      ),
    );
  }

  Widget _problemView() {
    final problem = _problem ?? CameraProblem.other;
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.screenPaddingH),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.no_photography_outlined,
            color: AppColors.scanHint,
            size: _problemIconSize,
          ),
          const SizedBox(height: AppSpacing.sectionGap),
          Text(
            cameraProblemMessage(problem),
            textAlign: TextAlign.center,
            style: _hintStyle,
          ),
          if (problem != CameraProblem.noCamera)
            TextButton(
              onPressed: _startCamera,
              child: Text(context.l10n.commonRetry, style: _actionStyle),
            ),
        ],
      ),
    );
  }

  static const double _problemIconSize = 40;

  /// The line under the preview: the hint, "Fiş okunuyor…", or what went
  /// wrong with its action.
  Widget _statusLine(ScanState scan) {
    final controller = ref.read(scanControllerProvider.notifier);
    return switch (scan) {
      // "Fiş okunuyor…" is over the photo; the hint keeps its space so the
      // layout doesn't jump.
      ScanWithPhoto() => Visibility(
        visible: false,
        maintainSize: true,
        maintainAnimation: true,
        maintainState: true,
        child: Text(
          context.l10n.scanHint,
          textAlign: TextAlign.center,
          style: _hintStyle,
        ),
      ),
      ScanRejected(:final status) => _Banner(
        message: scanRejectedMessage(status),
        actionLabel: context.l10n.commonOk,
        onAction: controller.reset,
      ),
      ScanFailed(error: ScanError.dailyLimit) => _Banner(
        message: scanErrorMessage(ScanError.dailyLimit),
        actionLabel: context.l10n.entryManual,
        onAction: () => context.pushReplacement(AppRoutes.addExpense),
      ),
      ScanFailed(:final error, :final canRetry) => _Banner(
        message: scanErrorMessage(error),
        actionLabel: canRetry
            ? context.l10n.commonRetry
            : context.l10n.commonOk,
        onAction: canRetry ? controller.retry : controller.reset,
      ),
      _ => Text(
        context.l10n.scanHint,
        textAlign: TextAlign.center,
        style: _hintStyle,
      ),
    };
  }

  Widget _controls(bool busy) {
    final canShoot = _status == _CameraStatus.ready && !busy;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: _controlsPaddingH),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          ScanIconButton(
            icon: Icons.photo_outlined,
            semanticLabel: context.l10n.scanGallery,
            large: true,
            onTap: busy ? null : _pickFromGallery,
          ),
          _Shutter(onTap: canShoot ? _takePicture : null),
          const SizedBox(width: ScanIconButton.largeSize),
        ],
      ),
    );
  }

  static const double _controlsPaddingH = 12;

  TextStyle get _hintStyle => AppTextStyles.control.copyWith(
    fontWeight: FontWeight.w400,
    color: AppColors.scanHint,
  );

  TextStyle get _actionStyle =>
      AppTextStyles.link.copyWith(color: AppColors.scanAccent);
}

/// The camera image filling the preview area (cropped, never stretched).
class _CoverPreview extends StatelessWidget {
  const _CoverPreview(this.camera);

  final CameraController camera;

  @override
  Widget build(BuildContext context) {
    final size = camera.value.previewSize;
    if (size == null) return CameraPreview(camera);
    return FittedBox(
      fit: BoxFit.cover,
      clipBehavior: Clip.hardEdge,
      // previewSize is landscape; the phone is held upright.
      child: SizedBox(
        width: size.height,
        height: size.width,
        child: CameraPreview(camera),
      ),
    );
  }
}

/// The photo being read, filling the preview area, slightly dimmed so the
/// frame, spinner and "Fiş okunuyor…" stand out.
class _StillPhoto extends StatelessWidget {
  const _StillPhoto(this.photo);

  final Uint8List photo;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.memory(
          photo,
          fit: BoxFit.cover,
          gaplessPlayback: true,
          // A photo the phone can't decode still gets read by the server.
          errorBuilder: (context, error, stack) => const SizedBox.shrink(),
        ),
        const ColoredBox(color: AppColors.scanDim),
      ],
    );
  }
}

/// The round white shutter button (78, with a 60 inner disc).
class _Shutter extends StatelessWidget {
  const _Shutter({required this.onTap});

  final VoidCallback? onTap;

  static const double _size = 78;
  static const double _inner = 60;
  static const double _ring = 4;
  static const double _disabledOpacity = 0.4;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: context.l10n.scanShutter,
      child: GestureDetector(
        onTap: onTap,
        child: Opacity(
          opacity: onTap == null ? _disabledOpacity : 1,
          child: Container(
            width: _size,
            height: _size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.surface, width: _ring),
            ),
            alignment: Alignment.center,
            child: Container(
              width: _inner,
              height: _inner,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.surface,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// What went wrong, with one action, above the buttons.
class _Banner extends StatelessWidget {
  const _Banner({
    required this.message,
    required this.actionLabel,
    required this.onAction,
  });

  final String message;
  final String actionLabel;
  final VoidCallback onAction;

  static const double _padding = 14;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(_padding, _padding, 4, _padding),
      decoration: BoxDecoration(
        color: AppColors.scanButton,
        borderRadius: BorderRadius.circular(AppSpacing.innerBoxRadius),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              message,
              style: AppTextStyles.control.copyWith(color: AppColors.surface),
            ),
          ),
          TextButton(
            onPressed: onAction,
            child: Text(
              actionLabel,
              style: AppTextStyles.link.copyWith(color: AppColors.scanAccent),
            ),
          ),
        ],
      ),
    );
  }
}
