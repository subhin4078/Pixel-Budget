enum EntryType { expense, income }

String categoryLabelKey(String label) => label.trim().toLowerCase();

enum ExpensePurpose {
  self('自用', 0xFFC6B5EE),
  others('為他人', 0xFF8ADBC8);

  const ExpensePurpose(this.label, this.colorValue);
  final String label;
  final int colorValue;
}

class LedgerCategory {
  const LedgerCategory._(
    this.name,
    this.label,
    this.icon,
    this.type,
    this.colorValue, {
    this.purpose = ExpensePurpose.self,
    this.customId,
    this.visible = true,
  });

  static const dining = LedgerCategory._(
    'dining',
    '食物',
    'dining',
    EntryType.expense,
    0xFFF28BB8,
  );
  static const transport = LedgerCategory._(
    'transport',
    '交通',
    'transport',
    EntryType.expense,
    0xFF84B9ED,
  );
  static const shopping = LedgerCategory._(
    'shopping',
    '網上購物',
    'shopping',
    EntryType.expense,
    0xFFB49AEE,
  );
  // Retained for existing records and CSV imports; omitted from the picker.
  static const entertainment = LedgerCategory._(
    'entertainment',
    '娛樂',
    'entertainment',
    EntryType.expense,
    0xFFF0C272,
    visible: false,
  );
  static const other = LedgerCategory._(
    'other',
    '其他',
    'other',
    EntryType.expense,
    0xFF83CFC3,
    visible: false,
  );
  static const salary = LedgerCategory._(
    'salary',
    '薪水',
    'income',
    EntryType.income,
    0xFF8ADBC8,
  );
  static const otherIncome = LedgerCategory._(
    'otherIncome',
    '其他',
    'salary',
    EntryType.income,
    0xFFD9CBFF,
  );
  static const fitness = LedgerCategory._(
    'fitness',
    '健身',
    'fitness',
    EntryType.expense,
    0xFFA2CF80,
  );
  static const bills = LedgerCategory._(
    'bills',
    '繳費',
    'bills',
    EntryType.expense,
    0xFFB5ACE8,
  );
  static const treat = LedgerCategory._(
    'treat',
    '請食飯',
    'treat',
    EntryType.expense,
    0xFFF0C272,
    purpose: ExpensePurpose.others,
  );
  static const medicine = LedgerCategory._(
    'medicine',
    '藥',
    'medicine',
    EntryType.expense,
    0xFFEF9EA8,
  );
  static const household = LedgerCategory._(
    'household',
    '家用',
    'household',
    EntryType.expense,
    0xFFF0BA8F,
    purpose: ExpensePurpose.others,
  );
  static const supplies = LedgerCategory._(
    'supplies',
    '家裡物資',
    'supplies',
    EntryType.expense,
    0xFF83CFC3,
    purpose: ExpensePurpose.others,
  );
  static const snacks = LedgerCategory._(
    'snacks',
    '零食',
    'snacks',
    EntryType.expense,
    0xFFF3B5CF,
  );
  static const clothes = LedgerCategory._(
    'clothes',
    '衣服',
    'clothes',
    EntryType.expense,
    0xFFB59CEA,
  );
  static const gameCredit = LedgerCategory._(
    'gameCredit',
    '課金',
    'game-credit',
    EntryType.expense,
    0xFF97B6EF,
  );
  static const travel = LedgerCategory._(
    'travel',
    '旅行',
    'travel',
    EntryType.expense,
    0xFFC4AAE5,
  );
  static const investment = LedgerCategory._(
    'investment',
    '理財',
    'investment',
    EntryType.income,
    0xFF8ECAC8,
  );
  static const partTime = LedgerCategory._(
    'partTime',
    '兼職',
    'gift',
    EntryType.income,
    0xFFF0BA8F,
  );
  static const gift = LedgerCategory._(
    'gift',
    '禮金',
    'part-time',
    EntryType.income,
    0xFFEDABC9,
  );

