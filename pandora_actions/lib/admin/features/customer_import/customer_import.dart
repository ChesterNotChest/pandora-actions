import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

import '../../../core/errors/app_failure.dart';

const customerImportMaxBytes = 5 * 1024 * 1024;
const customerImportHeaders = [
  '会员备注',
  '会员到期日',
  '会员权益已省金额',
  '活动参与次数',
  '未中奖次数',
  '下单时间',
];

class CustomerImportRow {
  const CustomerImportRow({
    required this.number,
    required this.source,
    required this.membershipExpiresOn,
    required this.sourceOrderAt,
    required this.errors,
  });

  final int number;
  final List<String> source;
  final DateTime? membershipExpiresOn;
  final int? sourceOrderAt;
  final Map<String, String> errors;

  String get name => source[0];

  CustomerImportRow edit(int column, String value) {
    final values = [...source];
    final expiry = membershipExpiresOn;
    if (expiry != null) values[1] = expiry.toIso8601String().split('T').first;
    final order = sourceOrderAt;
    if (order != null) {
      values[5] = DateTime.fromMillisecondsSinceEpoch(order, isUtc: true)
          .add(const Duration(hours: 8))
          .toIso8601String()
          .replaceFirst(RegExp(r'Z$'), '');
    }
    values[column] = value.trim();
    return _validate(number, values, false);
  }
}

abstract interface class CustomerImportGateway {
  Future<Map<String, dynamic>> previewCustomerImport(
    List<Map<String, Object?>> rows,
  );
  Future<Map<String, dynamic>> commitCustomerImport(
    List<Map<String, Object?>> rows,
  );
}

class UnavailableCustomerImportGateway implements CustomerImportGateway {
  const UnavailableCustomerImportGateway();

  @override
  Future<Map<String, dynamic>> previewCustomerImport(
    List<Map<String, Object?>> rows,
  ) async => throw AppFailure.backendUnavailable();

  @override
  Future<Map<String, dynamic>> commitCustomerImport(
    List<Map<String, Object?>> rows,
  ) async => throw AppFailure.backendUnavailable();
}

typedef CustomerImportEdits = ({
  String? type,
  bool notesPresent,
  String? notes,
});

Map<String, Object?> customerImportPayload(
  CustomerImportRow row,
  CustomerImportEdits? edits,
) {
  return {
    'row': row.number,
    'sourceOrderAt': row.sourceOrderAt,
    'customer': <String, Object?>{
      'name': row.name,
      'customerType': ?edits?.type,
      if (edits?.notesPresent == true) 'notes': edits!.notes,
      'membershipExpiresOn': row.membershipExpiresOn
          ?.toIso8601String()
          .split('T')
          .first,
      'benefitsReturnedAmount': row.source[2],
      'activityParticipationCount': int.parse(row.source[3]),
      'noWinCount': int.parse(row.source[4]),
    },
  };
}

typedef CustomerImportSelection = ({
  List<CustomerImportRow> winners,
  Map<int, String> conflicts,
  Set<int> skipped,
});

CustomerImportSelection selectCustomerImportRows(
  Iterable<CustomerImportRow> rows,
  Map<int, CustomerImportEdits> edits, {
  Set<int> excluded = const {},
}) {
  final groups = <String, List<CustomerImportRow>>{};
  final conflicts = <int, String>{};
  final winners = <CustomerImportRow>[];
  final skipped = <int>{};
  for (final row in rows) {
    if (row.errors.isNotEmpty) {
      if (!excluded.contains(row.number)) {
        conflicts[row.number] = '请修正字段或排除此行';
      }
      continue;
    }
    groups.putIfAbsent(row.name, () => []).add(row);
  }
  for (final group in groups.values) {
    group.sort((left, right) {
      final expiry =
          (right.membershipExpiresOn?.millisecondsSinceEpoch ??
                  -8640000000000000)
              .compareTo(
                left.membershipExpiresOn?.millisecondsSinceEpoch ??
                    -8640000000000000,
              );
      if (expiry != 0) return expiry;
      final time = right.sourceOrderAt!.compareTo(left.sourceOrderAt!);
      return time != 0 ? time : left.number.compareTo(right.number);
    });
    final first = group.first;
    final tied = group
        .where(
          (row) =>
              row.membershipExpiresOn == first.membershipExpiresOn &&
              row.sourceOrderAt == first.sourceOrderAt,
        )
        .toList();
    final firstContent = _importContent(first, edits[first.number]);
    final hasConflictingContents = tied.any(
      (row) => _importContent(row, edits[row.number]) != firstContent,
    );
    if (hasConflictingContents) {
      final included = tied
          .where((row) => !excluded.contains(row.number))
          .toList();
      if (included.isNotEmpty) {
        final candidate = included.first;
        final content = _importContent(candidate, edits[candidate.number]);
        if (included.every(
          (row) => _importContent(row, edits[row.number]) == content,
        )) {
          winners.add(candidate);
          skipped.addAll(included.skip(1).map((row) => row.number));
        } else {
          for (final row in included) {
            conflicts[row.number] = '同名且到期日和下单时间相同，资料不一致。请编辑会员到期日或排除该行。';
          }
        }
      }
    } else {
      if (!excluded.contains(first.number)) winners.add(first);
      skipped.addAll(tied.skip(1).map((row) => row.number));
    }
    skipped.addAll(group.skip(tied.length).map((row) => row.number));
  }
  skipped.removeAll(excluded);
  winners.sort((left, right) => left.number.compareTo(right.number));
  return (winners: winners, conflicts: conflicts, skipped: skipped);
}

