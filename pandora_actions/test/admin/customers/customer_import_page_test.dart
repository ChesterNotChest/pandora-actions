import 'dart:async';

import 'package:pandora_actions/core/ui/paper_ui.dart';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:pandora_actions/core/ui/editorial_icon.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/shell/admin_session.dart';
import 'package:pandora_actions/admin/shell/admin_work_area.dart';

import '../../api_admin/support/test_admin_api.dart';
import '../shell/support/admin_shell_test_support.dart';
import 'import_test_support.dart';

void main() {
  testWidgets('创建、更新、跳过摘要', (tester) async {
    final backend = MockBackend();
    backend.handler = (request) async {
      final sent = requestJson(request)['rows'] as List;
      expect(sent.length, 3);
      if (request.url.path.endsWith('preview')) {
        return ok({
          'rows': [
            {'row': 4, 'status': 'CREATE', 'errors': <String, String>{}},
            previewProjection(5),
            {
              ...previewProjection(6),
              'status': 'SKIP',
              'matchedCustomerId': 43,
            },
          ],
        });
      }
      expect(sent.map((row) => row['expectedCustomerId']), [null, 42, 43]);
      return ok({
        'created': 1,
        'updated': 1,
        'skipped': 1,
        'skippedRows': [
          {'row': 6, 'name': '样例客户6', 'reason': 'OLDER'},
        ],
      });
    };
    await pumpImport(tester, admittedSession(), backend, rowCount: 4);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('排除第 7 行'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('预览'));
    await tester.pumpAndSettle();
    for (final status in ['将创建', '将更新', '将跳过']) {
      expect(find.textContaining(status), findsOneWidget);
    }
    expect(find.textContaining('库内到期日 2027-01-01'), findsNWidgets(2));
    await tester.tap(find.text('确认导入'));
    await tester.pumpAndSettle();
    expect(find.textContaining('已创建 1，已更新 1，已跳过 1'), findsOneWidget);
    expect(find.text('第 6 行 · 样例客户6 · 早于现有资料'), findsOneWidget);
    expect(find.text('customers.xlsx'), findsNothing);
  });
  testWidgets('冲突或失败保留', (tester) async {
    final backend = MockBackend()
      ..handler = (request) async => request.url.path.endsWith('preview')
          ? ok({
              'rows': [previewProjection(4)],
            })
          : apiFail(
              'IMPORT_PREVIEW_STALE',
              '请重新预览',
              status: 409,
              fields: {'rows.4.name': '匹配客户已变化'},
            );
    await pumpImport(tester, admittedSession(), backend);
    await tester.pumpAndSettle();
    for (final action in [
      find.byTooltip('排除第 5 行'),
      find.text('预览'),
      find.text('确认导入'),
    ]) {
      await tester.tap(action);
      await tester.pumpAndSettle();
    }
    expect(find.textContaining('匹配客户已变化'), findsOneWidget);
    expect(find.text('样例客户4'), findsOneWidget);
    expect(find.byTooltip('恢复第 5 行'), findsOneWidget);
    expect(find.textContaining('已创建'), findsNothing);
    expect(
      tester
          .widget<PaperButton>(find.widgetWithText(PaperButton, '确认导入'))
          .onPressed,
      isNull,
    );
  });
  testWidgets('导入草稿视觉与预览失效', (tester) async {
    final backend = MockBackend()
      ..handler = (_) async => ok({
        'rows': [
          previewProjection(4),
          {'row': 5, 'status': 'CREATE', 'errors': <String, String>{}},
        ],
      });
    await pumpImport(tester, admittedSession(), backend);
    await tester.pumpAndSettle();
    await tester.tap(find.text('预览'));
    await tester.pumpAndSettle();
    final header = find.text('客户名称');
    expect(tester.widget<Text>(header).style!.fontSize, 14);
    expect(
      tester
          .widget<Padding>(
            find.ancestor(of: header, matching: find.byType(Padding)).first,
          )
          .padding,
      const EdgeInsets.all(4),
    );
    final x = find.byTooltip('排除第 4 行');
    expect(
      find.descendant(
        of: x,
        matching: find.byWidgetPredicate(
          (w) => w is EditorialIcon && w.glyph == EditorialGlyph.close,
        ),
      ),
      findsOneWidget,
    );
    expect(find.text('排除'), findsNothing);
    final confirm = find.widgetWithText(PaperButton, '确认导入');
    expect(tester.widget<PaperButton>(confirm).onPressed, isNotNull);
    await tester.tap(find.text('库内备注'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), '更新备注');
    await tester.pumpAndSettle();
    expect(tester.widget<PaperButton>(confirm).onPressed, isNull);
    expect(backend.requests.length, 1);
  });

  testWidgets('草稿只消费预览投影不读取客户', (tester) async {
    final backend = MockBackend();
    backend.handler = (request) async {
      expect(request.method, 'POST');
      if (request.url.path.endsWith('/preview')) {
        return ok({
          'rows': [previewProjection(4), previewProjection(5)],
        });
      }
      return ok({'created': 0, 'updated': 2, 'skipped': 0});
    };
    await pumpImport(tester, admittedSession(), backend);
    await tester.pumpAndSettle();
    await tester.tap(find.text('预览'));
    await tester.pumpAndSettle();
    expect(find.text('企业'), findsNWidgets(2));
    expect(find.text('库内备注'), findsNWidgets(2));
    expect(find.textContaining('库内到期日 2027-01-01'), findsNWidgets(2));
    expect(find.textContaining('库内下单时间'), findsNothing);
    expect(find.text('下单时间（北京时间）'), findsNothing);
    expect(find.textContaining('2026-10-01 08:30:00'), findsNothing);
    expect(find.text('联系方式'), findsNothing);
    await tester.tap(find.text('确认导入'));
    await tester.pumpAndSettle();
    expect(backend.requests.map((r) => r.url.path), [
      '/api/customers/import/preview',
      '/api/customers/import',
    ]);
    final sent = requestJson(backend.requests.last)['rows'] as List;
    expect(sent.first['expectedCustomerId'], 42);
    expect(sent.first['expectedCustomerUpdatedAt'], '2026-12-01T00:00:00.123Z');
    expect(sent.first['customer'], isNot(contains('notes')));
    expect(find.text('样例客户4'), findsNothing);
    expect(find.text('库内备注'), findsNothing);
    expect(find.textContaining('已更新 2'), findsOneWidget);
  });

  testWidgets('预览提交FORBIDDEN清空草稿与匹配', (tester) async {
    for (final commit in [false, true]) {
      final session = admittedSession();
      final backend = MockBackend();
      backend.handler = (request) async => backend.requests.length == 1
          ? ok({
              'rows': [previewProjection(4)],
            })
          : apiFail('FORBIDDEN', '无权', status: 403);
      await pumpImport(tester, session, backend);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('排除第 5 行'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('预览'));
      await tester.pumpAndSettle();
      expect(find.text('库内备注'), findsOneWidget);
      await tester.tap(find.text(commit ? '确认导入' : '预览'));
      await tester.pumpAndSettle();
      expect(find.text('当前账号无权导入客户。'), findsOneWidget);
      expect(find.byType(AdminWorkArea), findsOneWidget);
      expect(find.byTooltip('恢复第 5 行'), findsNothing);
      for (final label in [
        'customers.xlsx',
        '库内备注',
        '预览',
        '确认导入',
        '样例客户4',
        '样例客户5',
      ]) {
        expect(find.text(label), findsNothing);
      }
      expect(session.reportAdmissionDeniedCalls, 0);
    }
  });

  testWidgets('管理端会话切换清空草稿与迟到结果', (tester) async {
    final initial = admittedSession();
    final first = MockBackend()
      ..handler = (_) async => ok({
        'rows': [previewProjection(4), previewProjection(5)],
      });
    await pumpImport(tester, initial, first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('预览'));
    await tester.pumpAndSettle();
    expect(find.text('库内备注'), findsNWidgets(2));
    initial.emit(
      admittedSession(position: AdminPosition.founder).snapshot.value,
    );
    await tester.pumpAndSettle();
    expect(find.text('库内备注'), findsNothing);
    expect(find.text('选择 Excel'), findsOneWidget);
    final selection = Completer<XFile?>();
    final session = admittedSession();
    await pumpImport(
      tester,
      session,
      MockBackend(),
      picker: () => selection.future,
    );
    session.emit(admittedSession(userId: 'new').snapshot.value);
    selection.complete(importFixture());
    await tester.pumpAndSettle();
    expect(find.text('customers.xlsx'), findsNothing);
    for (final commit in [false, true]) {
      final late = Completer<void>();
      final backend = MockBackend();
      backend.handler = (request) async {
        if (backend.requests.length == 2) await late.future;
        return request.url.path.endsWith('/preview')
            ? ok({
                'rows': [previewProjection(4)],
              })
            : ok({'created': 0, 'updated': 1, 'skipped': 0});
      };
      final actor = admittedSession();
      await pumpImport(tester, actor, backend);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('排除第 5 行'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('样例客户4'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField), '编辑客户');
      await tester.tap(find.text('预览'));
      await tester.pumpAndSettle();
      expect(find.text('库内备注'), findsOneWidget);
      await tester.tap(find.text(commit ? '确认导入' : '预览'));
      await tester.pump();
      expect(backend.requests, hasLength(2));
      actor.emit(
        commit
            ? AdminSessionSnapshot.signedOut
            : admittedSession(userId: 'other').snapshot.value,
      );
      late.complete();
      await tester.pumpAndSettle();
      expect(find.text('库内备注'), findsNothing);
      expect(find.text('编辑客户'), findsNothing);
      expect(find.byTooltip('恢复第 5 行'), findsNothing);
      expect(find.textContaining('已更新'), findsNothing);
      expect(find.text('customers.xlsx'), findsNothing);
      expect(
        find.byType(AdminWorkArea),
        commit ? findsNothing : findsOneWidget,
      );
    }
  });
}
