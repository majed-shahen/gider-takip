import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/features/bank/data/sms_source.dart';
import 'package:mobile/features/bank/providers/bank_providers.dart';

import 'helpers/fake_backend.dart';

/// Ö1: an SMS without a date in its text reaches the app up to three ways
/// (inbox, live broadcast, paste), each with a slightly different time.
/// It must become one suggestion.
void main() {
  const noDate =
      "**** 4417 kartınızla ŞOK MARKET'ten 380,05 TL harcama yapılmıştır.";

  late FakeBackend backend;
  late ProviderContainer container;

  setUp(() async {
    backend = FakeBackend();
    container = backend.container();
    await FakeBackend.loaded(container);
    await container.read(bankTransactionsProvider.future);
  });
  tearDown(() => container.dispose());

  BankTransactionsNotifier notifier() =>
      container.read(bankTransactionsProvider.notifier);
  int candidates() => container.read(bankTransactionsProvider).value!.length;

  test('inbox + live + paste of the same SMS: one candidate', () async {
    final before = candidates();
    final today = DateTime.now();
    final day = DateTime(today.year, today.month, today.day, 12);

    expect(
      await notifier().addSms([
        RawSms(body: noDate, sender: 'GARANTI', receivedAt: day),
      ]),
      1,
    );
    // The live broadcast's time is a few seconds later.
    expect(
      await notifier().addSms([
        RawSms(
          body: noDate,
          sender: 'GARANTI',
          receivedAt: day.add(const Duration(seconds: 2)),
        ),
      ]),
      0,
    );
    expect(await notifier().addPasted(noDate), PasteResult.alreadyKnown);
    expect(candidates(), before + 1);
  });

  test('pasted twice a minute apart: one candidate', () async {
    final before = candidates();
    expect(await notifier().addPasted(noDate), PasteResult.added);
    expect(await notifier().addPasted(noDate), PasteResult.alreadyKnown);
    expect(candidates(), before + 1);
  });
}
