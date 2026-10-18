import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/home/admin_home_models.dart';
import 'package:pandora_actions/admin/pages/admin_home_page.dart';
import 'package:pandora_actions/admin/shell/admin_routes.dart';

import '../home/fake_admin_home_repository.dart';
import 'web_ui_audit_support.dart';

/// 首页刷新回归：指标卡在 IntrinsicHeight 内保持等高时，刷新反馈不能使用
/// 不支持 intrinsic 尺寸的 LayoutBuilder；同时刷新中必须保留旧值。
void main() {
  testWidgets('刷新中保留旧值、显示刷新反馈且等高布局不崩溃', (WidgetTester tester) async {
    final FakeAdminHomeRepository repository = FakeAdminHomeRepository(
      activeHeadcount: 1,
      departmentCount: 2,
      teamCount: 3,
      goalCount: 4,
    );
    await pumpAuditPage(
      tester,
      viewport: const Size(1024, 768),
      location: AdminRoutes.home,
      page: AdminHomePage(
        repository: repository,
        clock: () => DateTime.utc(2026, 9, 1, 3),
      ),
    );
    expect(drainLayoutExceptions(tester), isEmpty);

    repository.teamCount = 30;
    final Completer<void> gate = Completer<void>();
    repository.gates[HomeMetricId.teamCount] = gate;

    await tester.tap(find.text('重新读取指标'));
    for (int frame = 0; frame < 8; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
    }

    // 刷新中：旧值仍在，刷新反馈四个计数卡都可见，且没有布局异常。
    expect(find.text('3'), findsOneWidget, reason: '刷新不遮旧值');
    expect(find.text('30'), findsNothing);
    expect(
      find.text('正在重新读取…'),
      findsNWidgets(HomeMetricId.countMetrics.length),
      reason: '四个计数卡都要有可见刷新反馈',
    );
    expect(find.byType(CircularProgressIndicator), findsWidgets);
    expect(
      drainLayoutExceptions(tester),
      isEmpty,
      reason: '刷新中不得因 intrinsic 布局崩溃',
    );

    gate.complete();
    for (int frame = 0; frame < 8; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(find.text('30'), findsOneWidget);
    expect(find.text('3'), findsNothing);
    expect(find.text('正在重新读取…'), findsNothing);
    expect(drainLayoutExceptions(tester), isEmpty);
  });
}
