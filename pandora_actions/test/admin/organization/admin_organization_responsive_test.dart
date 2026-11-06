import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/organization/organization_models.dart';
import 'package:pandora_actions/admin/features/organization/widgets/organization_common.dart';
import 'package:pandora_actions/admin/pages/admin_organization_page.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';

import 'organization_test_support.dart';

/// 组织页在矮窗口 / 系统缩放 / 文字放大下的页面级回归。
///
/// 容器尺寸取真实管理端外壳扣掉导航栏与工作区边距后的内容区。
void main() {
  Future<void> pumpPage(
    WidgetTester tester, {
    required Size surface,
    required Size content,
    required double textScale,
    FakeOrganizationRepository? repository,
    String? initialTeamId,
  }) async {
    tester.view.physicalSize = surface;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        builder: (BuildContext context, Widget? child) {
          return MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child ?? const SizedBox.shrink(),
          );
        },
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: content.width,
              height: content.height,
              child: AdminOrganizationPage(
                repository: repository ?? adminRepository(),
                initialTeamId: initialTeamId,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('800×600、1.5 字号：身份与动作重排，整页滚动后详情动作可达', (
    WidgetTester tester,
  ) async {
    await pumpPage(
      tester,
      surface: const Size(800, 600),
      content: const Size(516, 335),
      textScale: 1.5,
    );

    expect(tester.takeException(), isNull, reason: '矮窗口不得出现布局溢出');
    expect(find.byKey(const Key('org.workspace.scroll')), findsOneWidget);
    expect(find.byKey(OrganizationKeys.scopeBar), findsOneWidget);
    expect(find.byKey(OrganizationKeys.treeList), findsOneWidget);

    final Finder addMember = find.byKey(OrganizationKeys.addDepartmentMember);
    expect(addMember, findsOneWidget);
    await tester.ensureVisible(addMember);
    await tester.pumpAndSettle();
    expect(
      addMember.hitTestable(),
      findsOneWidget,
      reason: '详情动作必须能通过滚动到达，而不是被面板裁掉',
    );
  });

  testWidgets('800×600、2 倍字号：空态也滚动而不是压扁溢出', (WidgetTester tester) async {
    await pumpPage(
      tester,
      surface: const Size(800, 600),
      content: const Size(516, 292),
      textScale: 2,
      repository: FakeOrganizationRepository(
        overview: overviewFixture(departments: const <OrgDepartment>[]),
      ),
    );

    expect(tester.takeException(), isNull, reason: '矮窗口空态不得溢出');
    expect(find.text('当前没有部门'), findsOneWidget);
    expect(find.byKey(const Key('org.state.scroll')), findsOneWidget);
    expect(find.byKey(OrganizationKeys.emptyCreateDepartment), findsOneWidget);
  });

  testWidgets('1600×900、100%：成员与团队完整可见，动作区固定在卡片底部', (
    WidgetTester tester,
  ) async {
    await pumpPage(
      tester,
      surface: const Size(1600, 900),
      content: const Size(1284, 678),
      textScale: 1,
    );

    expect(tester.takeException(), isNull);
    final Rect detail = tester.getRect(find.byKey(OrganizationKeys.detail));
    final Rect addMember = tester.getRect(
      find.byKey(OrganizationKeys.addDepartmentMember),
    );
    // 动作区只按自身内容占高，不能与滚动内容各分一半卡片高度。
    expect(
      detail.bottom - addMember.bottom,
      lessThanOrEqualTo(AppSpace.xl),
      reason: '详情动作区应贴近卡片底部，而不是悬在中间留下大块空白',
    );
    for (final String memberId in <String>[
      personDeptHead.id,
      personMember1.id,
      personMember2.id,
    ]) {
      expect(
        find
            .byKey(OrganizationKeys.departmentMemberRow(memberId))
            .hitTestable(),
        findsOneWidget,
        reason: '1600×900 下部门成员 $memberId 应直接可见',
      );
    }
  });

  testWidgets('1600×900、100%：团队详情成员完整可见，动作区贴近底部', (WidgetTester tester) async {
    await pumpPage(
      tester,
      surface: const Size(1600, 900),
      content: const Size(1284, 678),
      textScale: 1,
      initialTeamId: teamA.id,
    );

    expect(tester.takeException(), isNull);
    final Rect detail = tester.getRect(find.byKey(OrganizationKeys.detail));
    final Rect addMember = tester.getRect(
      find.byKey(OrganizationKeys.addMember),
    );
    expect(
      detail.bottom - addMember.bottom,
      lessThanOrEqualTo(AppSpace.xl),
      reason: '团队详情动作区应贴近卡片底部，而不是悬在中间',
    );
    for (final String memberId in <String>[
      personMember1.id,
      personMember2.id,
    ]) {
      expect(
        find.byKey(OrganizationKeys.memberRow(memberId)).hitTestable(),
        findsOneWidget,
        reason: '1600×900 下团队成员 $memberId 应直接可见',
      );
    }
  });

  testWidgets('1024×768：上下主从布局中详情动作与成员滚动可达', (WidgetTester tester) async {
    await pumpPage(
      tester,
      surface: const Size(1024, 768),
      content: const Size(728, 540),
      textScale: 1,
    );

    expect(tester.takeException(), isNull);
    final Finder addMember = find.byKey(OrganizationKeys.addDepartmentMember);
    expect(addMember.hitTestable(), findsOneWidget);
    final Finder member = find.byKey(
      OrganizationKeys.departmentMemberRow(personMember1.id),
    );
    await tester.ensureVisible(member);
    await tester.pumpAndSettle();
    expect(
      member.hitTestable(),
      findsOneWidget,
      reason: '1024×768 的详情内容必须能滚动到达，不能被动作区裁掉',
    );
  });

  testWidgets('800×600、100%：在组织树列表上滚动会带动整页到详情', (WidgetTester tester) async {
    await pumpPage(
      tester,
      surface: const Size(800, 600),
      content: const Size(536, 360),
      textScale: 1,
    );

    expect(tester.takeException(), isNull);
    expect(
      find.byKey(const Key('org.workspace.scroll')),
      findsOneWidget,
      reason: '固矮视口应使用整页滚动',
    );
    final Finder addMember = find.byKey(OrganizationKeys.addDepartmentMember);
    final Finder outerScrollable = find
        .descendant(
          of: find.byKey(const Key('org.workspace.scroll')),
          matching: find.byType(Scrollable),
        )
        .first;
    final ScrollableState outer = tester.state<ScrollableState>(
      outerScrollable,
    );
    final Rect treeList = tester.getRect(find.byKey(OrganizationKeys.treeList));
    expect(treeList.top, lessThan(360), reason: '测试起点必须落在可见树列表上');
    expect(addMember.hitTestable(), findsNothing, reason: '详情初始应在首屏之外');
    await tester.dragFrom(
      Offset(treeList.center.dx, treeList.top + 8),
      const Offset(0, -500),
    );
    await tester.pumpAndSettle();
    expect(
      outer.position.pixels,
      greaterThan(0),
      reason: '树列表区域上的拖动必须落到外层页面滚动',
    );
    final Finder member = find.byKey(
      OrganizationKeys.departmentMemberRow(personMember1.id),
    );
    await tester.ensureVisible(member);
    await tester.pumpAndSettle();
    expect(member.hitTestable(), findsOneWidget, reason: '详情成员应能在详情区内滚动到可读位置');
    await tester.scrollUntilVisible(
      addMember,
      300,
      scrollable: outerScrollable,
    );
    await tester.pumpAndSettle();
    expect(addMember.hitTestable(), findsOneWidget, reason: '继续外层滚动后详情动作必须可见');
  });

  testWidgets('1600×900、100%：仍为并排主从布局，不出现整页滚动', (WidgetTester tester) async {
    await pumpPage(
      tester,
      surface: const Size(1600, 900),
      content: const Size(1284, 678),
      textScale: 1,
    );

    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('org.workspace.scroll')), findsNothing);
    final Rect tree = tester.getRect(find.byKey(OrganizationKeys.tree));
    final Rect detail = tester.getRect(find.byKey(OrganizationKeys.detail));
    expect(tree.top, moreOrLessEquals(detail.top, epsilon: 0.1));
    expect(tree.right, lessThanOrEqualTo(detail.left));
  });
}
