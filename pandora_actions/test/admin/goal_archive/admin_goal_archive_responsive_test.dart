import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/goal_archive/goal_archive_models.dart';
import 'package:pandora_actions/admin/features/goal_archive/goal_archive_repository.dart';
import 'package:pandora_actions/admin/pages/admin_goal_archive_page.dart';
import 'package:pandora_actions/admin/shell/admin_work_area.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';

import 'goal_archive_test_doubles.dart';

/// 归档页在窄窗口 / 文字放大下的页面级回归。
///
/// 容器尺寸取真实管理端外壳扣掉导航栏与工作区边距后的内容区；
/// 用 [AdminWorkAreaScope] 模拟外壳已提供工作区边界（页面不加独立页眉）。
void main() {
  Future<void> pumpPage(
    WidgetTester tester, {
    required Size surface,
    required Size content,
    required double textScale,
    required GoalArchiveRepository repository,
  }) async {
    tester.view.physicalSize = surface;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final GlobalKey boundsKey = GlobalKey();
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
              child: AdminWorkAreaScope(
                boundsKey: boundsKey,
                child: AdminGoalArchivePage(
                  repository: repository,
                  onBack: () {},
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  GoalArchiveRepository populatedRepository() {
    return ScriptedGoalArchiveRepository(<GoalArchiveReadResult>[
      readPage(
        <GoalSummary>[
          archivedGoal('a-1', text: '跨境履约时效优化并完成全链路可视化', creatorName: '诸葛云帆'),
          archivedGoal('a-2', text: '建立月度经营复盘机制'),
        ],
        hasMore: false,
        total: 2,
      ),
    ]);
  }

  testWidgets('800×600、2 倍字号：行内字段纵向排列，刷新入口可达', (WidgetTester tester) async {
    await pumpPage(
      tester,
      surface: const Size(800, 600),
      content: const Size(516, 292),
      textScale: 2,
      repository: populatedRepository(),
    );

    expect(tester.takeException(), isNull, reason: '放大文字不得出现布局溢出');
    expect(find.text('创建者：诸葛云帆'), findsOneWidget);
    expect(find.text('创建者'), findsNothing, reason: '窄布局不显示列头');

    final Finder refresh = find.text('重新读取');
    expect(refresh, findsOneWidget);
    expect(refresh.hitTestable(), findsOneWidget);
  });

  testWidgets('800×600、2 倍字号：失败态可滚动，恢复入口可达', (WidgetTester tester) async {
    await pumpPage(
      tester,
      surface: const Size(800, 600),
      content: const Size(516, 292),
      textScale: 2,
      repository: ScriptedGoalArchiveRepository(<GoalArchiveReadResult>[
        readFailure(
          GoalArchiveFailureKind.server,
          message: '服务端暂时不可用，请稍后重新读取归档目标。',
        ),
      ]),
    );

    expect(tester.takeException(), isNull, reason: '矮窗口失败态不得溢出');
    expect(find.byKey(const Key('archive-state-scroll')), findsOneWidget);
    final Finder refresh = find.text('重新读取');
    expect(refresh, findsOneWidget);
    await tester.ensureVisible(refresh);
    await tester.pumpAndSettle();
    expect(refresh.hitTestable(), findsOneWidget);
  });

  testWidgets('1600×900、100%：保持宽屏列头与右侧刷新入口', (WidgetTester tester) async {
    await pumpPage(
      tester,
      surface: const Size(1600, 900),
      content: const Size(1284, 678),
      textScale: 1,
      repository: populatedRepository(),
    );

    expect(tester.takeException(), isNull);
    expect(find.text('创建者'), findsOneWidget);
    expect(find.text('创建者：诸葛云帆'), findsNothing);
    final Finder refresh = find.text('重新读取');
    expect(refresh.hitTestable(), findsOneWidget);
  });
}
