import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:mobile/core/config/brandfetch_config.dart';
import 'package:mobile/core/theme/app_colors.dart';
import 'package:mobile/core/widgets/icon_tile.dart';
import 'package:mobile/core/widgets/merchant_logo.dart';

import 'helpers/pump_app.dart';

// flutter_test answers every HTTP request with an error, so these tests
// also cover "offline": no real network is used.
void main() {
  Future<void> pumpLogo(
    WidgetTester tester, {
    String? clientId,
    String? merchant,
    String? badge,
  }) async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [brandfetchClientIdProvider.overrideWithValue(clientId)],
        child: testMaterialApp(
          home: Scaffold(
            body: MerchantLogo(
              merchant: merchant,
              badge: badge,
              fallback: IconTile.text(
                badge ?? '?',
                colors: CategoryColor.market,
              ),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('no Client ID: always the text badge, no image request', (
    tester,
  ) async {
    await pumpLogo(tester, merchant: 'ŞOK Market', badge: 'ŞOK');

    expect(find.text('ŞOK'), findsOneWidget);
    expect(find.byType(Image), findsNothing);
  });

  testWidgets('unknown shop: the text badge, no image request', (tester) async {
    await pumpLogo(
      tester,
      clientId: 'test-client',
      merchant: 'Kahve Dünyası',
      badge: 'KAHV',
    );

    expect(find.text('KAHV'), findsOneWidget);
    expect(find.byType(Image), findsNothing);
  });

  testWidgets('known shop: loads the Brandfetch logo, badge while loading '
      'and after a failed load', (tester) async {
    await pumpLogo(
      tester,
      clientId: 'test-client',
      merchant: 'ŞOK MARKETLER TİC. A.Ş.',
      badge: 'ŞOK',
    );

    final image = tester.widget<Image>(find.byType(Image));
    final provider = image.image as ResizeImage;
    expect(
      (provider.imageProvider as NetworkImage).url,
      brandfetchLogoUrl('sokmarket.com.tr', 'test-client', px: 80),
    );
    // Still loading: the badge stands in for the logo.
    expect(find.text('ŞOK'), findsOneWidget);

    // Let the (failing) request finish: the badge stays, no broken image.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();
    expect(find.text('ŞOK'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
