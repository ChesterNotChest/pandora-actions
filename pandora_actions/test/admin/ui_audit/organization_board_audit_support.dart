import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/organization/widgets/organization_common.dart';
import 'package:pandora_actions/admin/shell/admin_work_area.dart';

import 'web_ui_audit_support.dart';

/// 审计当前的结构树、负责人槽、成员栈和候选池，不再查找旧详情栏。
Future<void> auditOrganizationBoard(WidgetTester tester) async {
  final tree = tester.getRect(find.byKey(OrganizationKeys.tree));
  final work = tester.getRect(find.byType(AdminWorkArea));
  auditMeasure('org.tree', tree);
  expect(tree.height, greaterThanOrEqualTo(120));
  expect(tree.left, greaterThanOrEqualTo(work.left));
  expect(tree.right, lessThanOrEqualTo(work.right));
  final pool = find.byKey(const ValueKey('org.drop.pool.pool'));
  final treeWidget = find.byKey(OrganizationKeys.tree);
  if (pool.evaluate().isEmpty) {
    final vertical = find
        .descendant(
          of: treeWidget,
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is Scrollable &&
                widget.axisDirection == AxisDirection.down,
          ),
        )
        .first;
    final ScrollableState state = tester.state<ScrollableState>(vertical);
    state.position.jumpTo(state.position.maxScrollExtent);
    await tester.pumpAndSettle();
  }
  expect(pool, findsOneWidget);
  final poolRect = tester.getRect(pool);
  if (poolRect.left >= tree.right) {
    expect(poolRect.right, lessThanOrEqualTo(work.right));
    expect(poolRect.top, greaterThanOrEqualTo(tree.top));
    expect(poolRect.bottom, lessThanOrEqualTo(tree.bottom));
  } else {
    expect(poolRect.width, lessThanOrEqualTo(tree.width));
  }
  await revealAuditTeam(tester);
  for (final kind in ['teamLeader', 'teamMember']) {
    final slot = find.byKey(ValueKey('org.drop.$kind.t-long'));
    await tester.ensureVisible(slot);
    await tester.pumpAndSettle();
    final rect = tester.getRect(slot);
    expect(rect.left, greaterThanOrEqualTo(tree.left));
    expect(rect.right, lessThanOrEqualTo(tree.right));
    expect(rect.height, greaterThan(0));
  }
  final menu = find.descendant(
    of: find.byKey(const ValueKey('org.row.team.t-long')),
    matching: find.byType(PopupMenuButton<String>),
  );
  await Scrollable.ensureVisible(tester.element(menu), alignment: 0.5);
  await tester.pumpAndSettle();
  await tester.tap(menu);
  await tester.pumpAndSettle();
  for (final label in ['修改名称', '删除团队']) {
    final rect = tester.getRect(find.text(label));
    expect(rect.left, greaterThanOrEqualTo(0));
    expect(rect.right, lessThanOrEqualTo(work.right));
    expect(rect.bottom, lessThanOrEqualTo(work.bottom));
  }
  await tester.tapAt(const Offset(1, 1));
  await tester.pumpAndSettle();
  expect(drainLayoutExceptions(tester), isEmpty);
}

Future<void> revealAuditTeam(WidgetTester tester) async {
  final node = find.byKey(const ValueKey('org.toggle.team.t-long'));
  final treeWidget = find.byKey(OrganizationKeys.tree);
  for (var attempt = 0; attempt < 20 && node.evaluate().isEmpty; attempt++) {
    await tester.drag(treeWidget, const Offset(0, -80));
    await tester.pumpAndSettle();
  }
  await tester.ensureVisible(node);
  await tester.pumpAndSettle();
  if (find
      .byKey(const ValueKey('org.drop.teamLeader.t-long'))
      .evaluate()
      .isEmpty) {
    await tester.tap(node);
    await tester.pumpAndSettle();
  }
}