  static const values = [
    dining,
    transport,
    shopping,
    entertainment,
    other,
    salary,
    otherIncome,
    fitness,
    bills,
    treat,
    medicine,
    household,
    supplies,
    snacks,
    clothes,
    gameCredit,
    travel,
    investment,
    partTime,
    gift,
  ];

  factory LedgerCategory.custom({
    required int id,
    required String label,
    required String icon,
    required int colorValue,
    required ExpensePurpose purpose,
    EntryType type = EntryType.expense,
    bool visible = true,
  }) => LedgerCategory._(
    'custom_$id',
    label,
    icon,
    type,
    colorValue,
    purpose: type == EntryType.income ? ExpensePurpose.self : purpose,
    customId: id,
    visible: visible,
  );

  factory LedgerCategory.fromMap(Map<String, Object?> row) => LedgerCategory._(
    row['name'] as String,
    row['label'] as String,
    row['icon'] as String,
    EntryType.values.byName(row['type'] as String),
    row['color_value'] as int,
    purpose: ExpensePurpose.values.byName(row['purpose'] as String),
    customId: (row['id'] as int) > 0 ? row['id'] as int : null,
    visible: row['visible'] == 1,
  );

  Map<String, Object?> toMap() => {
    'name': name,
    'label': label,
    'icon': icon,
    'type': type.name,
    'color_value': colorValue,
    'purpose': purpose.name,
    'visible': visible ? 1 : 0,
  };

  LedgerCategory copyWith({
    String? label,
    String? icon,
    EntryType? type,
    int? colorValue,
    ExpensePurpose? purpose,
    bool? visible,
  }) => LedgerCategory._(
    name,
    label ?? this.label,
    icon ?? this.icon,
    type ?? this.type,
    colorValue ?? this.colorValue,
    purpose:
        (type ?? this.type) == EntryType.income
            ? ExpensePurpose.self
            : purpose ?? this.purpose,
    customId: customId,
    visible: visible ?? this.visible,
  );

  final String name;
  final String label;
  final String icon;
  final EntryType type;
  final int colorValue;
  final ExpensePurpose purpose;
  final int? customId;
  final bool visible;
  static final Map<String, int> _builtinIndices = {
    for (var i = 0; i < values.length; i++) values[i].name: i,
  };
  static final Map<String, LedgerCategory> _builtinByName = {
    for (final category in values) category.name: category,
  };

  int get index =>
      customId == null
          ? (_builtinIndices[name] ?? -1)
          : values.length + customId!;

  @override
  bool operator ==(Object other) =>
      other is LedgerCategory && name == other.name;

  @override
  int get hashCode => name.hashCode;

  static List<LedgerCategory> forType(EntryType type) =>
      values.where((category) => category.type == type).toList(growable: false);

  static List<LedgerCategory> pickerCategories(EntryType type) =>
      type == EntryType.expense
          ? [
            fitness,
            bills,
            treat,
            medicine,
            shopping,
            household,
            supplies,
            transport,
            dining,
            snacks,
            clothes,
            gameCredit,
            travel,
          ]
          : [salary, investment, partTime, gift, otherIncome];
}

class LedgerEntry {
  const LedgerEntry({
    this.id,
    required this.type,
    required this.amountMinor,
    required this.category,
    required this.occurredAt,
    required this.title,
    this.note = '',
    this.accountId = 'cash',
  });

  final int? id;
  final EntryType type;
  final int amountMinor;
  final LedgerCategory category;
  final DateTime occurredAt;
  final String title;
  final String note;
  final String accountId;

  LedgerEntry withId(int? value) => LedgerEntry(
    id: value,
    type: type,
    amountMinor: amountMinor,
    category: category,
    occurredAt: occurredAt,
    title: title,
    note: note,
    accountId: accountId,
  );

