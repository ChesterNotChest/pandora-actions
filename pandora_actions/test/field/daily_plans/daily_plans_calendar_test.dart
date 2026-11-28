import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/home_palette.dart';
import 'package:pandora_actions/core/ui/paper_date_time_field.dart';
import 'package:pandora_actions/field/features/calendar/calendar_continuous_month_view.dart';
import 'package:pandora_actions/field/features/calendar/calendar_metrics.dart';
import 'package:pandora_actions/field/features/daily_plans/daily_plan_models.dart';

import 'page_support.dart';
import 'support.dart';

void main() {
  testWidgets('浮窗打开时刷新删除隐藏事项后不再显示旧条目', (tester) async {
    final repo = FakeDailyPlansRepository(
      plans: <DailyPlan>[
        testPlan(1, DateTime.utc(2026, 11, 5, 9)),
        testPlan(2, DateTime.utc(2026, 11, 5, 10)),
        testPlan(3, DateTime.utc(2026, 11, 5, 11)),
      ],
    );
    final controller = await pumpDailySection(tester, repository: repo);
    await tester.tap(
      find.byKey(DailyPlansKeys.hiddenHint(DateTime.utc(2026, 11, 5))),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(DailyPlansKeys.hiddenItem(3)), findsOneWidget);
    repo.plans.removeWhere((plan) => plan.id == 3);
    await controller.refresh();
    await tester.pumpAndSettle();
    expect(find.byKey(DailyPlansKeys.hiddenMenu), findsNothing);
    expect(find.byKey(DailyPlansKeys.hiddenItem(3)), findsNothing);
  });

  testWidgets('刷新使隐藏项直接可见时关闭旧浮窗', (tester) async {
    final repo = FakeDailyPlansRepository(
      plans: <DailyPlan>[
        testPlan(1, DateTime.utc(2026, 11, 5, 9)),
        testPlan(2, DateTime.utc(2026, 11, 5, 10)),
        testPlan(3, DateTime.utc(2026, 11, 5, 11)),
      ],
    );
    final controller = await pumpDailySection(tester, repository: repo);
    await tester.tap(
      find.byKey(DailyPlansKeys.hiddenHint(DateTime.utc(2026, 11, 5))),
    );
    await tester.pumpAndSettle();
    repo.plans.removeWhere((plan) => plan.id == 1);
    await controller.refresh();
    await tester.pumpAndSettle();
    expect(find.byKey(DailyPlansKeys.hiddenMenu), findsNothing);
    expect(find.byKey(DailyPlansKeys.bar(3)), findsOneWidget);
  });
  testWidgets('两条件直接显示且不出现+n', (WidgetTester tester) async {
    final repo = FakeDailyPlansRepository(
      plans: <DailyPlan>[
        testPlan(1, DateTime.utc(2026, 11, 5, 9), content: '第一条'),
        testPlan(2, DateTime.utc(2026, 11, 5, 10), content: '第二条'),
      ],
    );
    await pumpDailySection(tester, repository: repo);
    expect(find.byKey(DailyPlansKeys.bar(1)), findsOneWidget);
    expect(find.byKey(DailyPlansKeys.bar(2)), findsOneWidget);
    expect(find.text('+1'), findsNothing);
    expect(find.textContaining('09:00'), findsNothing);
    expect(find.textContaining('10:00'), findsNothing);
  });

  testWidgets('三条显示前两条与+1且浮窗只列隐藏条目', (WidgetTester tester) async {
    final repo = FakeDailyPlansRepository(
      plans: <DailyPlan>[
        testPlan(1, DateTime.utc(2026, 11, 5, 9), content: '第一条'),
        testPlan(2, DateTime.utc(2026, 11, 5, 10), content: '第二条'),
        testPlan(3, DateTime.utc(2026, 11, 5, 11), content: '第三条'),
      ],
    );
    await pumpDailySection(tester, repository: repo);
    expect(find.byKey(DailyPlansKeys.bar(1)), findsOneWidget);
    expect(find.byKey(DailyPlansKeys.bar(2)), findsOneWidget);
    expect(find.byKey(DailyPlansKeys.bar(3)), findsNothing);
    expect(find.text('+1'), findsOneWidget);

    await tester.tap(
      find.byKey(DailyPlansKeys.hiddenHint(DateTime.utc(2026, 11, 5))),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(DailyPlansKeys.hiddenMenu), findsOneWidget);
    expect(find.byKey(DailyPlansKeys.hiddenItem(3)), findsOneWidget);
    expect(find.byKey(DailyPlansKeys.hiddenItem(1)), findsNothing);
    expect(find.text('第三条'), findsOneWidget);
  });

  testWidgets('关闭浮窗不写入并保持月历位置', (WidgetTester tester) async {
    final repo = FakeDailyPlansRepository(
      plans: <DailyPlan>[
        testPlan(1, DateTime.utc(2026, 11, 5, 9), content: '第一条'),
        testPlan(2, DateTime.utc(2026, 11, 5, 10), content: '第二条'),
        testPlan(3, DateTime.utc(2026, 11, 5, 11), content: '第三条'),
      ],
    );
    await pumpDailySection(tester, repository: repo);
    final Finder calendar = find.byKey(DailyPlansKeys.calendar);
    final double before = tester.getTopLeft(calendar).dy;
    await tester.tap(
      find.byKey(DailyPlansKeys.hiddenHint(DateTime.utc(2026, 11, 5))),
    );
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(4, 4));
    await tester.pumpAndSettle();
    expect(find.byKey(DailyPlansKeys.hiddenMenu), findsNothing);
    expect(repo.creates, isEmpty);
    expect(tester.getTopLeft(calendar).dy, closeTo(before, 0.1));
  });

  testWidgets('加载中保留网格而不显示加载浮层', (WidgetTester tester) async {
    final loading = FakeDailyPlansRepository();
    final Completer<List<DailyPlan>> pending = Completer<List<DailyPlan>>();
    loading.onRead = (_, _) => pending.future;
    await pumpDailySection(tester, repository: loading);
    expect(find.byKey(DailyPlansKeys.status), findsNothing);
    expect(
      find.descendant(
        of: find.byKey(DailyPlansKeys.status),
        matching: find.textContaining('每日事项'),
      ),
      findsNothing,
    );
    expect(find.textContaining('任务'), findsNothing);
    expect(find.byKey(CalendarKeys.monthGrid), findsOneWidget);
    pending.complete(const <DailyPlan>[]);
    await tester.pumpAndSettle();
  });

  testWidgets('刷新中保留条目而不显示加载浮层', (WidgetTester tester) async {
    final repo = FakeDailyPlansRepository(
      plans: <DailyPlan>[
        testPlan(1, DateTime.utc(2026, 11, 5, 9), content: '已有事项'),
      ],
    );
    final controller = await pumpDailySection(tester, repository: repo);
    final Completer<List<DailyPlan>> pending = Completer<List<DailyPlan>>();
    repo.onRead = (_, _) => pending.future;
    final Future<void> refreshing = controller.refresh();
    await tester.pump();
    expect(find.byKey(DailyPlansKeys.status), findsNothing);
    expect(find.text('正在刷新本月每日事项…'), findsNothing);
    expect(find.textContaining('任务'), findsNothing);
    expect(find.byKey(CalendarKeys.monthGrid), findsOneWidget);
    pending.complete(<DailyPlan>[repo.plans.single]);
    await refreshing;
    await tester.pumpAndSettle();
  });

  testWidgets('无权限状态文案使用每日事项且不出现任务', (WidgetTester tester) async {
    final repo = FakeDailyPlansRepository()
      ..onRead = (_, _) => Future<List<DailyPlan>>.error(
        const DailyPlansFailure(DailyPlansFailureKind.denied, '没有权限查看或修改每日事项。'),
      );
    await pumpDailySection(tester, repository: repo);
    expect(find.byKey(DailyPlansKeys.status), findsOneWidget);
    expect(find.text('没有权限查看或修改每日事项。'), findsOneWidget);
    expect(find.textContaining('任务'), findsNothing);
    expect(find.text('重新读取'), findsOneWidget);
  });

  testWidgets('失败态显示每日事项文案和重试且不出现任务', (WidgetTester tester) async {
    final repo = FakeDailyPlansRepository()
      ..onRead = (_, _) => Future<List<DailyPlan>>.error(
        const DailyPlansFailure(
          DailyPlansFailureKind.network,
          '网络不可用，请检查连接后重试。',
        ),
      );
    await pumpDailySection(tester, repository: repo);
    expect(find.byKey(DailyPlansKeys.status), findsOneWidget);
    expect(find.text('每日事项：网络不可用，请检查连接后重试。'), findsOneWidget);
    expect(find.textContaining('任务'), findsNothing);
    expect(find.text('重新读取'), findsOneWidget);
  });

  testWidgets('刷新失败保留旧条目并显示每日事项失败说明', (WidgetTester tester) async {
    final repo = FakeDailyPlansRepository(
      plans: <DailyPlan>[
        testPlan(1, DateTime.utc(2026, 11, 5, 9), content: '保留的条目'),
      ],
    );
    final controller = await pumpDailySection(tester, repository: repo);
    expect(find.byKey(DailyPlansKeys.bar(1)), findsOneWidget);
    repo.onRead = (_, _) => Future<List<DailyPlan>>.error(
      const DailyPlansFailure(DailyPlansFailureKind.network, '网络不可用，请检查连接后重试。'),
    );
    await controller.refresh();
    await tester.pumpAndSettle();
    expect(find.byKey(DailyPlansKeys.bar(1)), findsOneWidget);
    expect(find.textContaining('本次刷新失败'), findsOneWidget);
    expect(find.textContaining('任务'), findsNothing);
    expect(find.textContaining('每日事项'), findsWidgets);
    expect(find.text('重试'), findsOneWidget);
    await tester.tap(find.byKey(DailyPlansKeys.bar(1)));
    await tester.pumpAndSettle();
    expect(find.byKey(DailyPlansKeys.editor), findsOneWidget);
    expect(find.text('保留的条目'), findsWidgets);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    final readsBeforeRetry = repo.reads.length;
    repo.onRead = null;
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect(repo.reads.length, greaterThan(readsBeforeRetry));
    expect(find.textContaining('本次刷新失败'), findsNothing);
    expect(find.byKey(DailyPlansKeys.bar(1)), findsOneWidget);
  });

  testWidgets('空结果是真实空态且不显示重试', (WidgetTester tester) async {
    await pumpDailySection(tester, repository: FakeDailyPlansRepository());
    expect(find.textContaining('本月还没有每日事项'), findsNothing);
    expect(find.byKey(DailyPlansKeys.calendar), findsOneWidget);
    expect(find.byKey(DailyPlansKeys.addButton), findsOneWidget);
    expect(find.text('重新读取'), findsNothing);
  });

  testWidgets('初始为业务当前月并真实手势上下滚动跨月', (WidgetTester tester) async {
    final controller = await pumpDailySection(
      tester,
      repository: FakeDailyPlansRepository(),
    );
    expect(controller.today, DateTime.utc(2026, 11, 5));
    expect(
      tester.widget<Text>(find.byKey(DailyPlansKeys.monthLabel)).data,
      '2026.11',
    );
    final String before = tester
        .widget<Text>(find.byKey(DailyPlansKeys.monthLabel))
        .data!;
    final Finder calendar = find.byType(CalendarContinuousMonthView);
    for (int i = 0; i < 8; i++) {
      if (tester.widget<Text>(find.byKey(DailyPlansKeys.monthLabel)).data !=
          before) {
        break;
      }
      await tester.drag(calendar, const Offset(0, -450));
      await tester.pumpAndSettle();
    }
    expect(
      tester.widget<Text>(find.byKey(DailyPlansKeys.monthLabel)).data,
      isNot(before),
    );
  });

  testWidgets('五条同刻显示+3且不出现任务状态或负责人', (WidgetTester tester) async {
    final repo = FakeDailyPlansRepository(
      plans: <DailyPlan>[
        for (int i = 1; i <= 5; i++)
          testPlan(i, DateTime.utc(2026, 11, 5, 9), content: '事项$i'),
      ],
    );
    await pumpDailySection(tester, repository: repo);
    expect(find.byKey(DailyPlansKeys.bar(1)), findsOneWidget);
    expect(find.byKey(DailyPlansKeys.bar(2)), findsOneWidget);
    for (int i = 3; i <= 5; i++) {
      expect(find.byKey(DailyPlansKeys.bar(i)), findsNothing);
    }
    expect(find.text('+3'), findsOneWidget);
    expect(find.textContaining('任务'), findsNothing);
    expect(find.textContaining('负责人'), findsNothing);
    expect(find.byTooltip('新建任务'), findsNothing);

    await tester.tap(
      find.byKey(DailyPlansKeys.hiddenHint(DateTime.utc(2026, 11, 5))),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(DailyPlansKeys.hiddenMenu), findsOneWidget);
    for (int i = 3; i <= 5; i++) {
      expect(find.byKey(DailyPlansKeys.hiddenItem(i)), findsOneWidget);
    }
    expect(find.byKey(DailyPlansKeys.hiddenItem(1)), findsNothing);
  });

  testWidgets('点击浮窗隐藏条目打开编辑并保留正文', (WidgetTester tester) async {
    final repo = FakeDailyPlansRepository(
      plans: <DailyPlan>[
        testPlan(1, DateTime.utc(2026, 11, 5, 9), content: '第一条'),
        testPlan(2, DateTime.utc(2026, 11, 5, 10), content: '第二条'),
        testPlan(3, DateTime.utc(2026, 11, 5, 11), content: '第三条'),
      ],
    );
    await pumpDailySection(tester, repository: repo);
    await tester.tap(
      find.byKey(DailyPlansKeys.hiddenHint(DateTime.utc(2026, 11, 5))),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(DailyPlansKeys.hiddenItem(3)));
    await tester.pumpAndSettle();
    expect(find.byKey(DailyPlansKeys.editor), findsOneWidget);
    final EditableText field = tester.widget<EditableText>(
      find.descendant(
        of: find.byKey(DailyPlansKeys.editorContent),
        matching: find.byType(EditableText),
      ),
    );
    expect(field.controller.text, '第三条');
  });

  testWidgets('系统返回只关闭浮窗不离开首页', (WidgetTester tester) async {
    final repo = FakeDailyPlansRepository(
      plans: <DailyPlan>[
        testPlan(1, DateTime.utc(2026, 11, 5, 9), content: '第一条'),
        testPlan(2, DateTime.utc(2026, 11, 5, 10), content: '第二条'),
        testPlan(3, DateTime.utc(2026, 11, 5, 11), content: '第三条'),
      ],
    );
    await pumpDailySection(tester, repository: repo);
    await tester.tap(
      find.byKey(DailyPlansKeys.hiddenHint(DateTime.utc(2026, 11, 5))),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(DailyPlansKeys.hiddenMenu), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(DailyPlansKeys.hiddenMenu), findsNothing);
    expect(find.byKey(DailyPlansKeys.calendar), findsOneWidget);
    expect(find.text('每日事项'), findsOneWidget);
  });

  testWidgets('滚动月历关闭浮窗', (WidgetTester tester) async {
    final repo = FakeDailyPlansRepository(
      plans: <DailyPlan>[
        testPlan(1, DateTime.utc(2026, 11, 5, 9), content: '第一条'),
        testPlan(2, DateTime.utc(2026, 11, 5, 10), content: '第二条'),
        testPlan(3, DateTime.utc(2026, 11, 5, 11), content: '第三条'),
      ],
    );
    await pumpDailySection(tester, repository: repo);
    await tester.tap(
      find.byKey(DailyPlansKeys.hiddenHint(DateTime.utc(2026, 11, 5))),
    );
    await tester.pumpAndSettle();
    final Finder calendar = find.byType(CalendarContinuousMonthView);
    final Offset top = tester.getTopLeft(calendar);
    await tester.dragFrom(top + const Offset(180, 40), const Offset(0, -220));
    await tester.pumpAndSettle();
    expect(find.byKey(DailyPlansKeys.hiddenMenu), findsNothing);
    expect(find.byKey(DailyPlansKeys.calendar), findsOneWidget);
  });

  testWidgets('跨业务日午夜定时同步today且滚到他月新建使用业务当天', (WidgetTester tester) async {
    DateTime now = DateTime.utc(2026, 11, 5, 2);
    final controller = await pumpDailySection(
      tester,
      repository: FakeDailyPlansRepository(),
      now: () => now,
    );
    expect(controller.today, DateTime.utc(2026, 11, 5));
    now = DateTime.utc(2026, 11, 6, 2);
    await tester.pump(const Duration(hours: 14, minutes: 1));
    expect(controller.today, DateTime.utc(2026, 11, 6));

    final String before = tester
        .widget<Text>(find.byKey(DailyPlansKeys.monthLabel))
        .data!;
    final Finder calendar = find.byType(CalendarContinuousMonthView);
    for (int i = 0; i < 8; i++) {
      if (tester.widget<Text>(find.byKey(DailyPlansKeys.monthLabel)).data !=
          before) {
        break;
      }
      await tester.drag(calendar, const Offset(0, -450));
      await tester.pumpAndSettle();
    }
    expect(
      tester.widget<Text>(find.byKey(DailyPlansKeys.monthLabel)).data,
      isNot(before),
    );

    await tester.tap(find.byKey(DailyPlansKeys.addButton));
    await tester.pumpAndSettle();
    final PaperDateTimeField field = tester.widget<PaperDateTimeField>(
      find.byKey(DailyPlansKeys.editorDate),
    );
    expect(field.dateTime, DateTime.utc(2026, 11, 6));
  });

  testWidgets('恢复前台同步业务当天标识', (WidgetTester tester) async {
    DateTime now = DateTime.utc(2026, 11, 5, 2);
    final controller = await pumpDailySection(
      tester,
      repository: FakeDailyPlansRepository(),
      now: () => now,
    );
    expect(controller.today, DateTime.utc(2026, 11, 5));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    now = DateTime.utc(2026, 11, 6, 2);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(controller.today, DateTime.utc(2026, 11, 6));
  });

  testWidgets('当前月不呈现回到本月也不保留占位或置灰控件', (WidgetTester tester) async {
    await pumpDailySection(tester);

    expect(
      tester.widget<Text>(find.byKey(DailyPlansKeys.monthLabel)).data,
      '2026.11',
    );
    expect(find.byKey(DailyPlansKeys.backToCurrentMonth), findsNothing);
    expect(find.text('回到本月'), findsNothing);
    final SemanticsHandle semantics = tester.ensureSemantics();
    expect(find.bySemanticsLabel('回到本月'), findsNothing);
    semantics.dispose();

    // 当前月也不为动作保留占位：页头仍由标题、月份与新建入口组成。
    expect(find.byKey(DailyPlansKeys.header), findsOneWidget);
    expect(find.byKey(DailyPlansKeys.addButton), findsOneWidget);
    expect(tester.getSize(find.byKey(DailyPlansKeys.header)).height, 112);
  });

  testWidgets('非当前月显示回到本月图标与底部小字且具有无障碍名称', (WidgetTester tester) async {
    await pumpDailySection(tester);
    await scrollDailyPlansToAdjacentMonth(tester);

    final Finder back = find.byKey(DailyPlansKeys.backToCurrentMonth);
    expect(back, findsOneWidget);
    final Finder label = find.descendant(of: back, matching: find.text('回到本月'));
    expect(label, findsOneWidget);
    final Text text = tester.widget<Text>(label);
    expect(text.maxLines, 1);
    expect(text.softWrap, isFalse);
    expect(
      tester.renderObject<RenderParagraph>(label).didExceedMaxLines,
      isFalse,
    );
    expect(text.style?.color, HomePalette.of(tester.element(back)).ink);
    expect(find.byTooltip('回到本月'), findsOneWidget);
    expect(find.widgetWithText(TextButton, '回到本月'), findsNothing);
    final SemanticsHandle semantics = tester.ensureSemantics();
    expect(find.bySemanticsLabel('回到本月'), findsOneWidget);
    semantics.dispose();

    // 图标与小字共用一个至少 48 逻辑像素的命中范围。
    expect(tester.getSize(back).height, 48);
    expect(tester.getSize(back).width, greaterThanOrEqualTo(48));
    expect(tester.takeException(), isNull);
  });

  testWidgets('点击回到本月回到业务当前月并定位今天且保留已有事项', (WidgetTester tester) async {
    final FakeDailyPlansRepository repo = FakeDailyPlansRepository(
      plans: <DailyPlan>[
        testPlan(1, DateTime.utc(2026, 11, 5, 9), content: '回到本月后仍在'),
      ],
    );
    await pumpDailySection(tester, repository: repo);
    await scrollDailyPlansToAdjacentMonth(tester);
    expect(find.byKey(DailyPlansKeys.backToCurrentMonth), findsOneWidget);

    await tester.tap(find.byKey(DailyPlansKeys.backToCurrentMonth));
    await tester.pumpAndSettle();

    expect(
      tester.widget<Text>(find.byKey(DailyPlansKeys.monthLabel)).data,
      '2026.11',
    );
    expect(find.byKey(DailyPlansKeys.backToCurrentMonth), findsNothing);
    expect(find.byKey(DailyPlansKeys.bar(1)), findsOneWidget);
    final Finder todayTarget = find.byKey(
      DailyPlansKeys.dayTarget(DateTime.utc(2026, 11, 5)),
    );
    expect(todayTarget, findsOneWidget);
    final Rect calendar = tester.getRect(find.byKey(DailyPlansKeys.calendar));
    expect(calendar.contains(tester.getCenter(todayTarget)), isTrue);

    // 编辑入口仍可用。
    await tester.tap(find.byKey(DailyPlansKeys.addButton));
    await tester.pumpAndSettle();
    expect(find.byKey(DailyPlansKeys.editor), findsOneWidget);
  });

  testWidgets('新建动作显示底部新建小字且不增高卡头', (WidgetTester tester) async {
    await pumpDailySection(tester);

    final Finder add = find.byKey(DailyPlansKeys.addButton);
    expect(add, findsOneWidget);
    final Finder label = find.descendant(of: add, matching: find.text('新建'));
    expect(label, findsOneWidget);
    final Text text = tester.widget<Text>(label);
    expect(text.maxLines, 1);
    expect(text.softWrap, isFalse);
    expect(text.style?.color, HomePalette.of(tester.element(add)).ink);
    expect(find.byTooltip('新建每日事项'), findsOneWidget);
    final SemanticsHandle semantics = tester.ensureSemantics();
    expect(find.bySemanticsLabel('新建每日事项'), findsOneWidget);
    semantics.dispose();

    // 小字不增加卡头高度，且与加号共用 48×48 命中范围。
    expect(tester.getSize(find.byKey(DailyPlansKeys.header)).height, 112);
    expect(tester.getSize(add), const Size(48, 48));
    expect(tester.getRect(add).contains(tester.getCenter(label)), isTrue);

    await tester.tap(add);
    await tester.pumpAndSettle();
    expect(find.byKey(DailyPlansKeys.editor), findsOneWidget);
  });
}
