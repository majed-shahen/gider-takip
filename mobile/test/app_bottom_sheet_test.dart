import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/core/widgets/app_bottom_sheet.dart';
import 'package:mobile/core/widgets/user_avatar.dart';

import 'helpers/pump_app.dart';

// A phone in logical pixels, like pumpApp (390×844 at 3×).
const _screenHeight = 844.0;
const _dpr = 3.0;

/// Android 3-button navigation bar height (logical px).
const _navBar = 48.0;

/// A typical on-screen keyboard height (logical px).
const _keyboard = 300.0;

/// Puts a navigation bar (and optionally a keyboard) at the bottom of the
/// test screen. FakeViewPadding takes physical pixels.
void _setBottomInsets(WidgetTester tester, {bool keyboardOpen = false}) {
  tester.view.viewPadding = const FakeViewPadding(bottom: _navBar * _dpr);
  if (keyboardOpen) {
    tester.view.viewInsets = const FakeViewPadding(bottom: _keyboard * _dpr);
    tester.view.padding = FakeViewPadding.zero; // the keyboard covers the bar
  } else {
    tester.view.padding = const FakeViewPadding(bottom: _navBar * _dpr);
  }
}

/// Opens a sheet with a "Kaydet" button using [open], on a phone screen.
Future<void> _pumpSheet(
  WidgetTester tester,
  void Function(BuildContext context) open,
) async {
  tester.view.physicalSize = const Size(390 * _dpr, _screenHeight * _dpr);
  tester.view.devicePixelRatio = _dpr;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    testMaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => open(context),
              child: const Text('Aç'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Aç'));
  await tester.pumpAndSettle();
}

Widget _sheetContent(BuildContext context) => Padding(
  padding: const EdgeInsets.all(16),
  child: Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Text('Başlık'),
      FilledButton(onPressed: () {}, child: const Text('Kaydet')),
    ],
  ),
);

double _buttonBottom(WidgetTester tester) =>
    tester.getRect(find.widgetWithText(FilledButton, 'Kaydet')).bottom;

void main() {
  testWidgets('control: a plain sheet puts the button behind the nav bar', (
    tester,
  ) async {
    // Proves the test can see the bug: this is what every sheet did before.
    await _pumpSheet(tester, (context) {
      _setBottomInsets(tester);
      showModalBottomSheet<void>(
        context: context,
        useSafeArea: true,
        builder: _sheetContent,
      );
    });

    expect(_buttonBottom(tester), greaterThan(_screenHeight - _navBar));
  });

  testWidgets('showAppBottomSheet keeps the button above the nav bar', (
    tester,
  ) async {
    await _pumpSheet(tester, (context) {
      _setBottomInsets(tester);
      showAppBottomSheet<void>(context: context, builder: _sheetContent);
    });

    expect(_buttonBottom(tester), lessThanOrEqualTo(_screenHeight - _navBar));
  });

  testWidgets('showAppBottomSheet keeps the button above the keyboard', (
    tester,
  ) async {
    await _pumpSheet(tester, (context) {
      _setBottomInsets(tester, keyboardOpen: true);
      showAppBottomSheet<void>(context: context, builder: _sheetContent);
    });

    expect(_buttonBottom(tester), lessThanOrEqualTo(_screenHeight - _keyboard));
    // Lifted by the keyboard only, not keyboard + nav bar.
    expect(
      _buttonBottom(tester),
      greaterThan(_screenHeight - _keyboard - _navBar),
    );
  });

  testWidgets('real sheet: "Kaydet" in Adını düzenle is fully visible', (
    tester,
  ) async {
    await pumpApp(tester);
    _setBottomInsets(tester);
    await tester.pumpAndSettle();

    // Home → Profil → Düzenle.
    await tester.tap(find.byType(UserAvatar));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Düzenle'));
    await tester.pumpAndSettle();

    expect(find.text('Adını düzenle'), findsOneWidget);
    expect(_buttonBottom(tester), lessThanOrEqualTo(_screenHeight - _navBar));
  });
}
