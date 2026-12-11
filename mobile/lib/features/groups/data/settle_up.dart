/// One payment that settles (part of) a group's balances:
/// [fromUserId] pays [toUserId] [amountKurus].
class Transfer {
  const Transfer({
    required this.fromUserId,
    required this.toUserId,
    required this.amountKurus,
  });

  final String fromUserId;
  final String toUserId;
  final int amountKurus;

  @override
  bool operator ==(Object other) =>
      other is Transfer &&
      other.fromUserId == fromUserId &&
      other.toUserId == toUserId &&
      other.amountKurus == amountKurus;

  @override
  int get hashCode => Object.hash(fromUserId, toUserId, amountKurus);

  @override
  String toString() => 'Transfer($fromUserId → $toUserId: $amountKurus)';
}

/// Turns a group's net balances (user id → net kuruş, positive = is owed,
/// see group_balances) into a short list of payments that settles them all:
/// "Ahmet → sana ₺275", "Yusuf → sana ₺140".
///
/// Greedy: the one who owes most pays the one who is owed most, as much as
/// both allow, until everyone is at 0. Each step settles at least one
/// person, so there are at most n − 1 payments. Integer kuruş only; ties are
/// broken by user id so the result is always the same.
///
/// The nets of a group add up to 0 (the view guarantees it). If they don't,
/// the leftover is ignored rather than invented.
List<Transfer> simplifyDebts(Map<String, int> nets) {
  int byAmountThenId(MapEntry<String, int> a, MapEntry<String, int> b) {
    final byAmount = b.value.compareTo(a.value);
    return byAmount != 0 ? byAmount : a.key.compareTo(b.key);
  }

  // Both lists hold positive amounts, largest first.
  final creditors = [
    for (final e in nets.entries)
      if (e.value > 0) MapEntry(e.key, e.value),
  ];
  final debtors = [
    for (final e in nets.entries)
      if (e.value < 0) MapEntry(e.key, -e.value),
  ];

  final transfers = <Transfer>[];
  while (creditors.isNotEmpty && debtors.isNotEmpty) {
    creditors.sort(byAmountThenId);
    debtors.sort(byAmountThenId);
    final creditor = creditors.first;
    final debtor = debtors.first;
    final amount = creditor.value < debtor.value
        ? creditor.value
        : debtor.value;

    transfers.add(
      Transfer(
        fromUserId: debtor.key,
        toUserId: creditor.key,
        amountKurus: amount,
      ),
    );
    _reduce(creditors, amount);
    _reduce(debtors, amount);
  }
  return transfers;
}

/// Takes [amount] off the first entry; removes it when it reaches 0.
void _reduce(List<MapEntry<String, int>> entries, int amount) {
  final first = entries.first;
  final rest = first.value - amount;
  if (rest == 0) {
    entries.removeAt(0);
  } else {
    entries[0] = MapEntry(first.key, rest);
  }
}
