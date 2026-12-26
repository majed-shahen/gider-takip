import 'package:flutter/material.dart';

import '../utils/date_format.dart';
import '../l10n/l10n.dart';

/// What to do with an expense dated in a past month (task 41).
enum PastMonthChoice {
  /// Count it in its own month ("Kasım'a kaydet").
  original,

  /// Count it today ("Bu aya kaydet").
  thisMonth,

  /// Pick another date first ("Tarihi değiştir").
  change,
}

/// True when [date] is in a month before [now]'s (any earlier year too).
bool isPastMonth(DateTime date, DateTime now) =>
    date.year < now.year || (date.year == now.year && date.month < now.month);

/// "Bu fiş 25 Kasım tarihli." / "Bu fiş 25 Kasım 2024 tarihli." (another
/// year). [noun]: pastMonthNounReceipt / pastMonthNounExpense.
String pastMonthTitle(String noun, DateTime date, DateTime now) {
  final day = date.year == now.year ? formatDayMonth(date) : formatDate(date);
  return currentL10n.pastMonthTitle(noun, day);
}

/// "Kasım'a kaydet", "Eylül'e kaydet". Another year: "O tarihe kaydet" (a
/// year's suffix depends on how it's read aloud, so it's left out).
String pastMonthOriginalLabel(DateTime date, DateTime now) {
  if (date.year != now.year) return currentL10n.pastMonthOtherYear;
  final month = monthName(date);
  return currentL10n.pastMonthSaveTo(month, _dativeSuffix(month));
}

/// Turkish vowel harmony on the last vowel: e i ö ü → 'e', else 'a'.
/// Only the Turkish text uses it; English ignores {suffix}.
String _dativeSuffix(String word) {
  const front = 'eiöüEİÖÜ';
  const back = 'aıouAIOU';
  for (var i = word.length - 1; i >= 0; i--) {
    if (front.contains(word[i])) return 'e';
    if (back.contains(word[i])) return 'a';
  }
  return 'a';
}

/// Asks where an expense dated [date] (a past month) is counted. Null when
/// dismissed (nothing is saved).
Future<PastMonthChoice?> showPastMonthDialog(
  BuildContext context, {
  required String noun,
  required DateTime date,
  required DateTime now,
}) {
  return showDialog<PastMonthChoice>(
    context: context,
    builder: (dialogContext) {
      void pick(PastMonthChoice choice) =>
          Navigator.of(dialogContext).pop(choice);
      return AlertDialog(
        title: Text(pastMonthTitle(noun, date, now)),
        actionsOverflowDirection: VerticalDirection.down,
        actionsOverflowButtonSpacing: 4,
        actions: [
          TextButton(
            onPressed: () => pick(PastMonthChoice.change),
            child: Text(dialogContext.l10n.pastMonthChangeDate),
          ),
          TextButton(
            onPressed: () => pick(PastMonthChoice.thisMonth),
            child: Text(dialogContext.l10n.pastMonthThisMonth),
          ),
          TextButton(
            onPressed: () => pick(PastMonthChoice.original),
            child: Text(pastMonthOriginalLabel(date, now)),
          ),
        ],
      );
    },
  );
}
