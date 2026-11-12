import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/field/api/field_data_sources.dart';
import 'package:pandora_actions/field/features/daily_plans/daily_plan_models.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_draft_store.dart';
import 'package:pandora_actions/field/navigation/field_page_dependencies.dart';
import 'package:pandora_actions/field/pages/field_journal_page.dart';

import '../../api_field/support.dart';
import '../daily_plans/support.dart';
import 'support/journal_test_support.dart';

void main() {
  testWidgets('日志页面通过运行时依赖读取覆盖当天的事项', (tester) async {
    final font = FontLoader('NotoSansSC')
      ..addFont(rootBundle.load('assets/fonts/NotoSansSC-VF.ttf'));
    await font.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final captureKey = GlobalKey();
    final day = testBusinessTime.dateOfInstant(journalTestInstant);
    final plans = FakeDailyPlansRepository(
      plans: [
        DailyPlan(
          id: 1,
          content: '跨天评审',
          startInstant: testBusinessTime.toInstant(
            day.subtract(const Duration(days: 1)),
          ),
          endInstant: testBusinessTime.toInstant(
            day.add(const Duration(hours: 10)),
          ),
        ),
        DailyPlan(
          id: 2,
          content: '会议纪要',
          startInstant: testBusinessTime.toInstant(
            day.add(const Duration(hours: 11)),
          ),
        ),
      ],
    );
    final harness = FieldApiTestHarness((_) async => jsonResponse(null));
    addTearDown(harness.dispose);
    final base = FieldDataSources.fromApi(await harness.build());
    final journal = FakeJournalRepository();
    final sources = FieldDataSources(
      homeRepository: base.homeRepository,
      calendarRepository: base.calendarRepository,
      dailyPlansRepository: plans,
      journalRepository: journal,
      personalTopTasksRepository: base.personalTopTasksRepository,
      taskDetailRepository: base.taskDetailRepository,
      assigneeDirectory: base.assigneeDirectory,
      aiRepository: base.aiRepository,
      profileRepository: base.profileRepository,
    );
    await tester.pumpWidget(
      RepaintBoundary(
        key: captureKey,
        child: MaterialApp(
          theme: AppTheme.light(),
          home: FieldPageDependenciesScope(
            dependencies: FieldPageDependencies(
              dataSources: sources,
              businessTime: testBusinessTime,
            ),
            child: JournalEditorPage(
              repository: journal,
              businessTime: testBusinessTime,
              clock: TestJournalClock(journalTestInstant),
              draftStore: InMemoryJournalDraftStore(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final field = tester.widget<TextField>(
      find.byKey(const Key('journal-body-field')),
    );
    expect(field.controller!.text, '• 跨天评审\n• 会议纪要');
    expect(plans.reads, hasLength(1));
    expect(journal.saveCount, 0);
    final boundary =
        captureKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage();
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final output = File('build/daily-task-log-review/journal-page.png');
      await output.parent.create(recursive: true);
      await output.writeAsBytes(bytes!.buffer.asUint8List());
      image.dispose();
    });
  });
}
