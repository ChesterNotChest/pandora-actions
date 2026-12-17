import 'dart:async';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/shell/admin_session.dart';
import 'package:pandora_actions/admin/shell/admin_work_area.dart';

import '../../api_admin/support/test_admin_api.dart';
import '../shell/support/admin_shell_test_support.dart';
import 'import_test_support.dart';

void main() {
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
