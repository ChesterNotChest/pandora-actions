import 'package:pandora_actions/core/ui/paper_button.dart';

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/admin/features/customer_import/customer_import.dart';
import 'package:pandora_actions/admin/features/customer_import/customer_import_page.dart';
import 'package:xml/xml.dart';

import '../../api_admin/support/test_admin_api.dart';
import '../shell/support/admin_shell_test_support.dart';
import 'import_test_support.dart';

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
 <sheets><sheet name="订单" r:id="rId7"/><sheet name="忽略" r:id="rId2"/></sheets>
</workbook>''');
  add('xl/_rels/workbook.xml.rels', '''
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
 <Relationship Id="rId7" Target="worksheets/sheet7.xml"/>
<Relationship Id="rId2" Target="worksheets/sheet2.xml"/>
</Relationships>''');
  add('xl/worksheets/sheet7.xml', '''
<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">
 <sheetData><row r="1">${cells(columns, 1)}</row><row r="4">${cells(data, 4)}</row></sheetData>
</worksheet>''');
  add(
    'xl/worksheets/sheet2.xml',
    '<worksheet><sheetData><row/></sheetData></worksheet>',
  );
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
  await tester.tap(find.text('选择 Excel'));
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
    final preview = find.widgetWithText(PaperButton, '预览');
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
    await tester.tap(find.widgetWithText(PaperButton, '确认导入'));
    await tester.pumpAndSettle();
    expect(gateway.committed!.map((row) => row['row']), [4, 6]);
  });

  testWidgets('同键冲突排除后仅发送保留行', (tester) async {
    final gateway = _ImportGateway();
    await _openDraft(tester, gateway, [
      _draftRow(4, '同名客户', '2028-01-01', '20'),
      _draftRow(5, '同名客户', '2028-01-01', '30'),
    ]);
    final preview = find.widgetWithText(PaperButton, '预览');
    expect(tester.widget<PaperButton>(preview).onPressed, isNull);
    await tester.tap(find.byTooltip('排除第 4 行'));
    await tester.pumpAndSettle();
    await tester.tap(preview);
    await tester.pumpAndSettle();
    expect(gateway.previewed!.map((row) => row['row']), [5]);
    await tester.tap(find.text('确认导入'));
    await tester.pumpAndSettle();
    expect(gateway.committed!.map((row) => row['row']), [5]);
  });

  testWidgets('回填资料不受其他格编辑影响且需要重新预览', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1350, 720));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final gateway = _ImportGateway();
    await _openDraft(tester, gateway, [
      _draftRow(4, '既有客户', '2028-01-01', '20'),
    ]);
    await tester.tap(find.widgetWithText(PaperButton, '预览'));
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
          .widget<PaperButton>(find.widgetWithText(PaperButton, '确认导入'))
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
    await tester.tap(find.widgetWithText(PaperButton, '预览'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(PaperButton, '确认导入'));
    await tester.pumpAndSettle();
    expect(find.textContaining('已创建 1，已更新 1，已跳过 2'), findsOneWidget);
    expect(find.text('第 6 行 · 客户6 · 早于现有资料'), findsOneWidget);
    expect(find.text('第 7 行 · 客户7 · 与现有资料相同'), findsOneWidget);
    expect(find.text('选择 Excel'), findsOneWidget);
    expect(find.text('fixture.xlsx'), findsNothing);
    expect(find.text('原备注'), findsNothing);
    expect(find.text('预览'), findsNothing);
  });
  testWidgets('空态不展示必需列清单与备注映射提示', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: CustomerImportPage(
          pickFile: () async => XFile.fromData(
            _workbook(
              _headers.where((header) => header != '会员备注').toList(),
              _row,
            ),
            name: '缺少会员备注.xlsx',
            path: '缺少会员备注.xlsx',
          ),
          parseFile: (bytes) async => parseCustomerImportWorkbook(bytes),
          gateway: _ImportGateway(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('从 Excel 导入客户'), findsOneWidget);
    expect(find.textContaining('请选择不超过 5 MiB 的 .xlsx 文件'), findsOneWidget);
    expect(find.text('选择 Excel'), findsOneWidget);
    expect(find.text('必需列'), findsNothing);
    expect(find.text(customerImportHeaders.join('、')), findsNothing);
    expect(find.text('会员备注将用作客户名称。客户备注可在草稿中单独编辑。'), findsNothing);
    await tester.tap(find.text('选择 Excel'));
    await tester.pumpAndSettle();
    expect(find.textContaining('缺少必需列：会员备注'), findsOneWidget);
    expect(find.text('预览'), findsNothing);
  });

  testWidgets('导入页首屏选择Excel并生成草稿', (tester) async {
    var picks = 0;
    final gateway = _ImportGateway();
    await tester.pumpWidget(
      MaterialApp(
        home: CustomerImportPage(
          gateway: gateway,
          pickFile: () async {
            picks++;
            return XFile.fromData(
              _workbook(_headers, _row),
              name: '订单.xlsx',
              path: '订单.xlsx',
            );
          },
          parseFile: (bytes) async => parseCustomerImportWorkbook(bytes),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(picks, 0);
    expect(find.byType(Dialog), findsNothing);
    expect(find.byType(BackButton), findsNothing);
    await tester.tap(find.text('选择 Excel'));
    await tester.pumpAndSettle();
    expect(picks, 1);
    for (final value in [
      '第 4 行\n待预览',
      '测试客户',
      '未知',
      '123456789.10',
      '12',
      '3',
    ]) {
      expect(find.text(value), findsOneWidget);
    }
    expect(find.text('2026-10-01 08:30:00'), findsNothing);
    expect(find.text('下单时间（北京时间）'), findsNothing);
    for (final column in ['序号', '用户名称', '会员名称', '联系方式', '收货地址']) {
      expect(find.text(column), findsNothing);
    }
    expect(gateway.previewed, isNull);
    expect(gateway.committed, isNull);
  });

  testWidgets('导入文件限制5MiB与只读首工作表', (tester) async {
    var input = Uint8List(customerImportMaxBytes + 1);
    var parsed = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: CustomerImportPage(
          pickFile: () async =>
              XFile.fromData(input, name: '订单.xlsx', path: '订单.xlsx'),
          parseFile: (bytes) async {
            parsed++;
            return parseCustomerImportWorkbook(bytes);
          },
        ),
      ),
    );
    await tester.tap(find.text('选择 Excel'));
    await tester.pumpAndSettle();
    expect(parsed, 0);
    expect(find.text('Excel 文件不能超过 5 MiB'), findsOneWidget);
    input = _workbook(_headers, _row);
    await tester.tap(find.text('选择 Excel'));
    await tester.pumpAndSettle();
    expect(parsed, 1);
    expect(find.text('测试客户'), findsOneWidget);
    expect(find.text('共 1 行，错误 0 行'), findsOneWidget);
  });

  test('到期日相同比较下单时间与整行字段', () {
    final earlier = parseCustomerImportWorkbook(
      _workbook(_headers, {
        ..._row,
        'S': '2026-09-01 08:00:00',
        'E': '100',
        'G': '33',
      }),
    ).single;
    final later = parseCustomerImportWorkbook(_workbook(_headers, _row)).single;
    expect(
      selectCustomerImportRows([earlier, later], {}).winners.single.source,
      later.source,
    );
  });

  test('空到期日排前且整行字段胜出', () {
    final empty = _draftRow(4, '甲', '', '11');
    final known = _draftRow(5, '甲', '2027-01-01', '21');
    expect(
      selectCustomerImportRows([empty, known], {}).winners.single.source,
      known.source,
    );
  });

  testWidgets('同键冲突编辑到期日解除', (tester) async {
    final gateway = _ImportGateway();
    await _openDraft(tester, gateway, [
      _draftRow(4, '甲', '2028-01-01', '20'),
      _draftRow(5, '甲', '2028-01-01', '30'),
    ]);
    expect(find.textContaining('请编辑会员到期日或排除该行'), findsNWidgets(2));
    await tester.tap(find.text('2028-01-01').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), '2029-01-01');
    await tester.pumpAndSettle();
    await tester.tap(find.text('预览'));
    await tester.pumpAndSettle();
    expect(gateway.previewed!.single['row'], 5);
    expect(find.textContaining('资料不一致'), findsNothing);
  });

  testWidgets('单元格编辑只改本行不影响其他行', (tester) async {
    final gateway = _ImportGateway();
    await _openDraft(tester, gateway, [
      _draftRow(4, '甲', '2028-01-01', '20'),
      _draftRow(5, '乙', '2028-01-01', '30'),
    ]);
    await tester.tap(find.text('—').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), '新备注');
    await tester.tap(find.text('预览'));
    await tester.pumpAndSettle();
    expect(gateway.previewed!.first['customer'], containsPair('notes', '新备注'));
    expect(gateway.previewed!.last['customer'], isNot(contains('notes')));
    expect(find.text('原备注'), findsOneWidget);
  });

  testWidgets('精确金额空日期显示且不展示下单时间', (tester) async {
    final rows = [
      parseCustomerImportWorkbook(_workbook(_headers, _row)).single,
    ];
    final gateway = _ImportGateway();
    await _openDraft(tester, gateway, rows);
    expect(find.text('未知'), findsOneWidget);
    expect(find.text('123456789.10'), findsOneWidget);
    expect(find.text('2026-10-01 08:30:00'), findsNothing);
    await tester.tap(find.text('预览'));
    await tester.pumpAndSettle();
    expect(
      gateway.previewed!.single['sourceOrderAt'],
      rows.single.sourceOrderAt,
    );
    await tester.tap(find.text('确认导入'));
    await tester.pumpAndSettle();
    expect(
      gateway.committed!.single['sourceOrderAt'],
      rows.single.sourceOrderAt,
    );
    expect(find.text('2026-10-01 08:30:00'), findsNothing);
  });

  testWidgets('不展示下单时间且无会员名称列', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1400, 720));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await _openDraft(tester, _ImportGateway(), [_draftRow(4, '甲', '', '20')]);
    expect(find.text('下单时间（北京时间）'), findsNothing);
    expect(find.text('2026-10-01 08:30:00'), findsNothing);
    for (final h in ['用户名称', '会员名称', '序号', '联系方式', '收货地址']) {
      expect(find.text(h), findsNothing);
    }
  });

  testWidgets('无会员三色与绑定图标', (tester) async {
    await _openDraft(tester, _ImportGateway(), [_draftRow(4, '甲', '', '20')]);
    expect(find.byIcon(Icons.link), findsNothing);
    expect(find.byIcon(Icons.link_off), findsNothing);
    expect(find.textContaining('绑定'), findsNothing);
    final row = find
        .ancestor(of: find.text('甲'), matching: find.byType(Container))
        .first;
    expect(tester.widget<Container>(row).color, isNull);
  });

  testWidgets('提交失败保留已排除行与X状态', (tester) async {
    final gateway = _ImportGateway(
      commitFailure: const AppFailure(
        FailureKind.conflict,
        fields: {'rows.4.name': '目标变化'},
      ),
    );
    await _openDraft(tester, gateway, [
      _draftRow(4, '甲', '', '20'),
      _draftRow(5, '乙', '', '30'),
    ]);
    await tester.tap(find.byTooltip('排除第 5 行'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('预览'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('确认导入'));
    await tester.pumpAndSettle();
    expect(find.text('目标变化'), findsOneWidget);
    expect(find.textContaining('已排除'), findsOneWidget);
    expect(find.byTooltip('恢复第 5 行'), findsOneWidget);
    expect(find.textContaining('已创建'), findsNothing);
    expect(gateway.committed!.single['row'], 4);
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
    await tester.pumpWidget(
      MaterialApp(
        home: CustomerImportPage(
          pickFile: () async => input,
          parseFile: (bytes) async => parseCustomerImportWorkbook(bytes),
          gateway: gateway,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('选择 Excel'));
    await tester.pumpAndSettle();
    final confirm = find.widgetWithText(PaperButton, '确认导入');
    expect(tester.widget<PaperButton>(confirm).onPressed, isNull);
    await tester.tap(find.widgetWithText(PaperButton, '预览'));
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
    expect(find.text('选择 Excel'), findsOneWidget);
    expect(find.text('测试客户'), findsNothing);
    expect(find.text('fixture.xlsx'), findsNothing);
    expect(find.text('原备注'), findsNothing);
    expect(find.text('预览'), findsNothing);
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
    await tester.tap(find.text('选择 Excel'));
    await tester.pumpAndSettle();
    final preview = find.widgetWithText(PaperButton, '预览');
    final exclude = find.byTooltip('排除第 4 行');
    expect(find.text('排除第 4 行'), findsNothing);
    final excludeButton = tester.widget<IconButton>(
      find.ancestor(of: exclude, matching: find.byType(IconButton)),
    );
    expect(excludeButton.padding, const EdgeInsets.all(4));
    expect((excludeButton.icon as Icon).icon, Icons.close);
    expect(tester.widget<PaperButton>(preview).onPressed, isNotNull);
    await tester.tap(exclude);
    await tester.pumpAndSettle();
    expect(find.textContaining('已排除'), findsOneWidget);
    expect(tester.widget<PaperButton>(preview).onPressed, isNull);
    await tester.tap(find.byTooltip('恢复第 4 行'));
    await tester.pumpAndSettle();
    expect(tester.widget<PaperButton>(preview).onPressed, isNotNull);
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
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('选择 Excel'));
    await tester.pumpAndSettle();
    final preview = find.widgetWithText(PaperButton, '预览');
    final confirm = find.widgetWithText(PaperButton, '确认导入');
    await tester.tap(preview);
    await tester.pumpAndSettle();
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(find.text('测试客户'), findsOneWidget);
    expect(find.text('预览目标已变化'), findsOneWidget);
    expect(find.byTooltip('排除第 4 行'), findsOneWidget);
    expect(tester.widget<PaperButton>(confirm).onPressed, isNull);
    expect(tester.widget<PaperButton>(preview).onPressed, isNotNull);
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
    for (final header in customerImportHeaders) {
      expect(
        () => parseCustomerImportWorkbook(
          _workbook(_headers.where((h) => h != header).toList(), _row),
        ),
        throwsFormatException,
      );
    }
  });

  test('空表头不生成草稿', () {
    expect(
      () => parseCustomerImportWorkbook(_workbook([], _row)),
      throwsFormatException,
    );
  });

  test('重复必需列不生成草稿', () {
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
  });

  test('会员备注纯空白超长不回退', () {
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

  testWidgets('缺少必需列显示错误且重选失败保留草稿', (tester) async {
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
    await tester.tap(find.text('选择 Excel'));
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

  testWidgets('非法字段不得预览，排除后才允许其余行提交', (tester) async {
    final bad = _draftRow(4, '坏行', '', '1.234');
    final gateway = _ImportGateway();
    await _openDraft(tester, gateway, [bad, _draftRow(5, '合法行', '', '20')]);
    expect(find.textContaining('会员权益已省金额：需填写非负金额'), findsOneWidget);
    expect(find.text('1.234'), findsOneWidget);
    expect(
      tester
          .widget<PaperButton>(find.widgetWithText(PaperButton, '预览'))
          .onPressed,
      isNull,
    );
    expect(
      tester
          .widget<PaperButton>(find.widgetWithText(PaperButton, '确认导入'))
          .onPressed,
      isNull,
    );
    await tester.tap(find.byTooltip('排除第 4 行'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('预览'));
    await tester.pumpAndSettle();
    expect(gateway.previewed!.single['row'], 5);
  });

  testWidgets('草稿字段默认与单元格编辑', (tester) async {
    final gateway = _ImportGateway(mixedResults: true);
    await _openDraft(tester, gateway, [
      _draftRow(4, '新客户', '2028-01-01', '20'),
      _draftRow(5, '既有客户', '2028-01-01', '30'),
    ]);
    await tester.tap(find.widgetWithText(PaperButton, '预览'));
    await tester.pumpAndSettle();
    // 新客户默认个人类型、备注为空；既有客户类型/备注回填
    expect(find.text('个人'), findsOneWidget);
    expect(find.text('企业'), findsOneWidget);
    expect(find.text('普通'), findsNothing);
    expect(find.text('原备注'), findsOneWidget);
    expect(find.text('—'), findsOneWidget);
    // 无联系方式/地址/会员名称列
    expect(find.text('联系方式'), findsNothing);
    expect(find.text('收货地址'), findsNothing);
  });

  testWidgets('客户类型下拉显示个人和企业并发送新字面量', (tester) async {
    for (final option in const [('个人', 'PERSONAL'), ('企业', 'ENTERPRISE')]) {
      final gateway = _ImportGateway(mixedResults: true);
      await _openDraft(tester, gateway, [
        _draftRow(4, '新客户', '2028-01-01', '20'),
      ]);
      final dropdown = find.byType(DropdownButton<String>);
      expect(dropdown, findsOneWidget);
      expect(tester.widget<DropdownButton<String>>(dropdown).value, 'PERSONAL');
      expect(find.text('普通'), findsNothing);
      await tester.tap(dropdown);
      await tester.pumpAndSettle();
      expect(find.text('个人'), findsWidgets);
      expect(find.text('企业'), findsOneWidget);
      await tester.tap(find.text(option.$1).last);
      await tester.pumpAndSettle();
      expect(tester.widget<DropdownButton<String>>(dropdown).value, option.$2);
      expect(find.text('普通'), findsNothing);

      await tester.tap(find.widgetWithText(PaperButton, '预览'));
      await tester.pumpAndSettle();
      final previewCustomer =
          gateway.previewed!.single['customer'] as Map<String, Object?>;
      expect(previewCustomer['customerType'], option.$2);
      expect(jsonEncode(gateway.previewed), isNot(contains('ORDINARY')));
      expect(jsonEncode(gateway.previewed), isNot(contains('普通')));

      await tester.tap(find.text('确认导入'));
      await tester.pumpAndSettle();
      final commitCustomer =
          gateway.committed!.single['customer'] as Map<String, Object?>;
      expect(commitCustomer['customerType'], option.$2);
      expect(jsonEncode(gateway.committed), isNot(contains('ORDINARY')));
      expect(find.text('普通'), findsNothing);
    }
  });

  testWidgets('X图标与客户匹配行色', (tester) async {
    final gateway = _ImportGateway(mixedResults: true);
    await _openDraft(tester, gateway, [
      _draftRow(4, '新客户', '2028-01-01', '20'),
      _draftRow(5, '既有客户', '2028-01-01', '30'),
    ]);
    await tester.tap(find.widgetWithText(PaperButton, '预览'));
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
    final surface = Theme.of(tester.element(find.byType(CustomerImportPage)))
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
              of: find.byType(CustomerImportPage),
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

  testWidgets('管理端会话切换清空草稿与迟到结果', (tester) async {
    final session = admittedSession();
    final lateFile = Completer<XFile?>();
    var picks = 0;
    final backend = MockBackend()
      ..handler = (request) async => request.url.path.endsWith('/preview')
          ? ok({
              'rows': [previewProjection(4)],
            })
          : ok({
              'created': 0,
              'updated': 0,
              'skipped': 1,
              'skippedRows': [
                {'row': 4, 'name': '样例客户4', 'reason': 'OLDER'},
              ],
            });
    await pumpImport(
      tester,
      session,
      backend,
      picker: () async => picks++ == 0 ? importFixture() : lateFile.future,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('排除第 5 行'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('预览'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('确认导入'));
    await tester.pumpAndSettle();
    expect(find.textContaining('已跳过 1'), findsOneWidget);
    expect(find.textContaining('早于现有资料'), findsOneWidget);
    await tester.tap(find.text('选择 Excel'));
    await tester.pump();
    session.emit(admittedSession(userId: 'replacement').snapshot.value);
    lateFile.complete(importFixture());
    await tester.pumpAndSettle();
    expect(find.textContaining('已跳过 1'), findsNothing);
    expect(find.textContaining('样例客户'), findsNothing);
    expect(find.text('customers.xlsx'), findsNothing);
    expect(find.byTooltip('恢复第 5 行'), findsNothing);
    expect(find.text('选择 Excel'), findsOneWidget);
  });

  testWidgets('冲突失败保留与迟到隔离', (tester) async {
    // 迟到 preview：页面关闭后完成，结果不显示、不抛错
    final previewGateway = _LateGateway();
    await _openDraft(tester, previewGateway, [
      _draftRow(4, '客户', '2028-01-01', '20'),
    ]);
    await tester.tap(find.widgetWithText(PaperButton, '预览'));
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
    await tester.tap(find.widgetWithText(PaperButton, '预览'));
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
    await tester.tap(find.widgetWithText(PaperButton, '确认导入'));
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
