import 'dart:convert';
import 'dart:typed_data';
import '../ledger/category_icons.dart';
import '../ledger/models.dart';
import '../ledger/ledger_validation.dart';
import '../travel/travel_models.dart';
import '../travel/travel_validation.dart';

class CsvBackup {
  const CsvBackup({
    required this.categories,
    required this.entries,
    required this.trips,
    required this.tripEntries,
  });
  final List<LedgerCategory> categories;
  final List<LedgerEntry> entries;
  final List<Trip> trips;
  final List<TripEntry> tripEntries;
}

const csvBackupColumns = [
  '資料類型',
  '識別碼',
  '旅程識別碼',
  '記錄識別碼',
  '日期',
  '收支類型',
  '名稱',
  '金額',
  '種類識別碼',
  '種類',
  '用途',
  '圖示',
  '顏色',
  '帳戶',
  '備註',
  '主貨幣',
  '貨幣識別碼',
  '貨幣',
  '匯率',
  '成員識別碼',
  '成員姓名',
  '動物圖示',
  '付款人識別碼',
  '已結清',
  '顯示',
  '貨幣符號',
];

// CSV quoting does not prevent spreadsheet formulas; escape text reversibly.
final _customCategoryIdPattern = RegExp(r'^custom_([1-9][0-9]*)$');
final _threeDecimalsPattern = RegExp(r'^\d+\.\d{3,}$');

bool _needsFormulaEscape(String value) {
  final len = value.length;
  if (len == 0) return false;
  final first = value.codeUnitAt(0);
  if (first == 0x27) return true; // '
  var i = 0;
  while (i < len) {
    final c = value.codeUnitAt(i);
    if (c == 0x20 || c == 0x09 || c == 0x0D || c == 0x0A) {
      i++;
    } else {
      return c == 0x3D || c == 0x2B || c == 0x2D || c == 0x40; // = + - @
    }
  }
  return false;
}

void _writeCsvCell(StringBuffer output, String value) {
  if (value.isEmpty) {
    output.write('""');
    return;
  }
  output.write('"');
  if (_needsFormulaEscape(value)) output.write("'");
  if (value.contains('"')) {
    output.write(value.replaceAll('"', '""'));
  } else {
    output.write(value);
  }
  output.write('"');
}

String _csvText(String value) {
  if (value.isNotEmpty && value.codeUnitAt(0) == 0x27) {
    final rest = value.substring(1);
    if (_needsFormulaEscape(rest)) return rest;
  }
  return value;
}

String _decimal(int minor) {
  final cents = minor % 100;
  return cents < 10 ? '${minor ~/ 100}.0$cents' : '${minor ~/ 100}.$cents';
}

