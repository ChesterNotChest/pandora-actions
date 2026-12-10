import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/customer/customer_import.dart';
import 'package:pandora_actions/field/features/customer/customer_import_page.dart';
import 'package:pandora_actions/field/features/customer/customer_models.dart';
import 'package:pandora_actions/field/features/customer/customer_repository.dart';
import 'package:pandora_actions/field/features/customer/customer_route_pages.dart';
import 'package:xml/xml.dart';

const _headers = [
  '序号',
  '用户名称',
  '会员到期日',
  '会员备注',
  '会员权益已省金额',
  '活动参与次数',
  '未中奖次数',
  '订单编号',
  '收货人',
  '手机号',
  '收货地址',
  '交易单号',
  '快递公司',
  '快递单号',
  '商品信息',
  '订单金额',
  '实付金额',
  '订单状态',
  '下单时间',
  '支付状态',
];

Uint8List _workbook(List<String> headers, Map<String, String> data) {
  final columns = {
    for (var i = 0; i < headers.length; i++)
      String.fromCharCode(65 + i): headers[i],
  };
  String cells(Map<String, String> values, int number) => values.entries
      .map(
        (pair) =>
            '<c r="${pair.key}$number" t="inlineStr"><is><t>${XmlText(pair.value).toXmlString()}</t></is></c>',
      )
      .join();
  final archive = Archive();
  void add(String name, String content) {
    final bytes = utf8.encode(content);
    archive.addFile(ArchiveFile(name, bytes.length, bytes));
  }

  add('xl/workbook.xml', '''
<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"
 xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">
 <sheets><sheet name="订单" r:id="rId7"/></sheets>
</workbook>''');
  add('xl/_rels/workbook.xml.rels', '''
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
 <Relationship Id="rId7" Target="worksheets/sheet7.xml"/>
</Relationships>''');
  add('xl/worksheets/sheet7.xml', '''
<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">
 <sheetData><row r="1">${cells(columns, 1)}</row><row r="4">${cells(data, 4)}</row></sheetData>
</worksheet>''');
  return Uint8List.fromList(ZipEncoder().encode(archive)!);
}

const _row = {
  'B': ' 测试客户 ',
  'D': '不应显示的备注',
  'E': '123456789.10',
  'F': '12',
  'G': '3',
  'J': '无效联系方式',
  'S': '2026-10-01 08:30:00',
};

