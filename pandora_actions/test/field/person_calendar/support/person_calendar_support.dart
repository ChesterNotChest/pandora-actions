import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/task_status.dart';
import 'package:pandora_actions/field/features/calendar/calendar_clock.dart';
import 'package:pandora_actions/field/features/calendar/calendar_metrics.dart';
import 'package:pandora_actions/field/features/calendar/calendar_models.dart';
import 'package:pandora_actions/field/features/holiday/holiday_store.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_entry.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_repository.dart';
import 'package:pandora_actions/field/features/person_calendar/field_person_calendar_page.dart';
import 'package:pandora_actions/field/features/person_calendar/person_calendar_overview.dart';
import 'package:pandora_actions/shared/avatar/avatar_repository.dart';
import 'package:pandora_actions/shared/people_lookup/people_lookup_repository.dart';

import '../../calendar/calendar_test_support.dart';
import '../../journal/support/journal_test_support.dart';

const LookupPerson targetPerson = LookupPerson(
  id: '77',
  name: '张三',
  username: 'zhangsan',
  position: '员工',
);

const LookupPerson otherPerson = LookupPerson(
  id: '88',
  name: '李四',
  username: 'lisi',
  position: '团队长',
);

/// 固定业务今天：2026-10-15（周四）。
final DateTime targetToday = DateTime.utc(2026, 10, 15);

class FakePersonJournalRepository implements JournalMonthForPersonRepository {
  FakePersonJournalRepository({
    Map<DateTime, List<JournalSummary>>? months,
    this.failure,
  }) : months = months ?? <DateTime, List<JournalSummary>>{};

  final Map<DateTime, List<JournalSummary>> months;
  final List<({String creatorId, DateTime month})> calls =
      <({String creatorId, DateTime month})>[];
  Object? failure;
  final Map<DateTime, Completer<void>> gates = <DateTime, Completer<void>>{};

  @override
  Future<List<JournalSummary>> loadJournalMonthForPerson(
    DateTime month,
    String creatorId,
  ) async {
    calls.add((creatorId: creatorId, month: month));
    final Completer<void>? gate = gates[month];
    if (gate != null) await gate.future;
    if (failure != null) throw failure!;
    return months[month] ?? const <JournalSummary>[];
  }
}

class FakePersonOverviewRepository implements PersonCalendarOverviewRepository {
  FakePersonOverviewRepository({
    PersonCalendarOverview? overview,
    Map<DateTime, PersonCalendarOverview>? months,
    this.failure,
  }) : overview = overview ?? sampleOverview(),
       months = months ?? <DateTime, PersonCalendarOverview>{};

  PersonCalendarOverview overview;
  final Map<DateTime, PersonCalendarOverview> months;
  Object? failure;
  final List<({String personId, DateTime month})> calls =
      <({String personId, DateTime month})>[];
  final Map<DateTime, Completer<void>> gates = <DateTime, Completer<void>>{};

  @override
  Future<PersonCalendarOverview> loadOverview(
    String personId,
    DateTime month,
  ) async {
    calls.add((personId: personId, month: month));
    final Completer<void>? gate = gates[month];
    if (gate != null) await gate.future;
    if (failure != null) throw failure!;
    final PersonCalendarOverview source = months[month] ?? overview;
    return PersonCalendarOverview(
      userId: source.userId,
      month: month,
      completed: source.completed,
      executable: source.executable,
      applicable: source.applicable,
      name: source.name,
      phone: source.phone,
      email: source.email,
    );
  }
}

PersonCalendarOverview sampleOverview({
  int completed = 1,
  int executable = 3,
  bool? applicable,
  String? name = '张三',
  String? phone = '13800000000',
  String? email = 'zhangsan@example.com',
}) => PersonCalendarOverview(
  userId: '77',
  month: DateTime.utc(2026, 10),
  completed: completed,
  executable: executable,
  applicable: applicable ?? executable > 0,
  name: name,
  phone: phone,
  email: email,
);

JournalSummary targetJournal(String id, DateTime date, {String? preview}) =>
    JournalSummary(id: id, businessDate: date, preview: preview ?? '已保存日志');

