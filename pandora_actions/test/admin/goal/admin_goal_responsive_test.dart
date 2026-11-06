import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/pages/admin_goal_page.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';

import 'fake_goal_repository.dart';

const ValueKey<String> _configColumnKey = ValueKey<String>(
  'goal-config-column',
);
const ValueKey<String> _poolColumnKey = ValueKey<String>('goal-pool-column');

/// 目标页在窄窗口 / 文字放大下的响应式回归。
///
/// 容器尺寸取真实管理端外壳扣掉导航栏与工作区边距后的内容区：
/// 800×600、2 倍字号约 516×292；1600×900、100% 约 1284×678。
void main() {
  Future<void> pumpPage(
    WidgetTester tester, {
    required Size surface,
    required Size content,
    required double textScale,
  }) async {
    tester.view.physicalSize = surface;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
      ongoing: <AdminGoal>[
        fakeGoal('g1', text: '第一项目标原文'),
        fakeGoal('g2', text: '第二项目标原文'),
      ],
      configIds: const <String>['g1'],
    );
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
              child: AdminGoalPage(repository: repository),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('800×600、2 倍字号：两列上下排列且关键动作可滚动到达', (WidgetTester tester) async {
    await pumpPage(
      tester,
      surface: const Size(800, 600),
      content: const Size(516, 292),
      textScale: 2,
    );

    expect(tester.takeException(), isNull, reason: '放大文字不得出现布局溢出');
    expect(
      find.byKey(const ValueKey<String>('goal-layout-scroll')),
      findsOneWidget,
    );
    final Rect config = tester.getRect(find.byKey(_configColumnKey));
    final Rect pool = tester.getRect(find.byKey(_poolColumnKey));
    expect(config.width, moreOrLessEquals(pool.width, epsilon: 0.1));
    expect(
      config.bottom,
      lessThanOrEqualTo(pool.top),
      reason: '窄窗口下两栏必须上下排列，不能压成两个不可用窄列',
    );

    final Finder createGoal = find.text('新建目标');
    expect(createGoal, findsOneWidget);
    await tester.ensureVisible(createGoal);
    await tester.pumpAndSettle();
    expect(
      createGoal.hitTestable(),
      findsOneWidget,
      reason: '目标池动作必须能通过整页滚动到达',
    );
  });

  testWidgets('1600×900、100%：保持等高并排双列', (WidgetTester tester) async {
    await pumpPage(
      tester,
      surface: const Size(1600, 900),
      content: const Size(1284, 678),
      textScale: 1,
    );

    expect(tester.takeException(), isNull);
    expect(
      find.byKey(const ValueKey<String>('goal-layout-scroll')),
      findsNothing,
    );
    final Rect config = tester.getRect(find.byKey(_configColumnKey));
    final Rect pool = tester.getRect(find.byKey(_poolColumnKey));
    expect(config.top, moreOrLessEquals(pool.top, epsilon: 0.1));
    expect(config.height, moreOrLessEquals(pool.height, epsilon: 0.1));
    expect(config.right, lessThan(pool.left));
  });
}
