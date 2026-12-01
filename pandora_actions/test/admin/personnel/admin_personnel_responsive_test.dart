import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/personnel/personnel_models.dart';
import 'package:pandora_actions/admin/pages/admin_personnel_page.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';

import 'support/fake_personnel_repository.dart';

/// 人员页在矮窗口 / 系统缩放 / 文字放大下的页面级回归。
///
/// 容器尺寸取真实管理端外壳扣掉导航栏与工作区边距后的内容区
/// （例如 960×540 视口约 644×292），因此断言的是页面自身约束。
void main() {
  Future<void> pumpPage(
    WidgetTester tester, {
    required Size surface,
    required Size content,
    required double textScale,
    required FakePersonnelRepository repository,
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
              child: AdminPersonnelPage(
                repository: repository,
                viewer: adminViewer,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('960×540、1.5 字号：整页可滚动，列表页脚与行内动作可达', (WidgetTester tester) async {
    final FakePersonnelRepository repository = FakePersonnelRepository(
      records: <Personnel>[
        for (int i = 1; i <= 5; i++)
          testPersonnel(id: 'u-$i', name: '成员$i', phone: '010-000$i'),
      ],
    );
    await pumpPage(
      tester,
      surface: const Size(960, 540),
      content: const Size(644, 292),
      textScale: 1.5,
      repository: repository,
    );

    expect(tester.takeException(), isNull, reason: '矮窗口不得出现布局溢出');
    expect(
      find.byKey(const Key('personnel-page-scroll')),
      findsOneWidget,
      reason: '页头与列表页脚无法同屏时必须启用整页滚动',
    );

    // 先让列表本体进入视口，再在列表内滚到末页页脚；两层滚动都必须可用。
    final Finder list = find.byType(ListView);
    await tester.ensureVisible(list);
    await tester.pumpAndSettle();
    final Finder footer = find.text('已到最后一页');
    for (int i = 0; i < 8 && footer.evaluate().isEmpty; i++) {
      await tester.drag(list, const Offset(0, -300));
      await tester.pumpAndSettle();
    }
    expect(footer, findsOneWidget);
    await tester.ensureVisible(footer);
    await tester.pumpAndSettle();
    expect(footer.hitTestable(), findsOneWidget, reason: '列表页脚可滚动到达');

    final Finder open = find.byKey(const Key('personnel-row-u-1'));
    await tester.ensureVisible(open);
    await tester.pumpAndSettle();
    expect(open.hitTestable(), findsOneWidget, reason: '行内查看动作可滚动到达');
  });

  testWidgets('800×600、2 倍字号：搜索与筛选重排，不横向溢出', (WidgetTester tester) async {
    await pumpPage(
      tester,
      surface: const Size(800, 600),
      content: const Size(516, 292),
      textScale: 2,
      repository: FakePersonnelRepository(
        records: <Personnel>[testPersonnel(id: 'u-1', name: '张三')],
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('personnel-search')), findsOneWidget);
    expect(find.byTooltip('筛选状态'), findsOneWidget);
    expect(find.byTooltip('搜索'), findsOneWidget);
    expect(find.text('清除筛选'), findsNothing);
  });

  testWidgets('1600×900、100%：保持参考工具栏与宽屏表格', (WidgetTester tester) async {
    await pumpPage(
      tester,
      surface: const Size(1600, 900),
      content: const Size(1284, 678),
      textScale: 1,
      repository: FakePersonnelRepository(
        records: <Personnel>[testPersonnel(id: 'u-1', name: '张三')],
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('personnel-page-scroll')), findsNothing);
    expect(find.text('姓名'), findsWidgets);
    expect(find.text('电话'), findsWidgets);
    expect(find.byKey(const Key('personnel-row-u-1')), findsOneWidget);
  });
}
