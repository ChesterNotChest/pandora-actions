import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/field/features/daily_plans/daily_plan_models.dart';
import 'package:pandora_actions/field/features/journal/state/journal_editor_controller.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_editor_card.dart';

import '../daily_plans/support.dart';
import 'support/journal_test_support.dart';

void main() {
  testWidgets('记录自动带入事项的日志正文', (tester) async {
    final font = FontLoader('NotoSansSC')
      ..addFont(rootBundle.load('assets/fonts/NotoSansSC-VF.ttf'));
    await font.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final day = testBusinessTime.dateOfInstant(journalTestInstant);
    final plans = FakeDailyPlansRepository(
      plans: [
        DailyPlan(
          id: 1,
          content: '项目评审与跟进',
          startInstant: testBusinessTime.toInstant(
            day.subtract(const Duration(days: 1)),
          ),
          endInstant: testBusinessTime.toInstant(
            day.add(const Duration(hours: 14)),
          ),
        ),
        DailyPlan(
          id: 2,
          content: '整理会议纪要',
          startInstant: testBusinessTime.toInstant(
            day.add(const Duration(hours: 15)),
          ),
        ),
      ],
    );
    final controller = JournalEditorController(
      repository: FakeJournalRepository(),
      dailyPlansRepository: plans,
      businessTime: testBusinessTime,
      clock: TestJournalClock(journalTestInstant),
    );
    addTearDown(controller.dispose);
    await controller.load();
    expect(controller.draft.body, '• 项目评审与跟进\n• 整理会议纪要');
    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          theme: AppTheme.fieldLight(),
          home: Scaffold(
            appBar: AppBar(title: const Text('日志')),
            body: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: JournalEditorCard(controller: controller),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage();
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final output = File('build/daily-task-log-review/journal.png');
      await output.parent.create(recursive: true);
      await output.writeAsBytes(bytes!.buffer.asUint8List());
      image.dispose();
    });
  });
}
