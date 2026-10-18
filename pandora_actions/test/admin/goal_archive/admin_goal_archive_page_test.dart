import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/goal_archive/goal_archive_models.dart';
import 'package:pandora_actions/admin/features/goal_archive/goal_archive_repository.dart';
import 'package:pandora_actions/admin/features/goal_archive/goal_archive_texts.dart';
import 'package:pandora_actions/admin/features/goal_archive/goal_archive_view.dart';
import 'package:pandora_actions/admin/pages/admin_goal_archive_page.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import 'goal_archive_test_doubles.dart';

Widget harness({
  GoalArchiveRepository? repository,
  VoidCallback? onBack,
  int pageSize = 20,
  bool isVisible = true,
}) {
  return MaterialApp(
    theme: AppTheme.light(),
    home: AdminGoalArchivePage(
      repository: repository ?? const UnavailableGoalArchiveRepository(),
      onBack: onBack,
      pageSize: pageSize,
      isVisible: isVisible,
    ),
  );
}

/// 只读页面不得出现的写动作文字（「最近编辑」「已归档目标」这类数据/上下文标签不在其中）。
const List<String> _writeActionWords = <String>[
  '删除',
  '恢复为进行中',
  '移出',
  '上移',
  '下移',
  '编辑目标',
  '编辑原文',
];

void expectNoWriteAffordance(WidgetTester tester) {
  for (final Text text in tester.widgetList<Text>(find.byType(Text))) {
    final String data = text.data ?? '';
    expect(data.trim(), isNot('编辑'), reason: '归档页不应出现编辑动作文字');
    expect(data.trim(), isNot('归档'), reason: '归档页不应出现归档动作文字');
    for (final String word in _writeActionWords) {
      expect(data.contains(word), isFalse, reason: '归档页不应出现写操作文字「$word」：$data');
    }
  }
  // 只允许返回（导航）与重新读取（读取恢复）两类控件。
  for (final PaperButton button in tester.widgetList<PaperButton>(
    find.byType(PaperButton),
  )) {
    expect(
      <String>[GoalArchiveTexts.refreshLabel, '重新加载'],
      contains(button.label),
      reason: '只读页面不应出现其它动作按钮：${button.label}',
    );
  }
  for (final PaperIconButton button in tester.widgetList<PaperIconButton>(
    find.byType(PaperIconButton),
  )) {
    expect(button.glyph, PaperGlyph.back, reason: '只读页面只应有返回图标动作');
  }
}