Uint8List encodeCsvBackup(CsvBackup backup) {
  final output = StringBuffer('\uFEFF');
  for (var i = 0; i < csvBackupColumns.length; i++) {
    if (i > 0) output.write(',');
    _writeCsvCell(output, csvBackupColumns[i]);
  }
  output.write('\r\n');

  void writeRow({
    String dataType = '',
    String id = '',
    String tripId = '',
    String recordId = '',
    String date = '',
    String entryType = '',
    String name = '',
    String amount = '',
    String categoryId = '',
    String category = '',
    String purpose = '',
    String icon = '',
    String color = '',
    String account = '',
    String note = '',
    String baseCurrency = '',
    String currencyId = '',
    String currency = '',
    String rate = '',
    String memberId = '',
    String memberName = '',
    String animalIcon = '',
    String payerId = '',
    String settled = '',
    String visible = '',
    String currencySymbol = '',
  }) {
    _writeCsvCell(output, dataType);
    output.write(',');
    _writeCsvCell(output, id);
    output.write(',');
    _writeCsvCell(output, tripId);
    output.write(',');
    _writeCsvCell(output, recordId);
    output.write(',');
    _writeCsvCell(output, date);
    output.write(',');
    _writeCsvCell(output, entryType);
    output.write(',');
    _writeCsvCell(output, name);
    output.write(',');
    _writeCsvCell(output, amount);
    output.write(',');
    _writeCsvCell(output, categoryId);
    output.write(',');
    _writeCsvCell(output, category);
    output.write(',');
    _writeCsvCell(output, purpose);
    output.write(',');
    _writeCsvCell(output, icon);
    output.write(',');
    _writeCsvCell(output, color);
    output.write(',');
    _writeCsvCell(output, account);
    output.write(',');
    _writeCsvCell(output, note);
    output.write(',');
    _writeCsvCell(output, baseCurrency);
    output.write(',');
    _writeCsvCell(output, currencyId);
    output.write(',');
    _writeCsvCell(output, currency);
    output.write(',');
    _writeCsvCell(output, rate);
    output.write(',');
    _writeCsvCell(output, memberId);
    output.write(',');
    _writeCsvCell(output, memberName);
    output.write(',');
    _writeCsvCell(output, animalIcon);
    output.write(',');
    _writeCsvCell(output, payerId);
    output.write(',');
    _writeCsvCell(output, settled);
    output.write(',');
    _writeCsvCell(output, visible);
    output.write(',');
    _writeCsvCell(output, currencySymbol);
    output.write('\r\n');
  }

  for (final category in backup.categories) {
    writeRow(
      dataType: '種類',
      id: category.name,
      name: category.label,
      entryType: category.type == EntryType.expense ? '支出' : '收入',
      purpose: category.type == EntryType.expense ? category.purpose.label : '',
      icon: category.icon,
      color:
          category.colorValue.toRadixString(16).padLeft(8, '0').toUpperCase(),
      visible: category.visible ? '是' : '否',
    );
  }
  for (final entry in backup.entries) {
    writeRow(
      dataType: '個人帳目',
      id: entry.id == null ? '' : '${entry.id}',
      date: entry.occurredAt.toIso8601String(),
      entryType: entry.type == EntryType.expense ? '支出' : '收入',
      name: entry.title,
      amount: _decimal(entry.amountMinor),
      categoryId: entry.category.name,
      category: entry.category.label,
      purpose:
          entry.type == EntryType.expense ? entry.category.purpose.label : '',
      account: entry.accountId,
      note: entry.note,
    );
  }
  for (final trip in backup.trips) {
    final tripId = '${trip.id}';
    writeRow(
      dataType: '旅程',
      id: tripId,
      name: trip.name,
      date: trip.createdAt.toIso8601String(),
      baseCurrency: trip.baseCurrency,
      currencySymbol: trip.baseSymbol ?? '',
    );
    for (final member in trip.members) {
      writeRow(
        dataType: '同行成員',
        tripId: tripId,
        memberId: '${member.id}',
        memberName: member.name,
        animalIcon: member.animalIcon ?? '',
      );
    }
    for (final currency in trip.allCurrencies) {
      writeRow(
        dataType: '旅程貨幣',
        tripId: tripId,
        currencyId: '${currency.id}',
        currency: currency.label,
        rate: currency.rate?.toString() ?? '',
        currencySymbol: currency.isCustom ? currency.symbol : '',
      );
    }
  }
  for (final entry in backup.tripEntries) {
    final tripId = '${entry.tripId}';
    final entryId = '${entry.id}';
    writeRow(
      dataType: '旅程帳目',
      id: entryId,
      tripId: tripId,
      date: dateKey(entry.date),
      name: entry.title,
      entryType: entry.isRepayment ? '還款' : '支出',
      amount: _decimal(entry.amountMinor),
      payerId: '${entry.payerId}',
      currencyId: '${entry.currencyId}',
      rate: entry.exchangeRate?.toString() ?? '',
      settled: entry.settled ? '是' : '否',
    );
    for (final share in entry.shares.entries) {
      writeRow(
        dataType: '分擔',
        tripId: tripId,
        recordId: entryId,
        memberId: '${share.key}',
        amount: share.value == null ? '' : _decimal(share.value!),
      );
    }
  }
  return Uint8List.fromList(utf8.encode(output.toString()));
}