  Map<String, Object?> toMap() => {
    'type': type.name,
    'amount_minor': amountMinor,
    'category': category.name,
    'account_id': accountId,
    'occurred_at': occurredAt.toIso8601String(),
    'title': title,
    'note': note,
  };

  factory LedgerEntry.fromMap(
    Map<String, Object?> row, {
    Iterable<LedgerCategory> categories = LedgerCategory.values,
    Map<String, LedgerCategory>? categoryMap,
  }) {
    final rawType = row['type'] as String;
    final type =
        rawType == 'expense'
            ? EntryType.expense
            : rawType == 'income'
            ? EntryType.income
            : EntryType.values.byName(rawType);
    final categoryName = row['category'] as String;
    final fallback =
        type == EntryType.income
            ? LedgerCategory.otherIncome
            : LedgerCategory.other;
    final LedgerCategory category;
    if (categoryMap != null) {
      category =
          categoryMap[categoryName] ?? categoryMap[fallback.name] ?? fallback;
    } else if (identical(categories, LedgerCategory.values)) {
      category = LedgerCategory._builtinByName[categoryName] ?? fallback;
    } else {
      category = categories.firstWhere(
        (category) => category.name == categoryName,
        orElse:
            () => categories.firstWhere(
              (category) => category.name == fallback.name,
              orElse: () => fallback,
            ),
      );
    }
    return LedgerEntry(
      id: row['id'] as int,
      type: type,
      amountMinor: row['amount_minor'] as int,
      category: category,
      accountId: row['account_id'] as String,
      occurredAt: parseIsoDateTime(row['occurred_at'] as String),
      title: row['title'] as String,
      note: row['note'] as String,
    );
  }
}

int? _parseDigits(String text, int start, int count) {
  var value = 0;
  final end = start + count;
  for (var i = start; i < end; i++) {
    final d = text.codeUnitAt(i) - 0x30;
    if (d < 0 || d > 9) return null;
    value = value * 10 + d;
  }
  return value;
}

/// Fast zero-RegExp parser for canonical local ISO-8601 date/time strings
/// (`YYYY-MM-DD`, `YYYY-MM-DDTHH:MM:SS.mmm`, `YYYY-MM-DDTHH:MM:SS.mmmmmm`).
/// Returns null when the input requires full `DateTime.tryParse` handling.
DateTime? tryParseCanonicalLocalIsoDateTime(String text) {
  final len = text.length;
  if (len != 10 && len != 23 && len != 26) return null;
  if (text.codeUnitAt(4) != 0x2D || text.codeUnitAt(7) != 0x2D) return null;
  final year = _parseDigits(text, 0, 4);
  final month = _parseDigits(text, 5, 2);
  final day = _parseDigits(text, 8, 2);
  if (year == null || month == null || day == null) return null;
  if (month < 1 || month > 12 || day < 1 || day > 31) return null;
  if (len == 10) {
    final dt = DateTime(year, month, day);
    return dt.year == year && dt.month == month && dt.day == day ? dt : null;
  }
  if (text.codeUnitAt(10) != 0x54 ||
      text.codeUnitAt(13) != 0x3A ||
      text.codeUnitAt(16) != 0x3A ||
      text.codeUnitAt(19) != 0x2E) {
    return null;
  }
  final hour = _parseDigits(text, 11, 2);
  final minute = _parseDigits(text, 14, 2);
  final second = _parseDigits(text, 17, 2);
  final millisecond = _parseDigits(text, 20, 3);
  if (hour == null ||
      minute == null ||
      second == null ||
      millisecond == null) {
    return null;
  }
  if (hour > 23 || minute > 59 || second > 59) return null;
  var microsecond = 0;
  if (len == 26) {
    final us = _parseDigits(text, 23, 3);
    if (us == null || us == 0) return null;
    microsecond = us;
  }
  final dt = DateTime(
    year,
    month,
    day,
    hour,
    minute,
    second,
    millisecond,
    microsecond,
  );
  return dt.year == year && dt.month == month && dt.day == day ? dt : null;
}

