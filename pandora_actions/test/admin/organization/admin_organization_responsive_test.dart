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
