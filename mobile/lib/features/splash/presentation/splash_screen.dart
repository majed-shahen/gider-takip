import 'dart:async';
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../auth/providers/auth_provider.dart';
import '../../notifications/providers/notification_providers.dart';
import '../providers/splash_image_provider.dart';
import 'splash_geometry.dart';
import 'widgets/split_receipts.dart';
import '../../../core/l10n/l10n.dart';

/// Açılış — docs/design/screens/SplashB.dc.html
///
/// The first frame looks exactly like the native splash (same image, same
/// size, screen center — see SplashGeometry). Then the receipt moves up and
/// turns into the middle SplashB receipt, the side receipts slide out, the
/// text fades in, and the app continues to Onboarding or Home.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  static const animationDuration = Duration(milliseconds: 900);

  /// How long the splash stays visible, counted from its first frame.
  static const totalDuration = Duration(milliseconds: 1800);

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: SplashScreen.animationDuration,
  );

  // Timeline within the 900 ms (fractions of it).
  late final _move = _interval(0, 500, Curves.easeInOutCubic);
  late final _crossFade = _interval(150, 450, Curves.easeInOut);
  late final _sides = _interval(300, 800, Curves.easeOutBack);
  late final _text = _interval(450, 900, Curves.easeOut);

  Timer? _timer;

  CurvedAnimation _interval(int startMs, int endMs, Curve curve) {
    final total = SplashScreen.animationDuration.inMilliseconds;
    return CurvedAnimation(
      parent: _controller,
      curve: Interval(startMs / total, endMs / total, curve: curve),
    );
  }

  @override
  void initState() {
    super.initState();
    // Start only once the first frame is on screen. The native splash stays
    // until then, and in debug builds the first frame can take a second.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _controller.forward();
      _timer = Timer(SplashScreen.totalDuration, _continue);
    });
  }

  /// go() replaces the stack, so Back cannot return to the splash. The
  /// target route fades in (see fadePage in app_router.dart).
  void _continue() {
    if (!mounted) return;
    final signedIn = ref.read(authProvider) != null;
    final router = GoRouter.of(context);
    router.go(signedIn ? AppRoutes.home : AppRoutes.onboarding);
    // A notification started the app (task 35): open its screen on top of
    // Home, so Back returns Home. Once Home is in place (next frame).
    final route = ref.read(pendingNotificationRouteProvider.notifier).take();
    if (signedIn && route != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => router.push(route));
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    for (final a in [_move, _crossFade, _sides, _text]) {
      a.dispose();
    }
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Full screen, not the SafeArea: the native splash is centered on the
    // whole display.
    final geometry = SplashGeometry(
      screenSize: MediaQuery.sizeOf(context),
      padding: MediaQuery.paddingOf(context),
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppColors.primary,
        body: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) => Stack(
            children: [
              // Side receipts, behind the middle one.
              Positioned.fromRect(
                rect: geometry.receiptsBoxRect,
                child: FittedBox(child: SplitReceipts(progress: _sides.value)),
              ),
              ..._movingReceipt(geometry),
              _fadingIn(
                top: geometry.wordmarkTop,
                child: Text(
                  'Payım',
                  style: AppTextStyles.splashWordmark,
                  textAlign: TextAlign.center,
                ),
              ),
              _fadingIn(
                top: geometry.taglineTop,
                child: Text(
                  context.l10n.splashTagline,
                  style: AppTextStyles.body.copyWith(
                    color: AppColors.surface.withValues(alpha: 0.88),
                    height: 1.3,
                  ),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                ),
              ),
              _fadingIn(top: geometry.dotsTop, child: const _Dots()),
            ],
          ),
        ),
      ),
    );
  }

  /// The receipt moving from the native splash position to the middle of the
  /// SplashB layout: the native PNG cross-fading into the drawn receipt.
  /// Both are sized by the receipt body width, so they move together.
  List<Widget> _movingReceipt(SplashGeometry geometry) {
    final start = geometry.nativeBodyRect;
    final end = geometry.finalBodyRect;
    final t = _move.value;
    final left = lerpDouble(start.left, end.left, t)!;
    final top = lerpDouble(start.top, end.top, t)!;
    final width = lerpDouble(start.width, end.width, t)!;

    // Image scale: the receipt body in the PNG fills [width].
    final s = width / SplashGeometry.bodyInImagePx.width;
    final body = SplashGeometry.bodyInImagePx;
    final imageSize = SplashGeometry.imagePx * s;

    return [
      Positioned(
        key: const ValueKey('splash-native-image'),
        left: left - body.left * s,
        top: top - body.top * s,
        width: imageSize,
        height: imageSize,
        child: Opacity(
          opacity: 1 - _crossFade.value,
          child: const _NativeSplashImage(),
        ),
      ),
      Positioned(
        key: const ValueKey('splash-middle-receipt'),
        left: left,
        top: top,
        width: width,
        height: width * end.height / end.width,
        child: Opacity(
          opacity: _crossFade.value,
          child: const SplashReceipt(badge: ReceiptBadge.pie),
        ),
      ),
    ];
  }

  /// Full-width, centered, fading in with a small upward move.
  Widget _fadingIn({required double top, required Widget child}) {
    const rise = 8.0;
    final t = _text.value;
    return Positioned(
      top: top + rise * (1 - t),
      left: SplashGeometry.sidePadding,
      right: SplashGeometry.sidePadding,
      child: Opacity(opacity: t, child: child),
    );
  }
}

/// The native splash PNG: the pre-decoded image when available (drawn on the
/// very first frame), otherwise Image.asset (tests).
class _NativeSplashImage extends ConsumerWidget {
  const _NativeSplashImage();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final image = ref.watch(splashImageProvider);
    if (image != null) {
      return RawImage(image: image, fit: BoxFit.fill);
    }
    return Image.asset(splashImageAsset, fit: BoxFit.fill);
  }
}

/// The three small dots at the bottom: white, orange, faded white.
class _Dots extends StatelessWidget {
  const _Dots();

  static const double _size = SplashGeometry.dotSize;

  @override
  Widget build(BuildContext context) {
    final colors = [
      AppColors.surface,
      AppColors.warning,
      AppColors.surface.withValues(alpha: 0.4),
    ];
    return ExcludeSemantics(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (final (i, color) in colors.indexed) ...[
            if (i > 0) const SizedBox(width: 8),
            Container(
              width: _size,
              height: _size,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(_size / 2),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