DateTime parseIsoDateTime(String text) =>
    tryParseCanonicalLocalIsoDateTime(text) ?? DateTime.parse(text);

const maxAmountMinor = 900000000000099;
const _maxAmountMajor = maxAmountMinor ~/ 100;

bool isValidAmountMinor(int value, {bool allowZero = false}) =>
    value >= (allowZero ? 0 : 1) && value <= maxAmountMinor;

int? parseAmountMinor(String input) {
  final text = input.trim();
  final length = text.length;
  if (length == 0) return null;
  var i = 0;
  var major = 0;
  var majorDigits = 0;
  while (i < length) {
    final code = text.codeUnitAt(i);
    if (code >= 0x30 && code <= 0x39) {
      majorDigits++;
      final digit = code - 0x30;
      if (major > (_maxAmountMajor - digit) ~/ 10) return null;
      major = major * 10 + digit;
      i++;
    } else {
      break;
    }
  }
  if (majorDigits == 0) return null;
  var cents = 0;
  if (i < length) {
    if (text.codeUnitAt(i) != 0x2E) return null;
    i++;
    final remaining = length - i;
    if (remaining > 2) return null;
    if (remaining >= 1) {
      final d1 = text.codeUnitAt(i) - 0x30;
      if (d1 < 0 || d1 > 9) return null;
      cents = d1 * 10;
      if (remaining == 2) {
        final d2 = text.codeUnitAt(i + 1) - 0x30;
        if (d2 < 0 || d2 > 9) return null;
        cents += d2;
      }
    }
  }
  return major * 100 + cents;
}

String money(int minor, {bool signed = false, String symbol = r'$'}) {
  final absolute = minor.abs();
  final majorRaw = (absolute ~/ 100).toString();
  final String major;
  final len = majorRaw.length;
  if (len <= 3) {
    major = majorRaw;
  } else {
    final buffer = StringBuffer();
    var firstGroup = len % 3;
    if (firstGroup == 0) firstGroup = 3;
    buffer.write(majorRaw.substring(0, firstGroup));
    for (var i = firstGroup; i < len; i += 3) {
      buffer.write(',');
      buffer.write(majorRaw.substring(i, i + 3));
    }
    major = buffer.toString();
  }
  final cents = absolute % 100;
  final fraction =
      cents == 0 ? '' : (cents < 10 ? '.0$cents' : '.$cents');
  final sign = minor < 0 ? '−' : (signed && minor > 0 ? '+' : '');
  return '$sign$symbol$major$fraction';
}

String amountInputText(int minor) {
  final cents = minor % 100;
  if (cents == 0) return '${minor ~/ 100}';
  if (cents % 10 == 0) return '${minor ~/ 100}.${cents ~/ 10}';
  return '${minor ~/ 100}.${cents < 10 ? '0$cents' : '$cents'}';
}

const weekdayLabels = ['一', '二', '三', '四', '五', '六', '日'];

String dayLabel(DateTime day, DateTime now) {
  final yesterday = DateTime(now.year, now.month, now.day - 1);
  final prefix =
      sameDay(day, now)
          ? '今天 · '
          : sameDay(day, yesterday)
          ? '昨天 · '
          : '';
  return '$prefix${day.month}月${day.day}日 週${weekdayLabels[day.weekday - 1]}';
}

String twoDigits(int number) =>
    number >= 0 && number < 10 ? '0$number' : number.toString().padLeft(2, '0');
String shortDate(DateTime date) => '${date.month}/${twoDigits(date.day)}';
String clockText(DateTime date) =>
    '${twoDigits(date.hour)}:${twoDigits(date.minute)}';
String dateKey(DateTime date) =>
    '${date.year}-${twoDigits(date.month)}-${twoDigits(date.day)}';
bool sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;
bool sameMonth(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month;
