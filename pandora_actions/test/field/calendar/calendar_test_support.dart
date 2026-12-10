/// 测试替身与夹具 —— **仅测试使用**，不是生产回退路径。
///
/// 生产默认实现是 `UnavailableCalendarRepository`（任何读取都真实失败）；
/// 这里的替身只在测试里注入，用来断言页面/控制器在真实数据下的行为。
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/calendar/calendar_clock.dart';
import 'package:pandora_actions/field/features/calendar/calendar_layout.dart';
import 'package:pandora_actions/field/features/calendar/calendar_models.dart';
import 'package:pandora_actions/field/features/calendar/calendar_repository.dart';
import 'package:pandora_actions/field/features/holiday/holiday_store.dart';
import 'package:pandora_actions/field/navigation/field_branch.dart';
import 'package:pandora_actions/field/navigation/field_page_actions.dart';
import 'package:pandora_actions/field/navigation/field_page_dependencies.dart';
import 'package:pandora_actions/field/navigation/field_page_visibility.dart';
import 'package:pandora_actions/field/navigation/journal_face.dart';
import 'package:pandora_actions/field/pages/field_calendar_page.dart';

/// 测试默认的业务「今天」：2026-09-15（周二）。
final DateTime defaultBusinessToday = DateTime.utc(2026, 9, 15);

/// 业务时钟替身：把「今天」固定到给定日期（东八区口径）。
CalendarClock fixedClock(DateTime businessDay) => CalendarClock(
  now: () => DateTime.utc(
    businessDay.year,
    businessDay.month,
    businessDay.day,
    4, // UTC 04:00 = 东八区当天 12:00
  ),
);

/// 构造一条任务。
CalendarTask calendarTask(
  String id,
  String title,
  DateTime start, {
  DateTime? end,
  TaskStatus? status,
  String? rawStatus,
  DateTime? createdAt,
  String? creatorId,
  String? creatorName,
  List<String> assigneeNames = const <String>[],
  String? tagColorHex,
}) => CalendarTask(
  id: id,
  title: title,
  start: start,
  end: end ?? start,
  status: status,
  rawStatus: rawStatus,
  createdAt: createdAt,
  creatorId: creatorId,
  creatorName: creatorName,
  assigneeNames: assigneeNames,
  tagColorHex: tagColorHex,
);

/// 按日期范围返回预置任务的测试替身。
///
/// 排序与过滤口径与页面契约一致（先按范围过滤，再按 `backend--task` 口径排序），
/// 分页遵守 `offset/limit` 并显式给出 `hasMore`（末页为 `false`）。
class FakeCalendarRepository implements FieldCalendarRepository {
  FakeCalendarRepository([List<CalendarTask> tasks = const <CalendarTask>[]])
    : tasks = List<CalendarTask>.of(tasks);

  List<CalendarTask> tasks;

  /// 每一次读取的查询条件（按调用顺序）。
  final List<CalendarQuery> queries = <CalendarQuery>[];

  /// 非 null 时读取抛出该异常。
  Object? failure;

  /// 非 null 时读取挂起，直到测试完成它（用于断言加载态与过期响应）。
  Completer<void>? gate;

  int get calls => queries.length;

  CalendarQuery get lastQuery => queries.last;

  @override
  Future<CalendarTaskPage> readTasks(
    CalendarQuery query, {
    bool conditional = false,
  }) async {
    queries.add(query);
    final Completer<void>? pending = gate;
    if (pending != null) await pending.future;
    final Object? error = failure;
    if (error != null) throw error;
    final List<CalendarTask> matching = CalendarTaskLayout.tasksInRange(
      tasks,
      query.start,
      query.end,
    );
    final List<CalendarTask> slice = matching
        .skip(query.offset)
        .take(query.limit)
        .toList(growable: false);
    return CalendarTaskPage(
      tasks: slice,
      hasMore: query.offset + slice.length < matching.length,
      total: matching.length,
    );
  }
}

/// 记录页面发起的导航动作（任务详情 / 日志详情 / 切换栏）。
class RecordingPageActions {
  final List<String> openedTaskIds = <String>[];
  final List<String> openedJournalIds = <String>[];
  final List<FieldBranch> branches = <FieldBranch>[];
  final List<JournalFace> faces = <JournalFace>[];

  FieldPageActions get actions => FieldPageActions(
    openTaskDetail: openedTaskIds.add,
    openJournalDetail: openedJournalIds.add,
    setJournalFace: faces.add,
    goToBranch: branches.add,
  );
}

/// 挂载员工端视图页（含外壳作用域：可见性 + 导航动作）。
///
/// 业务「今天」固定为 2026-09-15（周二），使日期夹具确定、不受运行时刻影响。
Future<void> pumpCalendarPage(
  WidgetTester tester, {
  FieldCalendarRepository? repository,
  RecordingPageActions? recorder,
  bool visible = true,
  bool disableAnimations = false,
  double textScale = 1,
  Size size = const Size(500, 1400),
  DateTime? businessToday,
  FieldPageDependencies? dependencies,
  HolidayCalendarStore? holidayCalendarStore,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  final FieldPageVisibilityController visibility =
      FieldPageVisibilityController(visible: visible);
  addTearDown(visibility.dispose);

  Widget page = FieldCalendarPage(
    repository: repository,
    clock: fixedClock(businessToday ?? defaultBusinessToday),
    holidayCalendarStore: holidayCalendarStore,
  );
  if (recorder != null) {
    page = FieldPageActionsScope(actions: recorder.actions, child: page);
  }
  if (dependencies != null) {
    page = FieldPageDependenciesScope(dependencies: dependencies, child: page);
  }
  page = FieldPageScope(
    controller: visibility,
    isVisible: visible,
    child: page,
  );

  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      builder: (BuildContext context, Widget? child) {
        MediaQueryData data = MediaQuery.of(context);
        if (textScale != 1) {
          data = data.copyWith(textScaler: TextScaler.linear(textScale));
        }
        if (disableAnimations) {
          data = data.copyWith(disableAnimations: true);
        }
        return MediaQuery(data: data, child: child!);
      },
      home: page,
    ),
  );
  await tester.pump();
}

/// 卸载控件树：让自绘/滚动组件释放定时器，避免测试结束时留下未完成的计时器。
Future<void> disposeCalendarPage(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
}

/// 通过连续滚动切换到相邻月份，不依赖已移除的翻页箭头。
Future<void> scrollCalendarToAdjacentMonth(
  WidgetTester tester, {
  required bool forward,
}) async {
  String currentMonth() {
    final Iterable<Text> labels = tester.widgetList<Text>(
      find.descendant(
        of: find.byType(PageHeader),
        matching: find.byWidgetPredicate(
          (Widget widget) =>
              widget is Text &&
              RegExp(r'^\d{4}\.\d{2}$').hasMatch(widget.data ?? ''),
        ),
      ),
    );
    return labels.single.data!;
  }

  final String initial = currentMonth();
  for (int i = 0; i < 20 && currentMonth() == initial; i++) {
    await tester.timedDrag(
      find.byKey(const Key('calendar-period-swipe')),
      Offset(0, forward ? -90 : 90),
      const Duration(milliseconds: 350),
    );
    await tester.pumpAndSettle();
  }
  expect(currentMonth(), isNot(initial), reason: '连续滚动应当跨月');
}
