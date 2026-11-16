/// Formats an amount as Turkish lira: `₺8.320,00`, `₺22.000`, `-₺183,40`.
String formatTry(num amount, {int decimals = 2}) {
  final parts = amount.abs().toStringAsFixed(decimals).split('.');
  final whole = parts[0];

  // Group the whole part in threes with "." as the thousands separator.
  final grouped = StringBuffer();
  for (var i = 0; i < whole.length; i++) {
    if (i > 0 && (whole.length - i) % 3 == 0) grouped.write('.');
    grouped.write(whole[i]);
  }

  final fraction = decimals > 0 ? ',${parts[1]}' : '';
  final sign = amount < 0 ? '-' : '';
  return '$sign₺$grouped$fraction';
}