List<List<String>> _csvRows(String input) {
  final len = input.length;
  var i = (len > 0 && input.codeUnitAt(0) == 0xFEFF) ? 1 : 0;
  final rows = <List<String>>[];
  var row = <String>[];
  var rowHasNonEmpty = false;
  StringBuffer? escapedBuf;
  var segStart = i;
  var hasCellText = false;
  var quoted = false;
  var closed = false;
  String? closedText;

  void addCell(String raw) {
    final value = raw.isEmpty ? '' : _csvText(raw);
    if (!rowHasNonEmpty && value.trim().isNotEmpty) rowHasNonEmpty = true;
    row.add(value);
  }

  void finishCell() {
    if (closed) {
      addCell(closedText!);
      closedText = null;
      closed = false;
    } else if (hasCellText) {
      addCell(input.substring(segStart, i));
      hasCellText = false;
    } else {
      row.add('');
    }
  }

  void finishRow() {
    finishCell();
    if (rowHasNonEmpty) rows.add(row);
    row = <String>[];
    rowHasNonEmpty = false;
  }

  while (i < len) {
    final code = input.codeUnitAt(i);
    if (quoted) {
      if (code == 0x22) {
        if (i + 1 < len && input.codeUnitAt(i + 1) == 0x22) {
          escapedBuf ??= StringBuffer();
          if (i > segStart) escapedBuf.write(input.substring(segStart, i));
          escapedBuf.write('"');
          i += 2;
          segStart = i;
          continue;
        }
        if (escapedBuf != null) {
          if (i > segStart) escapedBuf.write(input.substring(segStart, i));
          closedText = escapedBuf.toString();
          escapedBuf = null;
        } else {
          closedText = i > segStart ? input.substring(segStart, i) : '';
        }
        quoted = false;
        closed = true;
      }
      i++;
    } else if (code == 0x2C) {
      finishCell();
      i++;
      segStart = i;
    } else if (code == 0x0D || code == 0x0A) {
      finishRow();
      if (code == 0x0D && i + 1 < len && input.codeUnitAt(i + 1) == 0x0A) {
        i += 2;
      } else {
        i++;
      }
      segStart = i;
    } else if (code == 0x22 && !hasCellText && !closed) {
      quoted = true;
      i++;
      segStart = i;
    } else {
      if (closed || code == 0x22) {
        throw const FormatException('CSV 引號格式不正確。');
      }
      if (!hasCellText) {
        hasCellText = true;
        segStart = i;
      }
      i++;
    }
  }
  if (quoted) throw const FormatException('CSV 有未結束的引號。');
  if (hasCellText || row.isNotEmpty || closed) finishRow();
  return rows;
}

class _CsvRow {
  const _CsvRow(this.number, this.cells, this.columns);
  final int number;
  final List<String> cells;
  final Map<String, int> columns;
  String operator [](String column) => cells[columns[column]!];
  String? optional(String column) {
    final index = columns[column];
    return index == null ? null : cells[index];
  }

  Never fail(String message) => throw FormatException('第 $number 筆資料：$message');

  String requiredText(String column) {
    final value = this[column];
    if (value.trim().isEmpty) fail('「$column」不能留空。');
    return value;
  }

  int id(String column, {bool allowZero = false}) {
    final value = int.tryParse(this[column].trim());
    if (value == null || value < (allowZero ? 0 : 1)) {
      fail('「$column」必須是有效的識別碼。');
    }
    return value;
  }

  int amount({bool allowZero = false}) {
    final text = this['金額'].trim();
    final value = parseAmountMinor(text);
    if (value == null) {
      if (_threeDecimalsPattern.hasMatch(text)) fail('最多兩位小數');
      final numeric = num.tryParse(text);
      if (numeric != null && numeric > maxAmountMinor / 100) fail('金額超出上限');
      if (!allowZero && numeric != null && numeric <= 0) fail('金額須大於 0');
      fail('金額須為正數，最多兩位小數。');
    }
    if (!isValidAmountMinor(value, allowZero: allowZero)) fail('金額須大於 0');
    return value;
  }

  double? rate() {
    final text = this['匯率'].trim();
    if (text.isEmpty) return null;
    final value = double.tryParse(text);
    if (value == null || !value.isFinite) fail('匯率格式不正確');
    if (value <= 0) fail('匯率須大於 0');
    return value;
  }

  DateTime date() {
    final text = this['日期'].trim();
    final fast = tryParseCanonicalLocalIsoDateTime(text);
    if (fast != null) return fast;
    final value = DateTime.tryParse(text);
    if (value == null ||
        (dateKey(value) != text && value.toIso8601String() != text)) {
      fail('日期須為 YYYY-MM-DD 或完整 ISO 日期時間。');
    }
    return value;
  }
}

