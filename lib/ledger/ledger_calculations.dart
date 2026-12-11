import 'models.dart';

class LedgerSummary {
  LedgerSummary(Iterable<LedgerEntry> entries) {
    for (final entry in entries) {
      if (entry.type == EntryType.expense) {
        expense += entry.amountMinor;
      } else {
        income += entry.amountMinor;
      }
    }
  }

  LedgerSummary.totals({this.expense = 0, this.income = 0});

  int expense = 0;
  int income = 0;
  int get balance => income - expense;
}

Map<DateTime, List<LedgerEntry>> groupByDay(Iterable<LedgerEntry> entries) {
  final groups = <DateTime, List<LedgerEntry>>{};
  DateTime? lastDay;
  List<LedgerEntry>? lastBucket;
  for (final entry in entries) {
    final occurred = entry.occurredAt;
    if (lastDay != null &&
        occurred.year == lastDay.year &&
        occurred.month == lastDay.month &&
        occurred.day == lastDay.day) {
      lastBucket!.add(entry);
      continue;
    }
    final day = DateTime(occurred.year, occurred.month, occurred.day);
    final bucket = groups.putIfAbsent(day, () => []);
    bucket.add(entry);
    lastDay = day;
    lastBucket = bucket;
  }
  return groups;
}
