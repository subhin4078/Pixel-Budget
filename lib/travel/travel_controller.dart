import 'package:flutter/foundation.dart';
import 'travel_models.dart';
import 'travel_repository.dart';
import 'travel_split.dart';
import 'travel_validation.dart';

class TravelController extends ChangeNotifier {
  TravelController(this.repository, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;
  final TravelRepository repository;
  final DateTime Function() _clock;
  List<Trip> _trips = [];
  List<Trip> _unmodifiableTrips = const [];
  final Map<int, Trip> _tripsById = {};
  final Map<int, List<TripEntry>> _entriesByTrip = {};
  final Map<int, List<TripEntry>> _unmodifiableByTrip = {};
  final Map<int, TripEntry> _entryById = {};
  final Map<int, Map<int, int>> _memberUseCounts = {};
  final Map<int, Map<int, int>> _currencyUseCounts = {};
  final Map<int, TripSummary> _summaries = {};
  bool loading = true;
  String? error;

  static int _compareEntries(TripEntry a, TripEntry b) {
    final order = b.date.compareTo(a.date);
    if (order != 0) return order;
    return (b.id ?? 0).compareTo(a.id ?? 0);
  }

  static int _insertionIndex(List<TripEntry> list, TripEntry entry) {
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

  static int _findIndex(List<TripEntry> list, TripEntry target) {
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

  void _adjustUsage(TripEntry entry, int delta) {
    final members = _memberUseCounts[entry.tripId] ??= {};
    void touch(Map<int, int> map, int id) {
      final next = (map[id] ?? 0) + delta;
      if (next <= 0) {
        map.remove(id);
      } else {
        map[id] = next;
      }
    }

    touch(members, entry.payerId);
    for (final memberId in entry.shares.keys) {
      touch(members, memberId);
    }
    final currencies = _currencyUseCounts[entry.tripId] ??= {};
    touch(currencies, entry.currencyId);
  }

  void _indexEntry(TripEntry entry) {
    if (entry.id != null) _entryById[entry.id!] = entry;
    final bucket = _entriesByTrip[entry.tripId];
    if (bucket == null) {
      _entriesByTrip[entry.tripId] = [entry];
    } else {
      bucket.insert(_insertionIndex(bucket, entry), entry);
    }
    _adjustUsage(entry, 1);
    _unmodifiableByTrip.remove(entry.tripId);
    final cached = _summaries[entry.tripId];
    final parent = _tripsById[entry.tripId];
    if (cached != null && parent != null) {
      _summaries[entry.tripId] = cached.withEntryDelta(parent, entry, 1);
    } else {
      _summaries.remove(entry.tripId);
    }
  }

  void _unindexEntry(TripEntry entry) {
    if (entry.id != null) _entryById.remove(entry.id!);
    final bucket = _entriesByTrip[entry.tripId];
    if (bucket != null) {
      final idx = _findIndex(bucket, entry);
      if (idx >= 0) bucket.removeAt(idx);
      if (bucket.isEmpty) _entriesByTrip.remove(entry.tripId);
    }
    _adjustUsage(entry, -1);
    _unmodifiableByTrip.remove(entry.tripId);
    final cached = _summaries[entry.tripId];
    final parent = _tripsById[entry.tripId];
    if (cached != null &&
        parent != null &&
        cached.balances.length == parent.members.length) {
      _summaries[entry.tripId] = cached.withEntryDelta(parent, entry, -1);
    } else {
      _summaries.remove(entry.tripId);
    }
  }

  void _rebuildIndexes(List<Trip> trips, List<TripEntry> entries) {
    _trips = List.of(trips);
    _unmodifiableTrips = List.unmodifiable(_trips);
    _tripsById
      ..clear()
      ..addEntries(
        trips.where((t) => t.id != null).map((t) => MapEntry(t.id!, t)),
      );
    _entriesByTrip.clear();
    _unmodifiableByTrip.clear();
    _entryById.clear();
    _memberUseCounts.clear();
    _currencyUseCounts.clear();
    _summaries.clear();
    for (final entry in entries) {
      if (entry.id != null) _entryById[entry.id!] = entry;
      (_entriesByTrip[entry.tripId] ??= []).add(entry);
      _adjustUsage(entry, 1);
    }
    for (final bucket in _entriesByTrip.values) {
      var sorted = true;
      for (var i = 1; i < bucket.length; i++) {
        if (_compareEntries(bucket[i - 1], bucket[i]) > 0) {
          sorted = false;
          break;
        }
      }
      if (!sorted) bucket.sort(_compareEntries);
    }
  }

  DateTime get now => _clock();
  List<Trip> get trips => _unmodifiableTrips;

  Trip? trip(int id) => _tripsById[id];

  List<TripEntry> entriesFor(int tripId) {
    final cached = _unmodifiableByTrip[tripId];
    if (cached != null) return cached;
    final bucket = _entriesByTrip[tripId];
    if (bucket == null || bucket.isEmpty) return const <TripEntry>[];
    return _unmodifiableByTrip[tripId] = List.unmodifiable(bucket);
  }

  TripSummary summary(Trip trip) =>
      _summaries[trip.id!] ??= TripSummary(trip, entriesFor(trip.id!));

  bool memberInUse(int tripId, int memberId) =>
      (_memberUseCounts[tripId]?[memberId] ?? 0) > 0;

  bool currencyInUse(int tripId, int currencyId) =>
      (_currencyUseCounts[tripId]?[currencyId] ?? 0) > 0;

  String? tripError(Trip draft) {
    final error = tripValidationError(draft);
    if (error != null || draft.id == null) return error;
    final original = trip(draft.id!);
    if (original == null) return '找不到這個旅程';
    final entries = entriesFor(draft.id!);
    if (entries.isNotEmpty &&
        (draft.baseCurrency != original.baseCurrency ||
            draft.base.symbol != original.base.symbol)) {
      return '已有帳目，主貨幣不能更改';
    }
    for (final entry in entries) {
      final frozen =
          entry.currencyId != baseCurrencyId && entry.exchangeRate == null
              ? entry.copyWith(exchangeRate: original.rateFor(entry))
              : entry;
      final error = tripEntryValidationError(draft, frozen);
      if (error != null) return error;
      if (draft.currency(entry.currencyId).label !=
              original.currency(entry.currencyId).label ||
          draft.currency(entry.currencyId).symbol !=
              original.currency(entry.currencyId).symbol) {
        return '已有帳目使用的貨幣不能更改';
      }
    }
    return null;
  }

  String? entryError(TripEntry draft) {
    final parent = trip(draft.tripId);
    return parent == null
        ? '找不到帳目所屬旅程'
        : tripEntryValidationError(parent, draft);
  }

  Future<void> initialize() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      await repository.open();
      final trips = await repository.readTrips();
      final entries = await repository.readEntries();
      _rebuildIndexes(trips, entries);
    } catch (_) {
      error = '暫時無法開啟旅程資料。';
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<Trip> createTrip(Trip draft) async {
    final error = tripError(draft);
    if (error != null) throw FormatException(error);
    final saved = await repository.insertTrip(draft);
    _trips = [saved, ..._trips];
    _unmodifiableTrips = List.unmodifiable(_trips);
    if (saved.id != null) _tripsById[saved.id!] = saved;
    notifyListeners();
    return saved;
  }

  Future<void> updateTrip(Trip trip) async {
    final error = tripError(trip);
    if (error != null) throw FormatException(error);
    final original = this.trip(trip.id!)!;
    await repository.updateTrip(trip);
    final bucket = _entriesByTrip[trip.id!];
    if (bucket != null) {
      for (var i = 0; i < bucket.length; i++) {
        final entry = bucket[i];
        if (entry.currencyId != baseCurrencyId && entry.exchangeRate == null) {
          final frozen = entry.copyWith(exchangeRate: original.rateFor(entry));
          bucket[i] = frozen;
          if (frozen.id != null) _entryById[frozen.id!] = frozen;
        }
      }
      _unmodifiableByTrip.remove(trip.id!);
    }
    _trips = [for (final item in _trips) item.id == trip.id ? trip : item];
    _unmodifiableTrips = List.unmodifiable(_trips);
    _tripsById[trip.id!] = trip;
    _summaries.remove(trip.id!);
    notifyListeners();
  }

  Future<void> deleteTrip(Trip trip) async {
    await repository.deleteTrip(trip.id!);
    _trips = _trips.where((item) => item.id != trip.id).toList();
    _unmodifiableTrips = List.unmodifiable(_trips);
    _tripsById.remove(trip.id);
    final removed = _entriesByTrip.remove(trip.id);
    if (removed != null) {
      for (final entry in removed) {
        if (entry.id != null) _entryById.remove(entry.id!);
      }
    }
    _unmodifiableByTrip.remove(trip.id);
    _memberUseCounts.remove(trip.id);
    _currencyUseCounts.remove(trip.id);
    _summaries.remove(trip.id);
    notifyListeners();
  }

  Future<TripEntry> addEntry(TripEntry draft, {bool restored = false}) async {
    final error = entryError(draft);
    if (error != null) throw FormatException(error);
    final saved = await repository.insertEntry(
      _withRate(draft),
      restored: restored,
    );
    _indexEntry(saved);
    notifyListeners();
    return saved;
  }

  Future<void> updateEntry(TripEntry entry) async {
    final error = entryError(entry);
    if (error != null) throw FormatException(error);
    final resolved = _withRate(entry);
    await repository.updateEntry(resolved);
    final previous = entry.id == null ? null : _entryById[entry.id!];
    if (previous != null) {
      _unindexEntry(previous);
      _indexEntry(resolved);
    }
    notifyListeners();
  }

  TripEntry _withRate(TripEntry entry) =>
      entry.currencyId == baseCurrencyId
          ? entry
          : entry.copyWith(exchangeRate: trip(entry.tripId)!.rateFor(entry));

  Future<void> deleteEntry(TripEntry entry, {bool undoAdded = false}) async {
    await repository.deleteEntry(entry.id!, undoAdded: undoAdded);
    final previous = entry.id == null ? null : _entryById[entry.id!];
    if (previous != null) _unindexEntry(previous);
    notifyListeners();
  }

  Future<TripEntry> recordRepayment(Trip trip, Transfer transfer) {
    final today = now;
    return addEntry(
      TripEntry(
        tripId: trip.id!,
        kind: TripEntryKind.repayment,
        title: '還款',
        payerId: transfer.fromId,
        currencyId: baseCurrencyId,
        amountMinor: transfer.amountMinor,
        date: DateTime(today.year, today.month, today.day),
        shares: {transfer.toId: transfer.amountMinor},
      ),
    );
  }
}
