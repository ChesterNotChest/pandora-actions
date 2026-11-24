import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';

import 'organization_test_support.dart';

void main() {
  group('空成员与读取失败区分', () {
    testWidgets('空栈是成功结果不提供失败重试', (tester) async {
      await pumpOrganizationPage(
        tester,
        repository: BoardPlacementRepository(),
        initialTeamId: 't2',
      );
      expect(
        find.byKey(const ValueKey('org.drop.teamMember.t2')),
        findsOneWidget,
      );
      expect(find.text('暂无成员 · 拖入加入'), findsWidgets);
      expect(find.text('组织架构加载失败'), findsNothing);
    });
    testWidgets('读取失败可重试且不伪装空栈', (tester) async {
      final repository = BoardPlacementRepository()
        ..overviewError = AppFailure.network();
      await pumpOrganizationPage(tester, repository: repository);
      expect(find.text('组织架构加载失败'), findsOneWidget);
      expect(find.text('用户池'), findsNothing);
      repository.overviewError = null;
      await tester.tap(find.text('重新读取').first);
      await tester.pumpAndSettle();
      expect(find.text('用户池'), findsOneWidget);
    });
  });
}
