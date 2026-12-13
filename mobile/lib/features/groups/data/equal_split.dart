/// How add_group_expense (0003) splits an amount between a group's current
/// members: equal shares, and the leftover kuruş go to the payer.
/// 10000 between 3 → payer 3334, the others 3333 each.
({int each, int payer}) equalSplit(int amountKurus, int memberCount) {
  if (memberCount <= 0) return (each: 0, payer: amountKurus);
  final each = amountKurus ~/ memberCount;
  return (each: each, payer: amountKurus - each * (memberCount - 1));
}

/// Gider Ekle "Kişiye özel" (task 38): [amountKurus] equally between
/// [people] (user ids); the leftover kuruş go to [payerId], like
/// add_group_expense. The shares add_group_expense_shares (0019) saves.
/// 1001 between two → payer 501, the other 500.
Map<String, int> peopleSplit(
  int amountKurus,
  List<String> people,
  String payerId,
) {
  if (people.isEmpty) return {payerId: amountKurus};
  final each = amountKurus ~/ people.length;
  final shares = {for (final id in people) id: each};
  shares[payerId] = (shares[payerId] ?? 0) + amountKurus - each * people.length;
  return shares;
}
