import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/ui/paper_date_time_field.dart';
import 'package:pandora_actions/field/api/field_data_sources.dart';
import 'package:pandora_actions/field/features/calendar/calendar_metrics.dart';
import 'package:pandora_actions/field/navigation/field_page_dependencies.dart';

import '../../api_field/support.dart';
import '../task_detail/fakes.dart';
import 'calendar_test_support.dart';

void main() {
  testWidgets('从月历拖动打开预填表单并提交', (tester) async {
    final day = DateTime.utc(2026, 9, 15);
    final start = DateTime.utc(2026, 9, 15, 9, 15);
    final end = DateTime.utc(2026, 9, 17, 17, 45);
    final task = calendarTask('t1', '项目任务', start, end: end);
    final calendar = FakeCalendarRepository([task]);
    final detail = FakeTaskDetailRepository(
      view: buildView(name: '项目任务', startAt: start, deadline: end),
    );
    final harness = FieldApiTestHarness((_) async => jsonResponse(null));
    addTearDown(harness.dispose);
    final base = FieldDataSources.fromApi(await harness.build());
    final sources = FieldDataSources(
      homeRepository: base.homeRepository,
      calendarRepository: calendar,
      journalRepository: base.journalRepository,
      personalTopTasksRepository: base.personalTopTasksRepository,
      taskDetailRepository: detail,
      assigneeDirectory: base.assigneeDirectory,
      aiRepository: base.aiRepository,
      profileRepository: base.profileRepository,
    );
    await pumpCalendarPage(
      tester,
      repository: calendar,
      dependencies: FieldPageDependencies(dataSources: sources),
    );
    await tester.pumpAndSettle();
    final source = tester.getCenter(
      find.byKey(CalendarKeys.monthTaskBar('t1', day)),
    );
    final targetDay = DateTime.utc(2026, 9, 18);
    final target = tester.getCenter(
      find.byKey(CalendarKeys.dayCell(targetDay)),
    );
    final drag = await tester.startGesture(source);
    await tester.pump(const Duration(milliseconds: 600));
    await drag.moveTo(target);
    await tester.pump();
    await drag.up();
    await tester.pumpAndSettle();
    final startField = tester.widget<PaperDateTimeField>(
      find.byKey(const Key('task-resubmit-start')),
    );
    final endField = tester.widget<PaperDateTimeField>(
      find.byKey(const Key('task-resubmit-deadline')),
    );
    expect(startField.dateTime, DateTime.utc(2026, 9, 18, 9, 15));
    expect(endField.dateTime, DateTime.utc(2026, 9, 20, 17, 45));
    expect(detail.lastDraft, isNull);
    await tester.ensureVisible(find.text('提交').last);
    await tester.tap(find.text('提交').last);
    await tester.pumpAndSettle();
    expect(detail.lastDraft?.startAt, DateTime.utc(2026, 9, 18, 9, 15));
    expect(detail.lastDraft?.deadline, DateTime.utc(2026, 9, 20, 17, 45));
    await disposeCalendarPage(tester);
  });
}
