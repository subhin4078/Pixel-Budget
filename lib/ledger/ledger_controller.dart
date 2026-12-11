import 'package:flutter/foundation.dart';
import 'ledger_calculations.dart';
import 'ledger_repository.dart';
import 'ledger_validation.dart';
import 'models.dart';

class LedgerController extends ChangeNotifier {
  LedgerController(this.repository, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now {
    selectedMonth = DateTime(now.year, now.month);
    _selectedMonthKey = _monthKey(selectedMonth);
  }
  final LedgerRepository repository;
  final DateTime Function() _clock;
  static final _emptySummary = LedgerSummary.totals();
  final Map<int, LedgerEntry> _entryById = {};
  final Map<int, List<LedgerEntry>> _entriesByMonth = {};
  final Map<int, List<LedgerEntry>> _unmodifiableByMonth = {};
  final List<int> _sortedMonthKeys = [];
  final Map<int, LedgerSummary> _monthSummaries = {};
  final Map<int, LedgerSummary> _daySummaries = {};
  final Map<String, int> _categoryUseCounts = {};
  final Map<int, Map<EntryType, Map<LedgerCategory, int>>>
  _categoryAmountsCache = {};
  LedgerSummary _allTimeSummary = LedgerSummary.totals();
  List<LedgerEntry>? _visibleRecordsCache;
  List<LedgerCategory>? _cachedCategoriesSource;
  Map<String, int>? _cachedOrderSource;
  final Map<EntryType, List<LedgerCategory>> _pickerCache = {};
  bool loading = true;
  String? error;
  late DateTime selectedMonth;
  late int _selectedMonthKey;
  EntryType? recordFilter;

  static int _monthKey(DateTime date) => date.year * 12 + date.month;
  static int _dayKey(DateTime date) =>
      date.year * 10000 + date.month * 100 + date.day;

  static int _compareEntries(LedgerEntry a, LedgerEntry b) {
    final dateOrder = b.occurredAt.compareTo(a.occurredAt);
    if (dateOrder != 0) return dateOrder;
    return (b.id ?? 0).compareTo(a.id ?? 0);
  }

  static int _insertionIndex(List<LedgerEntry> list, LedgerEntry entry) {
    if (list.isEmpty || _compareEntries(entry, list.first) <= 0) return 0;
    var low = 0;
    var high = list.length;
    while (low < high) {
      final mid = (low + high) >> 1;
      if (_compareEntries(entry, list[mid]) < 0) {
        high = mid;
      } else {
        low = mid + 1;
      }
    }
    return low;
  }

  static int _findIndex(List<LedgerEntry> list, LedgerEntry target) {
    var low = 0;
    var high = list.length;
    while (low < high) {
      final mid = (low + high) >> 1;
      final cmp = _compareEntries(target, list[mid]);
      if (cmp == 0) {
        if (list[mid].id == target.id) return mid;
        for (var i = mid - 1; i >= 0 && _compareEntries(target, list[i]) == 0; i--) {
          if (list[i].id == target.id) return i;
        }
        for (var i = mid + 1; i < list.length && _compareEntries(target, list[i]) == 0; i++) {
          if (list[i].id == target.id) return i;
        }
        break;
      }
      if (cmp < 0) {
        high = mid;
      } else {
        low = mid + 1;
      }
    }
    return list.indexWhere((item) => item.id == target.id);
  }

  static LedgerSummary _adjustSummary(
    LedgerSummary current,
    LedgerEntry entry,
    int sign,
  ) {
    final delta = entry.amountMinor * sign;
    return entry.type == EntryType.expense
        ? LedgerSummary.totals(
          expense: current.expense + delta,
          income: current.income,
        )
        : LedgerSummary.totals(
          expense: current.expense,
          income: current.income + delta,
        );
  }

  void _insertMonthKey(int monthKey) {
    if (_sortedMonthKeys.isEmpty || monthKey > _sortedMonthKeys.first) {
      _sortedMonthKeys.insert(0, monthKey);
      return;
    }
    var low = 0;
    var high = _sortedMonthKeys.length;
    while (low < high) {
      final mid = (low + high) >> 1;
      if (monthKey > _sortedMonthKeys[mid]) {
        high = mid;
      } else {
        low = mid + 1;
      }
    }
    _sortedMonthKeys.insert(low, monthKey);
  }

  void _indexEntry(LedgerEntry entry) {
    if (entry.id != null) _entryById[entry.id!] = entry;
    final monthKey = _monthKey(entry.occurredAt);
    final bucket = _entriesByMonth[monthKey];
    if (bucket == null) {
      _entriesByMonth[monthKey] = [entry];
      _insertMonthKey(monthKey);
    } else {
      bucket.insert(_insertionIndex(bucket, entry), entry);
    }
    _unmodifiableByMonth.remove(monthKey);
    _categoryAmountsCache.remove(monthKey);
    if (monthKey == _selectedMonthKey) _visibleRecordsCache = null;
    _allTimeSummary = _adjustSummary(_allTimeSummary, entry, 1);
    _monthSummaries[monthKey] = _adjustSummary(
      _monthSummaries[monthKey] ?? _emptySummary,
      entry,
      1,
    );
    final dayKey = _dayKey(entry.occurredAt);
    _daySummaries[dayKey] = _adjustSummary(
      _daySummaries[dayKey] ?? _emptySummary,
      entry,
      1,
    );
    _categoryUseCounts.update(
      entry.category.name,
      (count) => count + 1,
      ifAbsent: () => 1,
    );
  }

  void _unindexEntry(LedgerEntry entry) {
    if (entry.id != null) _entryById.remove(entry.id!);
    final monthKey = _monthKey(entry.occurredAt);
    final bucket = _entriesByMonth[monthKey];
    if (bucket != null) {
      final idx = _findIndex(bucket, entry);
      if (idx >= 0) bucket.removeAt(idx);
      if (bucket.isEmpty) {
        _entriesByMonth.remove(monthKey);
        _sortedMonthKeys.remove(monthKey);
        _monthSummaries.remove(monthKey);
      } else {
        _monthSummaries[monthKey] = _adjustSummary(
          _monthSummaries[monthKey] ?? _emptySummary,
          entry,
          -1,
        );
      }
    }
    _unmodifiableByMonth.remove(monthKey);
    _categoryAmountsCache.remove(monthKey);
    if (monthKey == _selectedMonthKey) _visibleRecordsCache = null;
    _allTimeSummary = _adjustSummary(_allTimeSummary, entry, -1);
    final dayKey = _dayKey(entry.occurredAt);
    final updatedDay = _adjustSummary(
      _daySummaries[dayKey] ?? _emptySummary,
      entry,
      -1,
    );
    if (updatedDay.expense == 0 && updatedDay.income == 0) {
      _daySummaries.remove(dayKey);
    } else {
      _daySummaries[dayKey] = updatedDay;
    }
    final nextCount = (_categoryUseCounts[entry.category.name] ?? 1) - 1;
    if (nextCount <= 0) {
      _categoryUseCounts.remove(entry.category.name);
    } else {
      _categoryUseCounts[entry.category.name] = nextCount;
    }
  }

  void _rebuildIndexes(List<LedgerEntry> entries) {
    _entryById.clear();
    _entriesByMonth.clear();
    _unmodifiableByMonth.clear();
    _sortedMonthKeys.clear();
    _monthSummaries.clear();
    _daySummaries.clear();
    _categoryUseCounts.clear();
    _categoryAmountsCache.clear();
    _visibleRecordsCache = null;
    var totalExpense = 0;
    var totalIncome = 0;
    final monthExpense = <int, int>{};
    final monthIncome = <int, int>{};
    final dayExpense = <int, int>{};
    final dayIncome = <int, int>{};
    for (final entry in entries) {
      if (entry.id != null) _entryById[entry.id!] = entry;
      final monthKey = _monthKey(entry.occurredAt);
      final dayKey = _dayKey(entry.occurredAt);
      (_entriesByMonth[monthKey] ??= []).add(entry);
      if (entry.type == EntryType.expense) {
        totalExpense += entry.amountMinor;
        monthExpense.update(
          monthKey,
          (v) => v + entry.amountMinor,
          ifAbsent: () => entry.amountMinor,
        );
        dayExpense.update(
          dayKey,
          (v) => v + entry.amountMinor,
          ifAbsent: () => entry.amountMinor,
        );
      } else {
        totalIncome += entry.amountMinor;
        monthIncome.update(
          monthKey,
          (v) => v + entry.amountMinor,
          ifAbsent: () => entry.amountMinor,
        );
        dayIncome.update(
          dayKey,
          (v) => v + entry.amountMinor,
          ifAbsent: () => entry.amountMinor,
        );
      }
      _categoryUseCounts.update(
        entry.category.name,
        (count) => count + 1,
        ifAbsent: () => 1,
      );
    }
    _allTimeSummary = LedgerSummary.totals(
      expense: totalExpense,
      income: totalIncome,
    );
    for (final entry in _entriesByMonth.entries) {
      final bucket = entry.value;
      var sorted = true;
      for (var i = 1; i < bucket.length; i++) {
        if (_compareEntries(bucket[i - 1], bucket[i]) > 0) {
          sorted = false;
          break;
        }
      }
      if (!sorted) bucket.sort(_compareEntries);
      final key = entry.key;
      _sortedMonthKeys.add(key);
      _monthSummaries[key] = LedgerSummary.totals(
        expense: monthExpense[key] ?? 0,
        income: monthIncome[key] ?? 0,
      );
    }
    _sortedMonthKeys.sort((a, b) => b.compareTo(a));
    final dayKeys = {...dayExpense.keys, ...dayIncome.keys};
    for (final key in dayKeys) {
      _daySummaries[key] = LedgerSummary.totals(
        expense: dayExpense[key] ?? 0,
        income: dayIncome[key] ?? 0,
      );
    }
  }

  DateTime get now => _clock();
  List<LedgerCategory> get categories => repository.categories;
  List<LedgerCategory> pickerCategories(EntryType type) {
    final sourceCategories = categories;
    final savedOrder = repository.categoryOrder;
    if (identical(_cachedCategoriesSource, sourceCategories) &&
        identical(_cachedOrderSource, savedOrder)) {
      final cached = _pickerCache[type];
      if (cached != null) return cached;
    } else {
      _cachedCategoriesSource = sourceCategories;
      _cachedOrderSource = savedOrder;
      _pickerCache.clear();
    }
    final defaults = LedgerCategory.pickerCategories(type);
    final defaultSet = defaults.toSet();
    final byName = {
      for (final item in sourceCategories)
        if (item.type == type && item.visible) item.name: item,
    };
    final result = [
      for (final original in defaults)
        if (byName[original.name] case final item?) item,
      for (final item in sourceCategories)
        if (item.type == type && item.visible && !defaultSet.contains(item))
          item,
    ];
    if (type == EntryType.income) {
      return _pickerCache[type] = List.unmodifiable(result);
    }
    final defaultOrder = {
      for (var i = 0; i < result.length; i++) result[i].name: i,
    };
    result.sort((a, b) {
      final purposeOrder = a.purpose.index.compareTo(b.purpose.index);
      if (purposeOrder != 0) return purposeOrder;
      final order = (savedOrder[a.name] ?? defaultOrder[a.name]!).compareTo(
        savedOrder[b.name] ?? defaultOrder[b.name]!,
      );
      return order == 0
          ? defaultOrder[a.name]!.compareTo(defaultOrder[b.name]!)
          : order;
    });
    return _pickerCache[type] = List.unmodifiable(result);
  }

  Future<void> reorderExpenseCategory(
    LedgerCategory source,
    LedgerCategory target,
  ) async {
    if (source.type != EntryType.expense ||
        target.type != EntryType.expense ||
        source.purpose != target.purpose) {
      throw ArgumentError(
        'Expense categories can only move within the same purpose',
      );
    }
    if (source == target) return;
    final categories =
        pickerCategories(
          EntryType.expense,
        ).where((category) => category.purpose == source.purpose).toList();
    final from = categories.indexOf(source);
    final to = categories.indexOf(target);
    if (from < 0 || to < 0) return;
    categories.insert(to, categories.removeAt(from));
    await repository.saveCategoryOrder([
      for (final category in categories) category.name,
    ]);
    notifyListeners();
  }

  bool categoryNameExists(String label, EntryType type, {String? except}) =>
      categories.any(
        (category) =>
            category.name != except &&
            category.type == type &&
          categoryLabelKey(category.label) == categoryLabelKey(label),
    );

  bool categoryInUse(LedgerCategory category) =>
      (_categoryUseCounts[category.name] ?? 0) > 0;

  Future<LedgerCategory> saveCategory({
    LedgerCategory? original,
    required String label,
    required String icon,
    required int colorValue,
    required ExpensePurpose purpose,
    required EntryType type,
    required bool visible,
  }) async {
    final name = label.trim();
    if (name.isEmpty ||
        categoryNameExists(name, type, except: original?.name)) {
      throw const FormatException('種類名稱不能留空或重複。');
    }
    if (original != null && original.type != type && categoryInUse(original)) {
      throw const FormatException('已有帳目使用這個種類，不能更改收支類型。');
    }
    final category =
        original == null
            ? await repository.createCategory(
              label: name,
              icon: icon,
              colorValue: colorValue,
              purpose: purpose,
              type: type,
              visible: visible,
            )
            : original.copyWith(
              label: name,
              icon: icon,
              colorValue: colorValue,
              purpose: purpose,
              type: type,
              visible: visible,
            );
    if (original != null) await repository.updateCategory(category);
    final saved = category;
    if (categoryInUse(saved)) {
      for (final monthEntry in _entriesByMonth.entries) {
        final bucket = monthEntry.value;
        var touched = false;
        for (var i = 0; i < bucket.length; i++) {
          final entry = bucket[i];
          if (entry.category == saved) {
            final updated = LedgerEntry(
              id: entry.id,
              type: entry.type,
              amountMinor: entry.amountMinor,
              category: saved,
              occurredAt: entry.occurredAt,
              title: entry.title,
              note: entry.note,
              accountId: entry.accountId,
            );
            bucket[i] = updated;
            if (updated.id != null) _entryById[updated.id!] = updated;
            touched = true;
          }
        }
        if (touched) {
          _unmodifiableByMonth.remove(monthEntry.key);
          _categoryAmountsCache.remove(monthEntry.key);
          if (monthEntry.key == _selectedMonthKey) _visibleRecordsCache = null;
        }
      }
    }
    _pickerCache.clear();
    notifyListeners();
    return saved;
  }

  Iterable<LedgerEntry> forMonth(DateTime month) {
    final key = _monthKey(month);
    final cached = _unmodifiableByMonth[key];
    if (cached != null) return cached;
    final bucket = _entriesByMonth[key];
    if (bucket == null || bucket.isEmpty) return const <LedgerEntry>[];
    return _unmodifiableByMonth[key] = List.unmodifiable(bucket);
  }

  Map<LedgerCategory, int> categoryAmountsForMonth(
    DateTime month,
    EntryType type,
  ) {
    final key = _monthKey(month);
    final byType = _categoryAmountsCache[key];
    final cached = byType?[type];
    if (cached != null) return cached;
    final bucket = _entriesByMonth[key];
    if (bucket == null || bucket.isEmpty) {
      final empty = const <LedgerCategory, int>{};
      (_categoryAmountsCache[key] ??= {})[type] = empty;
      return empty;
    }
    final amounts = <LedgerCategory, int>{};
    for (final entry in bucket) {
      if (entry.type == type) {
        amounts.update(
          entry.category,
          (amount) => amount + entry.amountMinor,
          ifAbsent: () => entry.amountMinor,
        );
      }
    }
    final frozen = Map<LedgerCategory, int>.unmodifiable(amounts);
    (_categoryAmountsCache[key] ??= {})[type] = frozen;
    return frozen;
  }

  LedgerSummary get currentMonthSummary =>
      _monthSummaries[_monthKey(now)] ?? _emptySummary;
  LedgerSummary get allTimeSummary => _allTimeSummary;
  LedgerSummary get selectedSummary =>
      _monthSummaries[_selectedMonthKey] ?? _emptySummary;
  LedgerSummary get todaySummary =>
      _daySummaries[_dayKey(now)] ?? _emptySummary;
  List<LedgerEntry> get visibleRecords {
    final cached = _visibleRecordsCache;
    if (cached != null) return cached;
    final monthEntries = forMonth(selectedMonth) as List<LedgerEntry>;
    if (recordFilter == null) {
      return _visibleRecordsCache = monthEntries;
    }
    return _visibleRecordsCache = List.unmodifiable(
      monthEntries.where((entry) => entry.type == recordFilter),
    );
  }

  LedgerCategory? lastCategory(EntryType type) {
    final remembered = repository.lastCategory(type);
    if (remembered != null) return remembered;
    for (final monthKey in _sortedMonthKeys) {
      final bucket = _entriesByMonth[monthKey];
      if (bucket == null) continue;
      for (final entry in bucket) {
        if (entry.type == type && entry.category.visible) return entry.category;
      }
    }
    return null;
  }

  Future<void> rememberCategory(LedgerCategory category) =>
      repository.rememberCategory(category);

  Future<void> initialize() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      await repository.open();
      _rebuildIndexes(await repository.readAll());
      _pickerCache.clear();
    } catch (_) {
      error = '暫時無法開啟帳本，請再試一次。';
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  void selectMonth(DateTime month) {
    selectedMonth = DateTime(month.year, month.month);
    _selectedMonthKey = _monthKey(selectedMonth);
    _visibleRecordsCache = null;
    notifyListeners();
  }

  void shiftMonth(int offset) =>
      selectMonth(DateTime(selectedMonth.year, selectedMonth.month + offset));

  void setFilter(EntryType? type) {
    recordFilter = type;
    _visibleRecordsCache = null;
    notifyListeners();
  }

  Future<LedgerEntry> addEntry(
    LedgerEntry draft, {
    bool restored = false,
  }) async {
    _validate(draft);
    final saved = await repository.insert(
      draft.withId(null),
      restored: restored,
    );
    _indexEntry(saved);
    notifyListeners();
    return saved;
  }

  Future<void> updateEntry(LedgerEntry entry) async {
    _validate(entry);
    await repository.update(entry);
    final previous = entry.id == null ? null : _entryById[entry.id!];
    if (previous != null) {
      _unindexEntry(previous);
      _indexEntry(entry);
    }
    notifyListeners();
  }

  Future<void> deleteEntry(LedgerEntry entry, {bool undoAdded = false}) async {
    await repository.delete(entry.id!, undoAdded: undoAdded);
    final previous = entry.id == null ? null : _entryById[entry.id!];
    if (previous != null) _unindexEntry(previous);
    notifyListeners();
  }

  void _validate(LedgerEntry entry) {
    final error = ledgerEntryValidationError(entry);
    if (error != null) throw FormatException(error);
  }
}