Future<void> pumpPersonCalendar(
  WidgetTester tester, {
  required FakeCalendarRepository tasks,
  required FakePersonJournalRepository journals,
  FakePersonOverviewRepository? overview,
  FakeJournalRepository? journalFullText,
  String personId = '77',
  LookupPerson? person = targetPerson,
  ValueChanged<String>? onOpenJournal,
  ValueChanged<String>? onOpenTask,
  VoidCallback? onBack,
  CalendarClock? clock,
  Size size = const Size(390, 844),
  double scale = 1,
  Brightness brightness = Brightness.light,
  bool disableAnimations = false,
  AvatarRepository? avatarRepository,
  HolidayCalendarStore? holidayCalendarStore,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final Widget page = FieldPersonCalendarPage(
    key: UniqueKey(),
    personId: personId,
    person: person,
    calendarRepository: tasks,
    journalMonthRepository: journals,
    overviewRepository: overview ?? FakePersonOverviewRepository(),
    journalRepository: journalFullText,
    onOpenJournal: onOpenJournal,
    onOpenTask: onOpenTask,
    onBack: onBack,
    clock: clock ?? fixedClock(targetToday),
    holidayCalendarStore: holidayCalendarStore,
  );
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: brightness == Brightness.dark ? AppTheme.dark() : AppTheme.light(),
      home: MediaQuery(
        data: MediaQueryData(
          size: size,
          devicePixelRatio: 1,
          padding: const EdgeInsets.only(top: 24),
          viewPadding: const EdgeInsets.only(top: 24),
          textScaler: TextScaler.linear(scale),
          disableAnimations: disableAnimations,
        ),
        child: avatarRepository == null
            ? page
            : AvatarRepositoryScope(repository: avatarRepository, child: page),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 20));
  await tester.pumpAndSettle();
}

FakeCalendarRepository targetTasks() => FakeCalendarRepository(<CalendarTask>[
  calendarTask(
    't-1',
    '目标员工任务',
    targetToday,
    status: TaskStatus.ongoing,
    tagColorHex: '#AABBCC',
  ),
]);

CalendarTask taskWithId(FakeCalendarRepository repository, String id) =>
    repository.tasks.firstWhere((CalendarTask task) => task.id == id);

/// 目标月条按真实渲染宽度可能只显示「前缀…」。标题完整性必须从 Semantics 读，
/// 不能把 find.text(完整标题) 当成任务是否存在的前置条件。
Finder expectMonthTaskBarPresent(
  WidgetTester tester, {
  required CalendarTask task,
  required DateTime firstVisibleDay,
}) {
  final Finder bar = find.byKey(
    CalendarKeys.monthTaskBar(task.id, firstVisibleDay),
  );
  expect(bar, findsOneWidget, reason: '任务 ${task.id} 应在 $firstVisibleDay 的月条上');

  final Finder decorations = find.descendant(
    of: bar,
    matching: find.byType(DecoratedBox),
  );
  expect(decorations, findsWidgets);
  final BoxDecoration decoration =
      tester.widget<DecoratedBox>(decorations.first).decoration
          as BoxDecoration;
  expect(
    decoration.color,
    CalendarTaskTint.fill(tester.element(bar), task),
    reason: '任务 ${task.id} 应使用其标签色',
  );

  final SemanticsHandle semantics = tester.ensureSemantics();
  try {
    final SemanticsNode node = tester.getSemantics(bar);
    expect(node.label, contains(task.title), reason: 'Semantics 必须保留完整任务标题');
    expect(node.label, contains(task.statusLabel));
    expect(node.label, contains(AppDate.day(firstVisibleDay)));
  } finally {
    semantics.dispose();
  }
  return bar;
}

/// 连续月历按周懒加载，先滚动到日期，再与其交互。
Future<void> revealPersonCalendarDay(
  WidgetTester tester,
  DateTime day, {
  required bool forward,
}) async {
  final Finder grid = find.byKey(CalendarKeys.monthGrid);
  final Finder scrollable = find
      .descendant(of: grid, matching: find.byType(Scrollable))
      .first;
  await tester.scrollUntilVisible(
    find.byKey(CalendarKeys.dayCell(day)),
    forward ? 65 : -65,
    scrollable: scrollable,
    maxScrolls: 30,
  );
  await tester.pumpAndSettle();
}