CsvBackup decodeCsvBackup(Uint8List bytes) {
  String text;
  try {
    text = utf8.decode(bytes);
  } on FormatException {
    throw const FormatException('CSV 必須使用 UTF-8 編碼。');
  }
  final table = _csvRows(text);
  if (table.isEmpty) throw const FormatException('CSV 是空白檔案。');
  final header = table.first;
  final headerIndex = <String, int>{};
  for (var c = 0; c < header.length; c++) {
    if (headerIndex.containsKey(header[c])) {
      throw const FormatException('CSV 欄位不符，請選擇由像素記帳匯出的 CSV。');
    }
    headerIndex[header[c]] = c;
  }
  if (csvBackupColumns.any(
    (column) =>
        column != '動物圖示' &&
        column != '顯示' &&
        column != '貨幣符號' &&
        !headerIndex.containsKey(column),
  )) {
    throw const FormatException('CSV 欄位不符，請選擇由像素記帳匯出的 CSV。');
  }
  final groups = <String, List<_CsvRow>>{
    for (final type in ['種類', '個人帳目', '旅程', '同行成員', '旅程貨幣', '旅程帳目', '分擔'])
      type: [],
  };
  final dataTypeCol = headerIndex['資料類型']!;
  for (var i = 1; i < table.length; i++) {
    final cells = table[i];
    if (cells.length != header.length) {
      throw FormatException('第 ${i + 1} 筆資料的欄位數目不符。');
    }
    final row = _CsvRow(i + 1, cells, headerIndex);
    final group = groups[cells[dataTypeCol]];
    if (group == null) row.fail('未知資料類型「${cells[dataTypeCol]}」。');
    group.add(row);
  }
  final categories = {
    for (final category in LedgerCategory.values) category.name: category,
  };
  final seenCategories = <String>{};
  final validIcons = {
    for (final group in categoryIconGroups)
      for (final icon in group.icons) icon.name,
    for (final category in LedgerCategory.values) category.icon,
  };
  for (final row in groups['種類']!) {
    final id = row.requiredText('識別碼');
    if (!seenCategories.add(id)) row.fail('種類識別碼重複。');
    final builtin = categories[id];
    final match = _customCategoryIdPattern.firstMatch(id);
    final type = switch (row['收支類型']) {
      '支出' => EntryType.expense,
      '收入' => EntryType.income,
      _ => null,
    };
    if ((builtin == null && match == null) || type == null) {
      row.fail('未知的種類識別碼或收支類型。');
    }
    final purpose =
        type == EntryType.income
            ? ExpensePurpose.self
            : ExpensePurpose.values
                .where((purpose) => purpose.label == row['用途'])
                .firstOrNull;
    if (purpose == null) row.fail('用途須為「自用」或「為他人」。');
    final color = int.tryParse(row['顏色'], radix: 16);
    if (color == null || color < 0 || color > 0xFFFFFFFF) {
      row.fail('種類顏色格式不正確。');
    }
    if (!validIcons.contains(row['圖示'])) row.fail('找不到種類圖示「${row['圖示']}」。');
    final visible = switch (row.optional('顯示')) {
      '是' => true,
      '否' => false,
      null => builtin?.visible ?? true,
      _ => null,
    };
    if (visible == null) row.fail('顯示欄位須為「是」或「否」。');
    if (builtin != null) {
      categories[id] = builtin.copyWith(
        label: row.requiredText('名稱').trim(),
        icon: row['圖示'],
        colorValue: color,
        purpose: purpose,
        type: type,
        visible: visible,
      );
      continue;
    }
    final customId = int.tryParse(match!.group(1)!);
    if (customId == null) row.fail('自訂種類識別碼不正確。');
    categories[id] = LedgerCategory.custom(
      id: customId,
      label: row.requiredText('名稱').trim(),
      icon: row['圖示'],
      colorValue: color,
      purpose: purpose,
      type: type,
      visible: visible,
    );
  }
  final names = <String>{};
  for (final category in categories.values) {
    if (!names.add(
      '${category.type.name}:${categoryLabelKey(category.label)}',
    )) {
      throw const FormatException('CSV 有同名的種類。');
    }
  }
  final entries = <LedgerEntry>[];
  for (final row in groups['個人帳目']!) {
    final category = categories[row['種類識別碼']];
    if (category == null) row.fail('找不到對應種類。');
    final type = switch (row['收支類型']) {
      '支出' => EntryType.expense,
      '收入' => EntryType.income,
      _ => null,
    };
    if (type == null) row.fail('收支類型須為「支出」或「收入」。');
    if (row['種類'] != category.label ||
        (type == EntryType.expense && row['用途'] != category.purpose.label)) {
      row.fail('種類名稱或用途與種類定義不符。');
    }
    final entry = LedgerEntry(
      type: type,
      amountMinor: row.amount(),
      category: category,
      occurredAt: row.date(),
      title: row['名稱'],
      note: row['備註'],
      accountId: row.requiredText('帳戶'),
    );
    final error = ledgerEntryValidationError(entry);
    if (error != null) row.fail(error);
    entries.add(entry);
  }
  final tripRows = <int, _CsvRow>{};
  for (final row in groups['旅程']!) {
    final id = row.id('識別碼');
    if (tripRows.containsKey(id)) row.fail('旅程識別碼重複。');
    tripRows[id] = row;
  }
  final members = <int, Map<int, TripMember>>{};
  final currencies = <int, Map<int, TripCurrency>>{};
  for (final row in groups['同行成員']!) {
    final tripId = row.id('旅程識別碼');
    if (!tripRows.containsKey(tripId)) row.fail('找不到成員所屬旅程。');
    final id = row.id('成員識別碼');
    final map = members.putIfAbsent(tripId, () => {});
    if (map.containsKey(id)) row.fail('同行成員識別碼重複。');
    final icon = row.optional('動物圖示');
    map[id] = TripMember(
      id: id,
      name: row.requiredText('成員姓名'),
      animalIcon: TripMember.animalIcons.containsKey(icon) ? icon : null,
    );
  }
  for (final row in groups['旅程貨幣']!) {
    final tripId = row.id('旅程識別碼');
    if (!tripRows.containsKey(tripId)) row.fail('找不到貨幣所屬旅程。');
    final id = row.id('貨幣識別碼', allowZero: true);
    final map = currencies.putIfAbsent(tripId, () => {});
    if (map.containsKey(id)) row.fail('旅程貨幣識別碼重複。');
    final symbol = (row.optional('貨幣符號') ?? '').trim();
    final currency = TripCurrency.fromJson({
      'id': id,
      'label': row.requiredText('貨幣'),
      'rate': row.rate(),
      if (row['備註'].trim().isNotEmpty) 'remark': row['備註'].trim(),
      if (symbol.isNotEmpty) 'symbol': symbol,
    });
    if (id == baseCurrencyId &&
        (currency.label != tripRows[tripId]!['主貨幣'] || currency.rate != 1)) {
      row.fail('主貨幣定義不符。');
    }
    map[id] = currency;
  }
  final trips = <int, Trip>{};
  for (final item in tripRows.entries) {
    final row = item.value;
    final tripMembers = members[item.key]?.values.toList() ?? [];
    final extras =
        currencies[item.key]?.values
            .where((currency) => currency.id != baseCurrencyId)
            .toList() ??
        [];
    final base = row.requiredText('主貨幣');
    final baseSymbol = (row.optional('貨幣符號') ?? '').trim();
    final trip = Trip(
      id: item.key,
      name: row.requiredText('名稱'),
      baseCurrency: base,
      baseSymbol: baseSymbol.isEmpty ? null : baseSymbol,
      members: tripMembers,
      currencies: extras,
      createdAt: row.date(),
    );
    final error = tripValidationError(trip);
    if (error != null) row.fail(error);
    trips[item.key] = trip;
  }
  final entryRows = <int, _CsvRow>{};
  for (final row in groups['旅程帳目']!) {
    final id = row.id('識別碼');
    if (entryRows.containsKey(id)) row.fail('旅程帳目識別碼重複。');
    entryRows[id] = row;
  }
  final shares = <int, Map<int, int?>>{};
  for (final row in groups['分擔']!) {
    final entryId = row.id('記錄識別碼');
    final entry = entryRows[entryId];
    if (entry == null || row.id('旅程識別碼') != entry.id('旅程識別碼')) {
      row.fail('找不到分擔明細所屬帳目。');
    }
    final id = row.id('成員識別碼');
    final map = shares.putIfAbsent(entryId, () => {});
    if (map.containsKey(id)) row.fail('同一筆帳目有重複的分擔成員。');
    map[id] = row['金額'].trim().isEmpty ? null : row.amount(allowZero: true);
  }
  final tripEntries = <TripEntry>[];
  for (final item in entryRows.entries) {
    final row = item.value;
    final trip = trips[row.id('旅程識別碼')];
    if (trip == null) row.fail('找不到帳目所屬旅程。');
    final payer = row.id('付款人識別碼');
    final currencyId = row.id('貨幣識別碼', allowZero: true);
    final kind = switch (row['收支類型']) {
      '支出' => TripEntryKind.expense,
      '還款' => TripEntryKind.repayment,
      _ => null,
    };
    if (kind == null) row.fail('旅程帳目類型須為「支出」或「還款」。');
    final settled = switch (row['已結清']) {
      '是' => true,
      '否' => false,
      _ => null,
    };
    if (settled == null) row.fail('已結清欄位須為「是」或「否」。');
    final split = shares[item.key] ?? <int, int?>{};
    final amount = row.amount();
    final rate = row.rate();
    final entry = TripEntry(
      id: item.key,
      tripId: trip.id!,
      kind: kind,
      title: row.requiredText('名稱'),
      payerId: payer,
      currencyId: currencyId,
      exchangeRate: rate,
      amountMinor: amount,
      date: row.date(),
      shares: split,
      settled: settled,
    );
    final error = tripEntryValidationError(trip, entry);
    if (error != null) row.fail(error);
    tripEntries.add(entry);
  }
  return CsvBackup(
    categories: categories.values.toList(),
    entries: entries,
    trips: trips.values.toList(),
    tripEntries: tripEntries,
  );
}
