import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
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
  '会员名称',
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
  'B': '旧用户',
  'U': '旧会员',
  'D': ' 测试客户 ',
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
  _ImportGateway({this.commitFailure, this.mixedResults = false});

  final AppFailure? commitFailure;
  final bool mixedResults;
  List<Map<String, Object?>>? previewed;
  List<Map<String, Object?>>? committed;

  @override
  Future<Map<String, dynamic>> previewCustomerImport(
    List<Map<String, Object?>> rows,
  ) async {
    previewed = rows;
    return {
      'rows': [
        for (final row in rows)
          <String, dynamic>{
            'row': row['row'],
            'status': mixedResults
                ? switch (row['row']) {
                    4 => 'CREATE',
                    5 => 'UPDATE',
                    _ => 'SKIP',
                  }
                : 'UPDATE',
            if (!mixedResults || row['row'] != 4) ...{
              'matchedCustomerId': 42,
              'existing': {
                'updatedAt': '2026-12-01T00:00:00Z',
                'customerType': 'ENTERPRISE',
                'notes': '原备注',
                'membershipExpiresOn': '2027-01-01',
                'sourceOrderAt': 1790814600000,
              },
            },
            'errors': <String, String>{},
          },
      ],
    };
  }

  @override
  Future<Map<String, dynamic>> commitCustomerImport(
    List<Map<String, Object?>> rows,
  ) async {
    committed = rows;
    if (commitFailure case final failure?) throw failure;
    if (mixedResults) {
      return {
        'created': 1,
        'updated': 1,
        'skipped': 2,
        'skippedRows': [
          {'row': 6, 'name': '客户6', 'reason': 'OLDER'},
          {'row': 7, 'name': '客户7', 'reason': 'UNCHANGED'},
        ],
      };
    }
    return {'created': 0, 'updated': 1, 'skipped': 0};
  }
}

class _LateGateway implements CustomerImportGateway {
  Completer<Map<String, dynamic>>? previewCompleter;
  Completer<Map<String, dynamic>>? commitCompleter;

  @override
  Future<Map<String, dynamic>> previewCustomerImport(
    List<Map<String, Object?>> rows,
  ) {
    previewCompleter = Completer();
    return previewCompleter!.future;
  }

  @override
  Future<Map<String, dynamic>> commitCustomerImport(
    List<Map<String, Object?>> rows,
  ) {
    commitCompleter = Completer();
    return commitCompleter!.future;
  }
}

CustomerImportRow _draftRow(
  int number,
  String name,
  String expiry,
  String amount,
) {
  final parsed = parseCustomerImportWorkbook(
    _workbook(_headers, {..._row, 'D': name, 'C': expiry, 'E': amount}),
  ).single;
  return CustomerImportRow(
    number: number,
    source: parsed.source,
    membershipExpiresOn: parsed.membershipExpiresOn,
    sourceOrderAt: parsed.sourceOrderAt,
    errors: parsed.errors,
  );
}

