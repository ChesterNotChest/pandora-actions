import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/core/ui/task_status.dart';
import 'package:pandora_actions/field/features/calendar/calendar_controller.dart';
import 'package:pandora_actions/field/features/calendar/calendar_day_view.dart';
import 'package:pandora_actions/field/features/calendar/calendar_metrics.dart';
import 'package:pandora_actions/field/features/calendar/calendar_models.dart';
import 'package:pandora_actions/field/features/personal_top_tasks/personal_top_tasks_models.dart';

import '../calendar/calendar_test_support.dart';
import '../personal_top_tasks/fake_personal_top_tasks_repository.dart';
import '../personal_top_tasks/page_test_harness.dart';
import '../person_calendar/support/person_calendar_support.dart';

void main() {
  Future<void> pumpDay(
    WidgetTester tester, {
    required bool compact,
    required List<CalendarTask> tasks,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: CalendarDayView(
            compact: compact,
            tasks: tasks,
            hasMore: false,
            isLoadingMore: false,
            failure: null,
            phase: CalendarPagePhase.ready,
            isEmpty: false,
            onOpenTask: (_) {},
            onRetry: () {},
            onLoadMore: () {},
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('日视图完整卡与紧凑卡的最外层背景都取标签底色', (tester) async {
    final List<CalendarTask> tasks = <CalendarTask>[
      calendarTask(
        'tagged',
        '带标签任务',
        DateTime.utc(2026, 10, 15, 9),
        status: TaskStatus.ongoing,
        tagColorHex: '#AABBCC',
      ),
      calendarTask(
        'untagged',
        '无标签任务',
        DateTime.utc(2026, 10, 15, 10),
        status: TaskStatus.ongoing,
      ),
    ];
    for (final bool compact in <bool>[false, true]) {
      await pumpDay(tester, compact: compact, tasks: tasks);
      final PaperCard tagged = tester.widget<PaperCard>(
        find.byKey(CalendarKeys.dayTaskItem('tagged')),
      );
      final PaperCard untagged = tester.widget<PaperCard>(
        find.byKey(CalendarKeys.dayTaskItem('untagged')),
      );
      expect(
        tagged.color,
        AppColors.light.tagTint('#AABBCC'),
        reason: compact ? '紧凑卡最外层背景' : '完整卡最外层背景',
      );
      expect(untagged.color, AppColors.light.tagTint(null));
    }
  });

  testWidgets('个人十大候选行最外层卡片背景取标签底色', (tester) async {
    final FakePersonalTopTasksRepository repository =
        FakePersonalTopTasksRepository(
          saved: const <PersonalTopTaskSummary>[],
          candidates: const <PersonalTopTaskSummary>[
            PersonalTopTaskSummary(
              taskId: 'tagged',
              title: '带标签候选',
              status: TaskStatus.ongoing,
              tagColorHex: '#AABBCC',
            ),
            PersonalTopTaskSummary(
              taskId: 'untagged',
              title: '无标签候选',
              status: TaskStatus.ongoing,
            ),
          ],
        );
    await pumpPersonalTopTasksPage(tester, repository: repository);
    await enterEditMode(tester);
    await openPicker(tester);

    final PaperCard tagged = tester.widget<PaperCard>(
      find.byKey(
        const ValueKey<String>('personal-top-tasks-candidate-item-tagged'),
      ),
    );
    final PaperCard untagged = tester.widget<PaperCard>(
      find.byKey(
        const ValueKey<String>('personal-top-tasks-candidate-item-untagged'),
      ),
    );
    expect(tagged.color, AppColors.light.tagTint('#AABBCC'));
    expect(untagged.color, AppColors.light.tagTint(null));
  });

  testWidgets('人员详情月 +n 列表任务行最外层 tileColor 取标签底色', (tester) async {
    final DateTime manyDay = DateTime.utc(2026, 10, 16);
    final FakeCalendarRepository tasks = FakeCalendarRepository(<CalendarTask>[
      for (int i = 1; i <= 5; i++)
        calendarTask(
          'many-$i',
          '多任务 $i',
          manyDay,
          status: TaskStatus.ongoing,
          tagColorHex: switch (i) {
            1 => '#AABBCC',
            2 => null,
            _ => '#CCBBAA',
          },
        ),
    ]);
    await pumpPersonCalendar(
      tester,
      tasks: tasks,
      journals: FakePersonJournalRepository(),
      onOpenTask: (_) {},
    );
    await tester.tap(find.byKey(CalendarKeys.hiddenHint(manyDay)));
    await tester.pumpAndSettle();

    final ListTile tagged = tester.widget<ListTile>(
      find.byKey(const ValueKey<String>('person-calendar-day-task-many-1')),
    );
    final ListTile untagged = tester.widget<ListTile>(
      find.byKey(const ValueKey<String>('person-calendar-day-task-many-2')),
    );
    expect(tagged.tileColor, AppColors.light.tagTint('#AABBCC'));
    expect(untagged.tileColor, AppColors.light.tagTint(null));
  });
}
