/// How add_group_expense (0003) splits an amount between a group's current
/// members: equal shares, and the leftover kuruş go to the payer.
/// 10000 between 3 → payer 3334, the others 3333 each.
({int each, int payer}) equalSplit(int amountKurus, int memberCount) {
  if (memberCount <= 0) return (each: 0, payer: amountKurus);
  final each = amountKurus ~/ memberCount;
  return (each: each, payer: amountKurus - each * (memberCount - 1));
}
