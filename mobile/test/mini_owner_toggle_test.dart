import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/features/scan/presentation/widgets/mini_owner_toggle.dart';

import 'helpers/pump_app.dart';

void main() {
  /// The toggle on a phone-width item row, with [label] on "Kişi…".
  Future<Size> pumpToggle(WidgetTester tester, String? label) async {
    await tester.pumpWidget(
      testMaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 360,
            child: Row(
              children: [
                const Expanded(child: Text('Şampuan · ₺89,90')),
                MiniOwnerToggle(
                  shared: label != null,
                  peopleLabel: label,
                  onChanged: (_) {},
                  onPeople: () {},
                  onDisabledTap: () {},
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return tester.getSize(find.byType(MiniOwnerToggle));
  }

  testWidgets('a long name on "Kişi…" is cut, the toggle keeps its size', (
    tester,
  ) async {
    final normal = await pumpToggle(tester, null);
    for (final name in ['Abdurrahman', 'Abdurrahmanoğullarıbeyzadeleri']) {
      final size = await pumpToggle(tester, name);
      expect(tester.takeException(), isNull, reason: name); // no overflow
      expect(size, normal, reason: name);
      final text = tester.widget<Text>(find.text(name));
      expect(text.maxLines, 1);
      expect(text.overflow, TextOverflow.ellipsis);
    }
  });
}
