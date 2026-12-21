import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/home/admin_home_models.dart';
import 'package:pandora_actions/admin/features/home/admin_home_repository.dart';
import 'package:pandora_actions/admin/shell/admin_session.dart';
import 'package:pandora_actions/core/ui/paper_button.dart';

import '../../api_admin/support/test_admin_api.dart';
import '../home/fake_admin_home_repository.dart';
import '../shell/support/admin_shell_test_support.dart';
import 'import_test_support.dart';

void main() {
  testWidgets('真实计数与零值', (tester) async {
    final repo = FakeAdminHomeRepository(
      activeHeadcount: 31,
      departmentCount: 0,
      teamCount: 17,
      goalCount: 23,
    );
    final backend = MockBackend();
    await pumpImport(tester, admittedSession(), backend, metrics: repo);
    await tester.pumpAndSettle();
    expect(repo.callCounts, {
      for (final id in HomeMetricId.countMetrics) id: 1,
    });
    for (final value in ['31', '0', '17', '23']) {
      expect(find.text(value), findsOneWidget);
    }
    expect(find.textContaining('更新时间'), findsOneWidget);
    expect(backend.requests, isEmpty);
  });
  testWidgets('刷新不影响导入', (tester) async {
    final repo = FakeAdminHomeRepository(teamCount: 77);
    final backend = MockBackend()
      ..handler = (_) async => ok({
        'rows': [previewProjection(4)],
      });
    await pumpImport(tester, admittedSession(), backend, metrics: repo);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('排除第 5 行'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('预览'));
    await tester.tap(find.text('预览'));
    await tester.pumpAndSettle();
    final gate = Completer<void>();
    repo.gates[HomeMetricId.teamCount] = gate;
    repo.teamCount = 78;
    await tester.ensureVisible(find.text('重新读取指标'));
    await tester.tap(find.text('重新读取指标'));
    await tester.pump();
    expect(find.text('刷新中…'), findsOneWidget);
    expect(find.text('77'), findsOneWidget);
    gate.complete();
    await tester.pumpAndSettle();
    expect(find.text('78'), findsOneWidget);
    expect(find.text('customers.xlsx'), findsOneWidget);
    expect(find.text('库内备注'), findsOneWidget);
    expect(find.byTooltip('恢复第 5 行'), findsOneWidget);
    expect(
      tester
          .widget<PaperButton>(find.widgetWithText(PaperButton, '确认导入'))
          .onPressed,
      isNotNull,
    );
    expect(backend.requests, hasLength(1));
    expect(repo.callCounts, {
      for (final id in HomeMetricId.countMetrics) id: 2,
    });
  });
  testWidgets('指标部分失败', (tester) async {
    final repo = FakeAdminHomeRepository(activeHeadcount: 51, teamCount: 73);
    repo.errors[HomeMetricId.teamCount] = const MetricDenied();
    await pumpImport(tester, admittedSession(), MockBackend(), metrics: repo);
    await tester.pumpAndSettle();
    expect(find.text('没有查看权限'), findsOneWidget);
    expect(find.text('51'), findsOneWidget);
    expect(find.text('部分指标暂不可用'), findsOneWidget);
    repo.errors.clear();
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect(find.text('73'), findsOneWidget);
    expect(repo.callCounts, {
      for (final id in HomeMetricId.countMetrics)
        id: id == HomeMetricId.teamCount ? 2 : 1,
    });
    for (final id in HomeMetricId.countMetrics) {
      repo.errors[id] = const BackendUnavailable();
    }
    await tester.tap(find.text('重新读取指标'));
    await tester.pumpAndSettle();
    expect(find.text('暂不可用'), findsNWidgets(4));
    expect(find.textContaining('更新时间'), findsNothing);
    expect(find.text('customers.xlsx'), findsOneWidget);
  });
  for (final commit in [false, true]) {
    testWidgets(commit ? '已准入会话的预览提交无权态' : '会话与导入拒绝', (tester) async {
      final session = admittedSession();
      final repo = FakeAdminHomeRepository(activeHeadcount: 81);
      final backend = MockBackend()
        ..handler = (r) async => commit && r.url.path.endsWith('/preview')
            ? ok({
                'rows': [previewProjection(4), previewProjection(5)],
              })
            : apiFail('FORBIDDEN', '无权', status: 403);
      await pumpImport(tester, session, backend, metrics: repo);
      await tester.pumpAndSettle();
      final gate = Completer<void>();
      repo.gates[HomeMetricId.teamCount] = gate;
      await tester.tap(find.text('重新读取指标'));
      await tester.pump();
      for (final label in ['预览', if (commit) '确认导入']) {
        await tester.ensureVisible(find.text(label));
        await tester.tap(find.text(label));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
      }
      gate.complete();
      await tester.pumpAndSettle();
      expect(find.text('当前账号无权导入客户。'), findsOneWidget);
      expect(find.text('81'), findsNothing);
      expect(find.text('团队数'), findsNothing);
      expect(find.text('customers.xlsx'), findsNothing);
      expect(repo.callCounts[HomeMetricId.teamCount], 2);
      expect(session.snapshot.value.isAdmitted, isTrue);
    });
  }
  testWidgets('管理端会话切换', (tester) async {
    final session = admittedSession();
    final repo = FakeAdminHomeRepository(activeHeadcount: 91);
    await pumpImport(tester, session, MockBackend(), metrics: repo);
    await tester.pumpAndSettle();
    final gate = Completer<void>();
    repo.gates[HomeMetricId.activeHeadcount] = gate;
    await tester.tap(find.text('重新读取指标'));
    await tester.pump();
    repo.gates.clear();
    repo.activeHeadcount = 92;
    session.emit(admittedSession(userId: 'other').snapshot.value);
    await tester.pump();
    gate.complete();
    await tester.pumpAndSettle();
    expect(find.text('customers.xlsx'), findsNothing);
    expect(find.text('91'), findsNothing);
    expect(find.text('92'), findsOneWidget);
    session.emit(AdminSessionSnapshot.signedOut);
    await tester.pumpAndSettle();
    expect(find.text('92'), findsNothing);
  });
}