Object _importContent(CustomerImportRow row, CustomerImportEdits? edits) {
  final amount = row.source[2].split('.');
  final cents =
      BigInt.parse(amount.first) * BigInt.from(100) +
      BigInt.parse((amount.length == 1 ? '' : amount.last).padRight(2, '0'));
  return (
    cents,
    int.parse(row.source[3]),
    int.parse(row.source[4]),
    edits?.type,
    edits?.notesPresent ?? false,
    edits?.notes,
  );
}

/// Parses the local sheet without retaining any of its unrelated order fields.
List<CustomerImportRow> parseCustomerImportWorkbook(List<int> bytes) {
  if (bytes.length > customerImportMaxBytes) {
    throw const FormatException('Excel 文件不能超过 5 MiB');
  }
  final Archive archive;
  try {
    archive = ZipDecoder().decodeBytes(bytes);
  } on Object {
    throw const FormatException('无法读取 Excel，请选择有效的 .xlsx 文件');
  }
  final workbook = _part(archive, 'xl/workbook.xml');
  final first = workbook.rootElement.findAllElements('sheet').firstOrNull;
  if (first == null) throw const FormatException('工作簿没有工作表');
  final id = first.attributes
      .where((attr) => attr.name.local == 'id')
      .firstOrNull
      ?.value;
  final relationships = _part(archive, 'xl/_rels/workbook.xml.rels');
  final relation = relationships.rootElement.childElements
      .where((element) => element.getAttribute('Id') == id)
      .firstOrNull;
  final target = relation?.getAttribute('Target');
  if (target == null || relation?.getAttribute('TargetMode') == 'External') {
    throw const FormatException('无法定位第一张工作表');
  }
  final sheetPath = Uri.parse('/xl/workbook.xml').resolve(target).path;
  final sheet = _part(archive, sheetPath.substring(1));
  final shared = archive.findFile('xl/sharedStrings.xml') == null
      ? const <String>[]
      : _part(
          archive,
          'xl/sharedStrings.xml',
        ).rootElement.childElements.map(_joinedText).toList(growable: false);
  final date1904 = workbook.rootElement
      .findElements('workbookPr')
      .firstOrNull
      ?.getAttribute('date1904');
  final sheetRows = sheet.rootElement.findAllElements('row').iterator;
  if (!sheetRows.moveNext()) throw const FormatException('Excel 没有表头');
  final headers = _cells(sheetRows.current, shared);
  final columns = <String>[];
  for (final header in customerImportHeaders) {
    final matches = headers.entries.where(
      (cell) => cell.value.trim() == header,
    );
    if (matches.length != 1) {
      throw FormatException(
        matches.isEmpty ? '缺少必需列：$header' : '必需列重复：$header',
      );
    }
    columns.add(matches.single.key);
  }
  final result = <CustomerImportRow>[];
  var nextRow = 2;
  while (sheetRows.moveNext()) {
    final row = sheetRows.current;
    final number = int.tryParse(row.getAttribute('r') ?? '') ?? nextRow;
    nextRow = number + 1;
    final cells = _cells(row, shared, columns);
    final values = columns
        .map((column) => cells[column]?.trim() ?? '')
        .toList();
    if (values.every((value) => value.isEmpty)) continue;
    result.add(
      _validate(number, values, date1904 == '1' || date1904 == 'true'),
    );
  }
  return result;
}

XmlDocument _part(Archive archive, String name) {
  final file = archive.findFile(name);
  const expandedLimit = 16 * 1024 * 1024;
  if (file == null || !file.isFile || file.size > expandedLimit) {
    throw const FormatException('Excel 工作表结构无效或内容过大');
  }
  try {
    final bytes = file.content as List<int>;
    if (bytes.length > expandedLimit) {
      throw const FormatException('Excel 内容过大');
    }
    return XmlDocument.parse(utf8.decode(bytes));
  } on Object {
    throw const FormatException('Excel 内容无效或过大');
  }
}