Future<void> _openDraft(
  WidgetTester tester,
  CustomerImportGateway gateway,
  List<CustomerImportRow> rows,
) async {
  await tester.pumpWidget(
    MaterialApp(
      home: CustomerImportPage(
        pickFile: () async => XFile.fromData(
          _workbook(_headers, _row),
          name: 'fixture.xlsx',
          path: 'fixture.xlsx',
        ),
        parseFile: (_) async => rows,
        gateway: gateway,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('排除最新行不回退，恢复后仅发送最新行', (tester) async {
    final gateway = _ImportGateway();
    await _openDraft(tester, gateway, [
      _draftRow(4, '同名客户', '2028-01-01', '20'),
      _draftRow(5, '同名客户', '2027-01-01', '10'),
      _draftRow(6, '其他客户', '2028-01-01', '30'),
    ]);
    final preview = find.widgetWithText(OutlinedButton, '预览');
    await tester.tap(find.byTooltip('排除第 4 行'));
    await tester.pumpAndSettle();
    await tester.tap(preview);
    await tester.pumpAndSettle();
    expect(gateway.previewed!.map((row) => row['row']), [6]);
    await tester.tap(find.byTooltip('恢复第 4 行'));
    await tester.pumpAndSettle();
    await tester.tap(preview);
    await tester.pumpAndSettle();
    expect(gateway.previewed!.map((row) => row['row']), [4, 6]);
    await tester.tap(find.widgetWithText(FilledButton, '确认导入'));
    await tester.pumpAndSettle();
    expect(gateway.committed!.map((row) => row['row']), [4, 6]);
  });

  testWidgets('同键冲突排除后仅发送保留行', (tester) async {
    final gateway = _ImportGateway();
    await _openDraft(tester, gateway, [
      _draftRow(4, '同名客户', '2028-01-01', '20'),
      _draftRow(5, '同名客户', '2028-01-01', '30'),
    ]);
    final preview = find.widgetWithText(OutlinedButton, '预览');
    expect(tester.widget<OutlinedButton>(preview).onPressed, isNull);
    await tester.tap(find.byTooltip('排除第 4 行'));
    await tester.pumpAndSettle();
    await tester.tap(preview);
    await tester.pumpAndSettle();
    expect(gateway.previewed!.map((row) => row['row']), [5]);
  });

  testWidgets('回填资料不受其他格编辑影响且需要重新预览', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1350, 720));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final gateway = _ImportGateway();
    await _openDraft(tester, gateway, [
      _draftRow(4, '既有客户', '2028-01-01', '20'),
    ]);
    await tester.tap(find.widgetWithText(OutlinedButton, '预览'));
    await tester.pumpAndSettle();
    expect(find.text('企业'), findsOneWidget);
    expect(find.text('原备注'), findsOneWidget);
    expect(find.textContaining('库内到期日 2027-01-01'), findsOneWidget);
    await tester.tap(find.text('20'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), '21');
    await tester.pumpAndSettle();
    expect(find.text('企业'), findsOneWidget);
    expect(find.text('原备注'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, '确认导入'))
          .onPressed,
      isNull,
    );
  });

  testWidgets('混合导入摘要与两条跳过原因', (tester) async {
    final gateway = _ImportGateway(mixedResults: true);
    await _openDraft(tester, gateway, [
      for (var number = 4; number <= 7; number++)
        _draftRow(number, '客户$number', '2028-01-01', '20'),
    ]);
    await tester.tap(find.widgetWithText(OutlinedButton, '预览'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '确认导入'));
    await tester.pumpAndSettle();
    expect(find.textContaining('已创建 1，已更新 1，已跳过 2'), findsOneWidget);
    expect(find.text('第 6 行 · 客户6 · 早于现有资料'), findsOneWidget);
    expect(find.text('第 7 行 · 客户7 · 与现有资料相同'), findsOneWidget);
  });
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

  testWidgets('默认included与X排除', (tester) async {
    final input = XFile.fromData(
      _workbook(_headers, _row),
      name: 'fixture.xlsx',
      path: 'fixture.xlsx',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: CustomerImportPage(
          pickFile: () async => input,
          parseFile: (bytes) async => parseCustomerImportWorkbook(bytes),
          gateway: _ImportGateway(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final preview = find.widgetWithText(OutlinedButton, '预览');
    final exclude = find.byTooltip('排除第 4 行');
    expect(find.text('排除第 4 行'), findsNothing);
    final excludeButton = tester.widget<IconButton>(
      find.ancestor(of: exclude, matching: find.byType(IconButton)),
    );
    expect(excludeButton.padding, const EdgeInsets.all(4));
    expect((excludeButton.icon as Icon).icon, Icons.close);
    expect(tester.widget<OutlinedButton>(preview).onPressed, isNotNull);
    await tester.tap(exclude);
    await tester.pumpAndSettle();
    expect(find.textContaining('已排除'), findsOneWidget);
    expect(tester.widget<OutlinedButton>(preview).onPressed, isNull);
    await tester.tap(find.byTooltip('恢复第 4 行'));
    await tester.pumpAndSettle();
    expect(tester.widget<OutlinedButton>(preview).onPressed, isNotNull);
  });

  testWidgets('确认失败保留草稿和行错误', (tester) async {
    final gateway = _ImportGateway(
      commitFailure: const AppFailure(
        FailureKind.conflict,
        fields: {'rows.4.name': '预览目标已变化'},
      ),
    );
    final input = XFile.fromData(
      _workbook(_headers, _row),
      name: 'fixture.xlsx',
      path: 'fixture.xlsx',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: CustomerImportPage(
          pickFile: () async => input,
          parseFile: (bytes) async => parseCustomerImportWorkbook(bytes),
          gateway: gateway,
          onImported: () => fail('失败后不应刷新客户列表'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final preview = find.widgetWithText(OutlinedButton, '预览');
    final confirm = find.widgetWithText(FilledButton, '确认导入');
    await tester.tap(preview);
    await tester.pumpAndSettle();
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(find.text('测试客户'), findsOneWidget);
    expect(find.text('预览目标已变化'), findsOneWidget);
    expect(find.byTooltip('排除第 4 行'), findsOneWidget);
    expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
    expect(tester.widget<OutlinedButton>(preview).onPressed, isNotNull);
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
      () => parseCustomerImportWorkbook(_workbook([..._headers, '会员备注'], _row)),
      throwsFormatException,
    );
  });

  test('会员备注映射名称而非备注', () {
    final row = parseCustomerImportWorkbook(
      _workbook([..._headers, '用户名称'], _row),
    ).single;
    final customer = customerImportPayload(row, null)['customer'] as Map;
    expect(customer['name'], '测试客户');
    expect(customer.containsKey('notes'), isFalse);
    for (final value in ['   ', '🐱' * 129]) {
      final invalid = parseCustomerImportWorkbook(
        _workbook(_headers, {..._row, 'D': value}),
      ).single;
      expect(invalid.errors.keys, ['会员备注']);
    }
    expect(
      parseCustomerImportWorkbook(
        _workbook(_headers, {..._row, 'D': '🐱' * 128}),
      ).single.errors,
      isEmpty,
    );
  });

  test('会员备注相同会员名称不同合组', () {
    final first = parseCustomerImportWorkbook(_workbook(_headers, _row)).single;
    final other = parseCustomerImportWorkbook(
      _workbook(_headers, {
        ..._row,
        'U': '其他',
        'B': '另一人',
        'D': '测试客户',
        'C': '2028-01-01',
      }),
    ).single;
    expect(selectCustomerImportRows([first, other], {}).winners, [other]);
  });

  test('会员名称相同会员备注不同分开', () {
    final first = _draftRow(4, 'A', '2027-01-01', '10');
    final other = _draftRow(5, 'a', '2028-01-01', '10');
    expect(selectCustomerImportRows([first, other], {}).winners, [
      first,
      other,
    ]);
  });

  testWidgets('重选非法表头保留原草稿与可恢复错误', (tester) async {
    var headers = _headers;
    await tester.pumpWidget(
      MaterialApp(
        home: CustomerImportPage(
          pickFile: () async => XFile.fromData(
            _workbook(headers, _row),
            name: 'fixture.xlsx',
            path: 'fixture.xlsx',
          ),
          parseFile: (bytes) async => parseCustomerImportWorkbook(bytes),
          gateway: _ImportGateway(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('测试客户'), findsOneWidget);
    headers = _headers.where((h) => h != '会员备注').toList();
    await tester.tap(find.text('重新选择 Excel'));
    await tester.pumpAndSettle();
    expect(find.textContaining('缺少必需列：会员备注'), findsOneWidget);
    expect(find.text('测试客户'), findsOneWidget);
    headers = _headers;
    await tester.tap(find.text('重新选择 Excel'));
    await tester.pumpAndSettle();
    expect(find.textContaining('缺少必需列'), findsNothing);
  });

  testWidgets('会员备注不落入客户备注列', (tester) async {
    final gateway = _ImportGateway(mixedResults: true);
    await _openDraft(tester, gateway, [
      _draftRow(4, '客户甲', '2028-01-01', '20'),
      _draftRow(5, '客户乙', '2028-01-01', '30'),
    ]);
    await tester.tap(find.text('预览'));
    await tester.pumpAndSettle();
    expect(find.text('客户甲'), findsOneWidget);
    expect(find.text('客户乙'), findsOneWidget);
    expect(find.text('—'), findsOneWidget);
    expect(find.text('原备注'), findsOneWidget);
    expect(find.text('会员名称'), findsNothing);
    expect(find.text('用户名称'), findsNothing);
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
        'D': '',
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
    expect(find.text('旧用户'), findsNothing);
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

  testWidgets('草稿字段默认与单元格编辑', (tester) async {
    final gateway = _ImportGateway(mixedResults: true);
    await _openDraft(tester, gateway, [
      _draftRow(4, '新客户', '2028-01-01', '20'),
      _draftRow(5, '既有客户', '2028-01-01', '30'),
    ]);
    await tester.tap(find.widgetWithText(OutlinedButton, '预览'));
    await tester.pumpAndSettle();
    // 新客户默认普通类型、备注为空；既有客户类型/备注回填
    expect(find.text('普通'), findsOneWidget);
    expect(find.text('企业'), findsOneWidget);
    expect(find.text('原备注'), findsOneWidget);
    expect(find.text('—'), findsOneWidget);
    // 无联系方式/地址/会员名称列
    expect(find.text('联系方式'), findsNothing);
    expect(find.text('收货地址'), findsNothing);
  });

  testWidgets('X图标与客户匹配行色', (tester) async {
    final gateway = _ImportGateway(mixedResults: true);
    await _openDraft(tester, gateway, [
      _draftRow(4, '新客户', '2028-01-01', '20'),
      _draftRow(5, '既有客户', '2028-01-01', '30'),
    ]);
    await tester.tap(find.widgetWithText(OutlinedButton, '预览'));
    await tester.pumpAndSettle();
    // 唯一匹配行浅绿
    final matched = tester.widget<Container>(
      find
          .ancestor(
            of: find.text('第 5 行\n将更新'),
            matching: find.byType(Container),
          )
          .first,
    );
    final surface = Theme.of(tester.element(find.byType(Scaffold)))
        .colorScheme
        .surface;
    expect(
      matched.color,
      Color.alphaBlend(Colors.green.withValues(alpha: 0.14), surface),
    );
    // 未匹配无特殊底色
    final unmatched = tester.widget<Container>(
      find
          .ancestor(
            of: find.text('第 4 行\n将创建'),
            matching: find.byType(Container),
          )
          .first,
    );
    expect(unmatched.color, isNull);
    // 首列只有 X 图标
    expect(find.byTooltip('排除第 4 行'), findsOneWidget);
    expect(find.byTooltip('排除第 5 行'), findsOneWidget);
  });

  testWidgets('首列X无小字但语义完整', (tester) async {
    final semantics = tester.ensureSemantics();
    await _openDraft(tester, _ImportGateway(), [
      _draftRow(4, '客户', '2028-01-01', '20'),
    ]);
    // 无底部可见小字
    expect(find.text('排除'), findsNothing);
    // tooltip 与读屏名称说明排除
    expect(find.byTooltip('排除第 4 行'), findsOneWidget);
    expect(
      tester
          .widgetList<Semantics>(
            find.descendant(
              of: find.byType(Scaffold),
              matching: find.byType(Semantics),
            ),
          )
          .any((node) => node.properties.tooltip == '排除第 4 行'),
      isTrue,
    );
    // 命中范围不小于 28
    final button = find.byTooltip('排除第 4 行');
    expect(tester.getSize(button).width, greaterThanOrEqualTo(28));
    expect(tester.getSize(button).height, greaterThanOrEqualTo(28));
    semantics.dispose();
  });

  testWidgets('冲突失败保留与迟到隔离', (tester) async {
    // 迟到 preview：页面关闭后完成，结果不显示、不抛错
    final previewGateway = _LateGateway();
    await _openDraft(tester, previewGateway, [
      _draftRow(4, '客户', '2028-01-01', '20'),
    ]);
    await tester.tap(find.widgetWithText(OutlinedButton, '预览'));
    await tester.pump();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    previewGateway.previewCompleter!.complete({
      'rows': [
        {
          'row': 4,
          'status': 'UPDATE',
          'matchedCustomerId': 42,
          'existing': <String, Object?>{},
          'errors': <String, String>{},
        },
      ],
    });
    await tester.pumpAndSettle();

    // 迟到 commit：预览通过后提交，页面关闭后完成，结果不显示、不抛错
    final commitGateway = _LateGateway();
    await _openDraft(tester, commitGateway, [
      _draftRow(4, '客户', '2028-01-01', '20'),
    ]);
    await tester.tap(find.widgetWithText(OutlinedButton, '预览'));
    await tester.pump();
    commitGateway.previewCompleter!.complete({
      'rows': [
        {
          'row': 4,
          'status': 'UPDATE',
          'matchedCustomerId': 42,
          'existing': <String, Object?>{'updatedAt': '2026-12-01T00:00:00Z'},
          'errors': <String, String>{},
        },
      ],
    });
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '确认导入'));
    await tester.pump();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    commitGateway.commitCompleter!.complete({
      'created': 0,
      'updated': 1,
      'skipped': 0,
    });
    await tester.pumpAndSettle();
  });
}