void main() {
  group('归档页：已归档过滤、空态与真实失败', () {
    testWidgets('默认未连接后端：如实失败并提供重试，不显示空态与假数据', (WidgetTester tester) async {
      await tester.pumpWidget(harness());
      await tester.pumpAndSettle();

      expect(find.text(GoalArchiveTexts.errorTitle), findsOneWidget);
      expect(
        find.text(UnavailableGoalArchiveRepository.unavailableMessage),
        findsOneWidget,
      );
      expect(find.text(GoalArchiveTexts.emptyTitle), findsNothing);
      expect(find.byType(GoalArchiveRow), findsNothing);
      expect(find.text(GoalArchiveTexts.refreshLabel), findsOneWidget);
      expectNoWriteAffordance(tester);
    });

    testWidgets('只列已归档：进行中目标与模拟数据都不出现', (WidgetTester tester) async {
      final DateTime editedAt = DateTime(2026, 9, 1, 10, 30);
      final ScriptedGoalArchiveRepository repository =
          ScriptedGoalArchiveRepository(<GoalArchiveReadResult>[
            readPage(
              <GoalSummary>[
                archivedGoal(
                  'g-1',
                  text: '归档目标原文一',
                  creatorName: '张三',
                  lastEditedAt: editedAt,
                ),
                ongoingGoal('g-2', text: '进行中目标原文二'),
              ],
              hasMore: false,
              total: 1,
            ),
          ]);
      await tester.pumpWidget(harness(repository: repository));
      await tester.pumpAndSettle();

      expect(find.text('归档目标原文一'), findsOneWidget);
      expect(find.textContaining('进行中目标原文二'), findsNothing);
      expect(find.byType(GoalArchiveRow), findsOneWidget);
      expect(find.text('张三'), findsOneWidget);
      expect(find.text(AppDate.day(editedAt)), findsOneWidget);
      // 只读仍由页面行为与文案承担，不再常驻显示「只读」彩块。
      expect(find.text('只读'), findsNothing);
      expect(
        find.text(GoalArchiveTexts.countSummary(total: 1, loaded: 1)),
        findsOneWidget,
      );
      expect(repository.callCount, 1);
      expectNoWriteAffordance(tester);
    });

    testWidgets('窄工作区：同一行改为纵向堆叠且字段不隐藏', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(520, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final DateTime editedAt = DateTime(2026, 9, 1, 10, 30);
      final ScriptedGoalArchiveRepository repository =
          ScriptedGoalArchiveRepository(<GoalArchiveReadResult>[
            readPage(
              <GoalSummary>[
                archivedGoal(
                  'g-1',
                  text: '窄屏归档原文',
                  creatorName: '张三',
                  lastEditedAt: editedAt,
                ),
              ],
              hasMore: false,
              total: 1,
            ),
          ]);
      await tester.pumpWidget(harness(repository: repository));
      await tester.pumpAndSettle();

      expect(find.text('窄屏归档原文'), findsOneWidget);
      expect(find.text('创建者：张三'), findsOneWidget);
      expect(find.text('最近编辑：${AppDate.day(editedAt)}'), findsOneWidget);
      expect(
        find.text(GoalArchiveTexts.columnText),
        findsNothing,
        reason: '窄屏不显示列头，改为行内标注',
      );
      expectNoWriteAffordance(tester);
    });

    testWidgets('空列表：呈现空态，不填充进行中目标或占位条目', (WidgetTester tester) async {
      final ScriptedGoalArchiveRepository repository =
          ScriptedGoalArchiveRepository(<GoalArchiveReadResult>[
            readPage(const <GoalSummary>[], hasMore: false, total: 0),
          ]);
      await tester.pumpWidget(harness(repository: repository));
      await tester.pumpAndSettle();

      expect(find.text(GoalArchiveTexts.emptyTitle), findsOneWidget);
      expect(find.text(GoalArchiveTexts.emptyMessage), findsOneWidget);
      expect(find.byType(GoalArchiveRow), findsNothing);
      expectNoWriteAffordance(tester);
    });

    testWidgets('查询失败：显示失败说明，不显示过期或虚构数据', (WidgetTester tester) async {
      final ScriptedGoalArchiveRepository repository =
          ScriptedGoalArchiveRepository(<GoalArchiveReadResult>[
            readFailure(GoalArchiveFailureKind.server, message: '服务端返回失败'),
          ]);
      await tester.pumpWidget(harness(repository: repository));
      await tester.pumpAndSettle();

      expect(find.text(GoalArchiveTexts.errorTitle), findsOneWidget);
      expect(find.textContaining('服务端返回失败'), findsOneWidget);
      expect(find.byType(GoalArchiveRow), findsNothing);
      expect(find.text(GoalArchiveTexts.emptyTitle), findsNothing);
    });

    testWidgets('重试是真实交互：失败后点击重试可读到归档目标', (WidgetTester tester) async {
      final ScriptedGoalArchiveRepository repository =
          ScriptedGoalArchiveRepository(<GoalArchiveReadResult>[
            readFailure(GoalArchiveFailureKind.network, message: '网络不可达'),
            readPage(
              <GoalSummary>[archivedGoal('g-1', text: '归档原文')],
              hasMore: false,
              total: 1,
            ),
          ]);
      await tester.pumpWidget(harness(repository: repository));
      await tester.pumpAndSettle();
      expect(find.textContaining('网络不可达'), findsOneWidget);

      await tester.tap(find.text('重新读取'));
      await tester.pumpAndSettle();

      expect(repository.callCount, 2);
      expect(find.text('归档原文'), findsOneWidget);
      expect(find.text(GoalArchiveTexts.errorTitle), findsNothing);
    });
  });

  group('归档页：权限与准入分开呈现', () {
    testWidgets('只有查看放行：按查看准则读取，不要求增改权限', (WidgetTester tester) async {
      final ScriptedGoalArchiveRepository repository =
          ScriptedGoalArchiveRepository(<GoalArchiveReadResult>[
            readPage(
              <GoalSummary>[archivedGoal('g-1', text: '只读可得的归档原文')],
              hasMore: false,
              total: 1,
            ),
          ]);
      await tester.pumpWidget(harness(repository: repository));
      await tester.pumpAndSettle();

      expect(find.text('只读可得的归档原文'), findsOneWidget);
      expect(find.text(GoalArchiveTexts.deniedTitle), findsNothing);
      expectNoWriteAffordance(tester);
    });

    testWidgets('查看准则拒绝：提示没有目标查看权限，不返回数据', (WidgetTester tester) async {
      final ScriptedGoalArchiveRepository repository =
          ScriptedGoalArchiveRepository(<GoalArchiveReadResult>[
            readFailure(
              GoalArchiveFailureKind.goalViewDenied,
              message: '目标查看准则拒绝',
            ),
          ]);
      await tester.pumpWidget(harness(repository: repository));
      await tester.pumpAndSettle();

      expect(find.text(GoalArchiveTexts.deniedTitle), findsOneWidget);
      expect(find.text(GoalArchiveTexts.deniedMessage), findsOneWidget);
      expect(find.text(GoalArchiveTexts.admissionDeniedTitle), findsNothing);
      expect(find.byType(GoalArchiveRow), findsNothing);
    });

    testWidgets('管理端准入拒绝：与查看准则拒绝给出不同文案', (WidgetTester tester) async {
      final ScriptedGoalArchiveRepository repository =
          ScriptedGoalArchiveRepository(<GoalArchiveReadResult>[
            readFailure(
              GoalArchiveFailureKind.adminAdmissionDenied,
              message: '管理端准入拒绝',
            ),
          ]);
      await tester.pumpWidget(harness(repository: repository));
      await tester.pumpAndSettle();

      expect(find.text(GoalArchiveTexts.admissionDeniedTitle), findsOneWidget);
      expect(
        find.text(GoalArchiveTexts.admissionDeniedMessage),
        findsOneWidget,
      );
      expect(find.text(GoalArchiveTexts.deniedTitle), findsNothing);
      expect(find.byType(GoalArchiveRow), findsNothing);
    });

    testWidgets('凭据失效：提示重新登录，不显示数据', (WidgetTester tester) async {
      final ScriptedGoalArchiveRepository repository =
          ScriptedGoalArchiveRepository(<GoalArchiveReadResult>[
            readFailure(GoalArchiveFailureKind.unauthenticated),
          ]);
      await tester.pumpWidget(harness(repository: repository));
      await tester.pumpAndSettle();

      expect(find.text(GoalArchiveTexts.unauthenticatedTitle), findsOneWidget);
      expect(find.byType(GoalArchiveRow), findsNothing);
    });
  });

  group('归档页：只读与返回', () {
    testWidgets('只读页面不存在编辑、删除或恢复入口', (WidgetTester tester) async {
      final ScriptedGoalArchiveRepository repository =
          ScriptedGoalArchiveRepository(<GoalArchiveReadResult>[
            readPage(
              <GoalSummary>[
                archivedGoal('g-1', text: '归档原文一'),
                archivedGoal('g-2', text: '归档原文二'),
              ],
              hasMore: false,
              total: 2,
            ),
          ]);
      await tester.pumpWidget(harness(repository: repository, onBack: () {}));
      await tester.pumpAndSettle();

      expect(find.byType(GoalArchiveRow), findsNWidgets(2));
      expectNoWriteAffordance(tester);
    });

    testWidgets('返回目标管理：点击页眉返回调用注入的动作', (WidgetTester tester) async {
      int backCalls = 0;
      final ScriptedGoalArchiveRepository repository =
          ScriptedGoalArchiveRepository(<GoalArchiveReadResult>[
            readPage(
              <GoalSummary>[archivedGoal('g-1')],
              hasMore: false,
              total: 1,
            ),
          ]);
      await tester.pumpWidget(
        harness(repository: repository, onBack: () => backCalls += 1),
      );
      await tester.pumpAndSettle();

      expect(find.byType(PaperIconButton), findsOneWidget);
      await tester.tap(find.byType(PaperIconButton));
      await tester.pump();

      expect(backCalls, 1);
      expect(repository.callCount, 1, reason: '返回不得重新读取或重建数据');
    });

    testWidgets('未注入返回动作且栈不可回退时不显示死按钮', (WidgetTester tester) async {
      final ScriptedGoalArchiveRepository repository =
          ScriptedGoalArchiveRepository(<GoalArchiveReadResult>[
            readPage(
              <GoalSummary>[archivedGoal('g-1')],
              hasMore: false,
              total: 1,
            ),
          ]);
      await tester.pumpWidget(harness(repository: repository));
      await tester.pumpAndSettle();

      expect(find.byType(PaperIconButton), findsNothing);
    });
  });

  group('归档页：分页与可见性', () {
    testWidgets('末页显示明确结束判据，不呈现加载中', (WidgetTester tester) async {
      final ScriptedGoalArchiveRepository repository =
          ScriptedGoalArchiveRepository(<GoalArchiveReadResult>[
            readPage(
              <GoalSummary>[archivedGoal('g-1'), archivedGoal('g-2')],
              hasMore: false,
              total: 2,
            ),
          ]);
      await tester.pumpWidget(harness(repository: repository));
      await tester.pumpAndSettle();

      expect(find.text(GoalArchiveTexts.endLabel), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets('滚动到已加载末尾附近才请求下一页并追加', (WidgetTester tester) async {
      final ScriptedGoalArchiveRepository repository =
          ScriptedGoalArchiveRepository(<GoalArchiveReadResult>[
            readPage(
              List<GoalSummary>.generate(
                30,
                (int i) => archivedGoal('p1-$i', text: '归档条目 $i'),
              ),
              hasMore: true,
              total: 32,
            ),
            readPage(
              <GoalSummary>[archivedGoal('p2-0', text: '末页条目')],
              hasMore: false,
              total: 32,
            ),
          ]);
      await tester.pumpWidget(harness(repository: repository, pageSize: 30));
      await tester.pumpAndSettle();

      // 先确认前提：首屏内容确实超过「视口 + 预取距离」，否则"未滚动不预取"没有意义。
      final ScrollableState scrollable = tester.state<ScrollableState>(
        find.byType(Scrollable).first,
      );
      expect(
        scrollable.position.maxScrollExtent,
        greaterThan(400),
        reason: '首屏已加载内容明显超出视口，才谈得上"未接近末尾不预取"',
      );
      expect(repository.callCount, 1, reason: '首屏未滚动到需要更多数据的范围，不预取');
      expect(repository.lastQuery.offset, 0);

      // 拖到列表末尾（滚动被内容末端夹住，不依赖具体行高）：视口已覆盖已加载末尾，
      // 才按可见需求请求下一页。
      await tester.drag(find.byType(ListView), const Offset(0, -1200));
      await tester.pumpAndSettle();

      expect(repository.callCount, 2, reason: '滚动到已加载末尾后请求下一页');
      expect(repository.lastQuery.offset, 30);

      // 追加后仍在末尾：下一页条目与明确末页可见，且不再重复请求。
      await tester.drag(find.byType(ListView), const Offset(0, -400));
      await tester.pumpAndSettle();
      expect(repository.callCount, 2, reason: '已到末尾不再请求');
      expect(
        find.byKey(const ValueKey<String>('goal-archive-row-p2-0')),
        findsOneWidget,
      );
      expect(find.text(GoalArchiveTexts.endLabel), findsOneWidget);
    });

    testWidgets('追加失败：保留已加载内容、给出失败与重试，不显示为已到末尾', (WidgetTester tester) async {
      final ScriptedGoalArchiveRepository repository =
          ScriptedGoalArchiveRepository(<GoalArchiveReadResult>[
            readPage(
              List<GoalSummary>.generate(
                30,
                (int i) => archivedGoal('p1-$i', text: '归档条目 $i'),
              ),
              hasMore: true,
              total: 31,
            ),
            readFailure(GoalArchiveFailureKind.network, message: '网络不可达'),
            readPage(
              <GoalSummary>[archivedGoal('p2-0', text: '末页条目')],
              hasMore: false,
              total: 31,
            ),
          ]);
      await tester.pumpWidget(harness(repository: repository, pageSize: 30));
      await tester.pumpAndSettle();

      // 前提：首屏内容超过「视口 + 预取距离」，此时不应预取下一页。
      final ScrollableState scrollable = tester.state<ScrollableState>(
        find.byType(Scrollable).first,
      );
      expect(
        scrollable.position.maxScrollExtent,
        greaterThan(400),
        reason: '首屏已加载内容明显超出视口，才谈得上"未接近末尾不预取"',
      );
      expect(repository.callCount, 1, reason: '首屏未接近末尾，不预取下一页');

      // 拖到列表末尾触发下一页；该页读取失败。
      await tester.drag(find.byType(ListView), const Offset(0, -1200));
      await tester.pumpAndSettle();
      expect(repository.callCount, 2);

      // 失败后页脚变高（失败文字 + 重试按钮），再拖到底让重试入口进入视口。
      await tester.drag(find.byType(ListView), const Offset(0, -400));
      await tester.pumpAndSettle();
      expect(repository.callCount, 2, reason: '追加失败后不自动重复请求');

      expect(
        find.textContaining(GoalArchiveTexts.loadMoreFailedLabel),
        findsOneWidget,
      );
      expect(find.textContaining('网络不可达'), findsOneWidget);
      expect(find.text(GoalArchiveTexts.endLabel), findsNothing);

      await tester.tap(find.text('重新加载'));
      await tester.pumpAndSettle();
      expect(repository.callCount, 3);
      expect(find.text(GoalArchiveTexts.loadMoreFailedLabel), findsNothing);
      expect(
        find.byKey(const ValueKey<String>('goal-archive-row-p2-0')),
        findsOneWidget,
        reason: '重试后追加的下一页条目出现，已加载内容未被清空',
      );
    });

    testWidgets('页面不可见时不请求、不呈现加载态；切回可见后读取', (WidgetTester tester) async {
      final ScriptedGoalArchiveRepository repository =
          ScriptedGoalArchiveRepository(<GoalArchiveReadResult>[
            readPage(
              <GoalSummary>[archivedGoal('g-1', text: '归档原文')],
              hasMore: false,
              total: 1,
            ),
          ]);
      await tester.pumpWidget(
        harness(repository: repository, isVisible: false),
      );
      await tester.pumpAndSettle();

      expect(repository.callCount, 0);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.byType(GoalArchiveRow), findsNothing);

      await tester.pumpWidget(harness(repository: repository, isVisible: true));
      await tester.pumpAndSettle();

      expect(repository.callCount, 1);
      expect(find.text('归档原文'), findsOneWidget);
    });

    testWidgets('数据区重新读取入口真实生效且不产生写操作', (WidgetTester tester) async {
      final ScriptedGoalArchiveRepository repository =
          ScriptedGoalArchiveRepository(<GoalArchiveReadResult>[
            readPage(
              <GoalSummary>[archivedGoal('g-1', text: '第一次读取')],
              hasMore: false,
              total: 1,
            ),
            readPage(
              <GoalSummary>[archivedGoal('g-2', text: '第二次读取')],
              hasMore: false,
              total: 1,
            ),
          ]);
      await tester.pumpWidget(harness(repository: repository));
      await tester.pumpAndSettle();
      expect(find.text('第一次读取'), findsOneWidget);

      await tester.tap(find.text(GoalArchiveTexts.refreshLabel));
      await tester.pumpAndSettle();

      expect(repository.callCount, 2);
      expect(repository.lastQuery.offset, 0);
      expect(find.text('第二次读取'), findsOneWidget);
      expect(find.text('第一次读取'), findsNothing);
      expectNoWriteAffordance(tester);
    });

    testWidgets('刷新失败：旧归档行消失、如实报失败且不冒充空态，恢复读取可再取到数据', (
      WidgetTester tester,
    ) async {
      final ScriptedGoalArchiveRepository repository =
          ScriptedGoalArchiveRepository(<GoalArchiveReadResult>[
            readPage(
              <GoalSummary>[archivedGoal('g-1', text: '上次读取到的归档原文')],
              hasMore: false,
              total: 1,
            ),
            readFailure(GoalArchiveFailureKind.server, message: '服务端返回失败'),
            readPage(
              <GoalSummary>[archivedGoal('g-2', text: '重新读取到的归档原文')],
              hasMore: false,
              total: 1,
            ),
          ]);
      await tester.pumpWidget(harness(repository: repository));
      await tester.pumpAndSettle();
      expect(find.text('上次读取到的归档原文'), findsOneWidget);

      await tester.tap(find.text(GoalArchiveTexts.refreshLabel));
      await tester.pumpAndSettle();

      // 本页规格：查询失败 SHALL NOT 显示过期归档数据 → 旧行必须消失。
      expect(
        find.text('上次读取到的归档原文'),
        findsNothing,
        reason: '失败后不得继续展示上一次的归档结果',
      );
      expect(find.byType(GoalArchiveRow), findsNothing);
      // 必须可识别地反馈失败，而不是冒充空态。
      expect(find.text(GoalArchiveTexts.errorTitle), findsOneWidget);
      expect(find.textContaining('服务端返回失败'), findsOneWidget);
      expect(find.text(GoalArchiveTexts.emptyTitle), findsNothing);
      expect(find.text(GoalArchiveTexts.emptyMessage), findsNothing);

      // 恢复读取入口仍在，并可真的重新读到数据。
      expect(find.text(GoalArchiveTexts.refreshLabel), findsOneWidget);
      await tester.tap(find.text(GoalArchiveTexts.refreshLabel));
      await tester.pumpAndSettle();
      expect(repository.callCount, 3);
      expect(find.text('重新读取到的归档原文'), findsOneWidget);
      expect(find.text(GoalArchiveTexts.errorTitle), findsNothing);
      expectNoWriteAffordance(tester);
    });

    testWidgets('权限被拒同样不展示上一次结果，并保留重新读取入口', (WidgetTester tester) async {
      final ScriptedGoalArchiveRepository repository =
          ScriptedGoalArchiveRepository(<GoalArchiveReadResult>[
            readPage(
              <GoalSummary>[archivedGoal('g-1', text: '此前读到的归档原文')],
              hasMore: false,
              total: 1,
            ),
            readFailure(
              GoalArchiveFailureKind.goalViewDenied,
              message: '查看准则拒绝',
            ),
          ]);
      await tester.pumpWidget(harness(repository: repository));
      await tester.pumpAndSettle();
      expect(find.text('此前读到的归档原文'), findsOneWidget);

      await tester.tap(find.text(GoalArchiveTexts.refreshLabel));
      await tester.pumpAndSettle();

      expect(find.text('此前读到的归档原文'), findsNothing);
      expect(find.byType(GoalArchiveRow), findsNothing);
      expect(find.text(GoalArchiveTexts.deniedTitle), findsOneWidget);
      expect(find.text(GoalArchiveTexts.emptyTitle), findsNothing);
      expect(find.text(GoalArchiveTexts.refreshLabel), findsOneWidget);
      expectNoWriteAffordance(tester);
    });
  });
}