String _joinedText(XmlElement element) =>
    element.findAllElements('t').map((text) => text.innerText).join();

Map<String, String> _cells(
  XmlElement row,
  List<String> shared, [
  List<String>? columns,
]) {
  final result = <String, String>{};
  for (final cell in row.findElements('c')) {
    final address = cell.getAttribute('r') ?? '';
    final column = address.replaceAll(RegExp(r'[0-9]'), '');
    if (column.isEmpty || (columns != null && !columns.contains(column))) {
      continue;
    }
    final type = cell.getAttribute('t');
    final raw = cell.getElement('v')?.innerText ?? '';
    if (type == 's') {
      final index = int.tryParse(raw);
      if (index == null || index < 0 || index >= shared.length) {
        throw const FormatException('Excel 的文本索引无效');
      }
      result[column] = shared[index];
    } else {
      result[column] = type == 'inlineStr' ? _joinedText(cell) : raw;
    }
  }
  return result;
}

CustomerImportRow _validate(int number, List<String> values, bool date1904) {
  final errors = <String, String>{};
  if (values[0].isEmpty || values[0].runes.length > 128) {
    errors[customerImportHeaders[0]] = '需填写 1–128 个字符';
  }
  final expiry = values[1].isEmpty ? null : _date(values[1], date1904, false);
  if (values[1].isNotEmpty && expiry == null) {
    errors[customerImportHeaders[1]] = '日期无效';
  }
  if (!RegExp(r'^(?:0|[1-9]\d{0,15})(?:\.\d{1,2})?$').hasMatch(values[2])) {
    errors[customerImportHeaders[2]] = '需填写非负金额，最多 16 位整数和 2 位小数';
  }
  for (final index in [3, 4]) {
    final value = int.tryParse(values[index]);
    if (!RegExp(r'^\d+$').hasMatch(values[index]) ||
        value == null ||
        value > 2147483647) {
      errors[customerImportHeaders[index]] = '需填写 0–2147483647 的整数';
    }
  }
  final order = _date(values[5], date1904, true);
  if (order == null) errors[customerImportHeaders[5]] = '下单时间无效';
  return CustomerImportRow(
    number: number,
    source: List.unmodifiable(values),
    membershipExpiresOn: expiry,
    sourceOrderAt: order
        ?.subtract(const Duration(hours: 8))
        .millisecondsSinceEpoch,
    errors: Map.unmodifiable(errors),
  );
}

DateTime? _date(String text, bool date1904, bool withTime) {
  final serial = RegExp(r'^(\d{1,7})(?:\.(\d{1,18}))?$').firstMatch(text);
  if (serial != null) {
    final days = int.parse(serial[1]!);
    if (days > 2958465 || (!date1904 && (days == 0 || days == 60))) {
      return null;
    }
    final fraction = serial[2];
    if (!withTime && fraction != null && fraction.contains(RegExp(r'[1-9]'))) {
      return null;
    }
    final millis = fraction == null
        ? 0
        : (BigInt.parse(fraction) *
                  BigInt.from(Duration.millisecondsPerDay) ~/
                  BigInt.from(10).pow(fraction.length))
              .toInt();
    final epoch = date1904 ? DateTime.utc(1904) : DateTime.utc(1899, 12, 31);
    final result = epoch.add(
      Duration(
        days: !date1904 && days > 60 ? days - 1 : days,
        milliseconds: millis,
      ),
    );
    return result.year <= 9999 ? result : null;
  }
  final pattern = withTime
      ? r'^(\d{4})-(\d{2})-(\d{2})[ T](\d{2}):(\d{2}):(\d{2})(?:\.(\d{1,3}))?$'
      : r'^(\d{4})-(\d{2})-(\d{2})$';
  final match = RegExp(pattern).firstMatch(text);
  if (match == null) return null;
  final year = int.parse(match[1]!);
  final month = int.parse(match[2]!);
  final day = int.parse(match[3]!);
  final hour = withTime ? int.parse(match[4]!) : 0;
  final minute = withTime ? int.parse(match[5]!) : 0;
  final second = withTime ? int.parse(match[6]!) : 0;
  if (year < 1000 || hour > 23 || minute > 59 || second > 59) return null;
  final millis = withTime ? int.parse((match[7] ?? '').padRight(3, '0')) : 0;
  final value = DateTime.utc(year, month, day, hour, minute, second, millis);
  return value.month == month && value.day == day ? value : null;
}