class _Directory implements CustomerRepository {
  @override
  Future<CustomerPage<CustomerView>> listCustomers({
    required String keyword,
    required int page,
    required int size,
  }) async => CustomerPage(items: const [], page: page, size: size, total: 0);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _ImportGateway implements CustomerImportGateway {
  List<Map<String, Object?>>? committed;

  @override
  Future<Map<String, dynamic>> previewCustomerImport(
    List<Map<String, Object?>> rows,
  ) async => {
    'rows': [
      for (final row in rows)
        <String, dynamic>{
          'row': row['row'],
          'status': 'UPDATE',
          'matchedCustomerId': 42,
          'existing': {
            'updatedAt': '2026-12-01T00:00:00Z',
            'customerType': 'ENTERPRISE',
          },
          'errors': <String, String>{},
        },
    ],
  };

  @override
  Future<Map<String, dynamic>> commitCustomerImport(
    List<Map<String, Object?>> rows,
  ) async {
    committed = rows;
    return {'created': 0, 'updated': 1, 'skipped': 0};
  }
}

void main() {
  test('同名到期日优先', () {
    final olderOrder = parseCustomerImportWorkbook(
      _workbook(_headers, {
        ..._row,
        'C': '2028-01-01',
        'S': '2026-01-01 08:00:00',
      }),
    ).single;
    final newerOrder = parseCustomerImportWorkbook(
      _workbook(_headers, {..._row, 'C': '2027-01-01', 'E': '0.00'}),
    ).single;
    expect(selectCustomerImportRows([newerOrder, olderOrder], {}).winners, [
      olderOrder,
    ]);
  });

  test('同键冲突与完全相同折叠', () {
    final first = parseCustomerImportWorkbook(_workbook(_headers, _row)).single;
    final same = first.edit(2, '123456789.1');
    final different = first.edit(2, '123456789.11');
    expect(same.errors, isEmpty);
    expect(same.sourceOrderAt, first.sourceOrderAt);
    expect(selectCustomerImportRows([first, same], {}).winners, [first]);
    expect(
      selectCustomerImportRows([first, different], {}).conflicts,
      isNotEmpty,
    );
  });

  testWidgets('创建更新跳过摘要', (tester) async {
    final gateway = _ImportGateway();
    final input = XFile.fromData(
      _workbook(_headers, _row),
      name: 'fixture.xlsx',
      path: 'fixture.xlsx',
    );
    bool refreshed = false;
    await tester.pumpWidget(
      MaterialApp(
        home: CustomerImportPage(
          pickFile: () async => input,
          parseFile: (bytes) async => parseCustomerImportWorkbook(bytes),
          gateway: gateway,
          onImported: () => refreshed = true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    final confirm = find.widgetWithText(FilledButton, '确认导入');
    expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
    await tester.tap(find.widgetWithText(OutlinedButton, '预览'));
    await tester.pumpAndSettle();
    expect(find.textContaining('更新 1'), findsOneWidget);
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(gateway.committed!.single['expectedCustomerId'], 42);
    expect(
      gateway.committed!.single['expectedCustomerUpdatedAt'],
      '2026-12-01T00:00:00Z',
    );
    final fields =
        gateway.committed!.single['customer'] as Map<String, Object?>;
    expect(fields.containsKey('notes'), isFalse);
    expect(fields.containsKey('customerType'), isFalse);
    expect(find.textContaining('已更新 1'), findsOneWidget);
    expect(refreshed, isTrue);
  });

  test('六必需列忽略无关列', () {
    final row = parseCustomerImportWorkbook(_workbook(_headers, _row)).single;
    expect(row.number, 4);
    expect(row.source, [
      '测试客户',
      '',
      '123456789.10',
      '12',
      '3',
      '2026-10-01 08:30:00',
    ]);
    expect(row.errors, isEmpty);
    expect(
      parseCustomerImportWorkbook(
        _workbook(customerImportHeaders, {
          'A': '客户乙',
          'C': '10',
          'D': '0',
          'E': '1',
          'F': '2026-10-01 08:30:00',
        }),
      ).single.errors,
      isEmpty,
    );
  });

  test('缺少必需列不生成草稿', () {
    expect(
      () => parseCustomerImportWorkbook(
        _workbook(_headers.take(6).toList(), _row),
      ),
      throwsFormatException,
    );
    expect(
      () => parseCustomerImportWorkbook(_workbook([..._headers, '用户名称'], _row)),
      throwsFormatException,
    );
  });

  test('精确金额空日期与UTC墙钟', () {
    final row = parseCustomerImportWorkbook(_workbook(_headers, _row)).single;
    expect(row.source[2], '123456789.10');
    expect(row.membershipExpiresOn, isNull);
    expect(
      row.sourceOrderAt,
      DateTime.utc(2026, 10, 1, 0, 30).millisecondsSinceEpoch,
    );
  });

  test('非法必需值阻断行', () {
    final row = parseCustomerImportWorkbook(
      _workbook(_headers, {
        ..._row,
        'B': '',
        'C': '2026-02-30',
        'E': '-0.001',
        'F': '1.5',
        'G': '-2',
        'S': 'not-a-date',
      }),
    ).single;
    expect(row.errors.keys, customerImportHeaders);
  });

  testWidgets('独立导入入口与本地草稿', (tester) async {
    final authority = ValueNotifier(true);
    final directory = _Directory();
    final file = XFile.fromData(
      _workbook(_headers, {..._row, 'F': '-1'}),
      name: 'fixture.xlsx',
      path: 'fixture.xlsx',
    );
    Completer<XFile?> selection = Completer();
    await tester.pumpWidget(
      MaterialApp(
        home: ValueListenableBuilder(
          valueListenable: authority,
          builder: (_, allowed, _) => CustomerDirectoryRoute(
            repository: directory,
            isFounder: allowed,
            pickImportFile: () => selection.future,
            parseImportFile: (bytes) async =>
                parseCustomerImportWorkbook(bytes),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byTooltip('导入客户 Excel'), findsOneWidget);
    await tester.tap(find.byTooltip('导入客户 Excel'));
    await tester.pump(const Duration(milliseconds: 400));
    selection.complete(file);
    await tester.pumpAndSettle();
    expect(find.text('第 4 行 · 测试客户'), findsOneWidget);
    expect(find.textContaining('活动参与次数：需填写'), findsOneWidget);
    expect(find.text('不应显示的备注'), findsNothing);
    expect(find.text('预览'), findsNothing);
    expect(find.text('提交'), findsNothing);
    await tester.tap(find.byType(BackButton).last);
    await tester.pumpAndSettle();
    expect(find.text('第 4 行 · 测试客户'), findsNothing);

    selection = Completer();
    await tester.tap(find.byTooltip('导入客户 Excel'));
    await tester.pump(const Duration(milliseconds: 400));
    authority.value = false;
    await tester.pump();
    await tester.pump();
    selection.complete(file);
    await tester.pumpAndSettle();
    expect(find.text('客户维护权限已失效'), findsOneWidget);
    expect(find.text('第 4 行 · 测试客户'), findsNothing);
    await tester.tap(find.widgetWithText(TextButton, '返回'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('导入客户 Excel'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    authority.dispose();
  });
}
