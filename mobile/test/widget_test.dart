import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:mobile/main.dart';

void main() {
  setUpAll(() {
    // Tests have no network; fall back to the default font.
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('App starts on Home with the bottom nav', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: App()));
    await tester.pumpAndSettle();

    expect(find.text('Ana Sayfa'), findsOneWidget);
    expect(find.text('Geçmiş'), findsOneWidget);
    expect(find.text('Ortak Ev'), findsOneWidget);
    expect(find.text('Rapor'), findsOneWidget);

    await tester.tap(find.byTooltip('Gider ekle'));
    await tester.pumpAndSettle();
    expect(find.text('Gider Ekle'), findsOneWidget);
    expect(find.text('Rapor'), findsNothing);
  });
}
