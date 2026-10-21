import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_failure.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_task_ref.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_task_picker_page.dart';

import 'support/journal_test_support.dart';

Future<void> pumpPicker(
  WidgetTester tester, {
  required FakeJournalRepository repository,
  Size size = const Size(390, 844),
}) async {
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      home: JournalTaskPickerPage(repository: repository),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 80));
  await tester.pump(const Duration(milliseconds: 80));
}

void main() {
  testWidgets('引用选择是独立全屏页：空态无可见重试，固定确认栏仍在', (tester) async {
    await pumpPicker(tester, repository: FakeJournalRepository());

    expect(find.byType(JournalTaskPickerPage), findsOneWidget);
    expect(find.byType(PageHeader), findsOneWidget);
    expect(find.text('引用到当日日志'), findsOneWidget);
    expect(find.text('没有可引用的任务'), findsOneWidget);
    expect(find.text('重新读取'), findsNothing);
    expect(find.text('已选 0 项'), findsWidgets);
    expect(find.text('确认引用 (0)'), findsOneWidget);
    expect(find.byKey(const Key('journal-task-picker-footer')), findsOneWidget);
  });

  testWidgets('失败态保留重试，恢复后出现候选且选中标签可见', (tester) async {
    final FakeJournalRepository repository = FakeJournalRepository(
      tasks: <JournalTaskRef>[
        sampleTask('t1', title: '需求评审', status: TaskStatus.ongoing),
      ],
      tasksFailure: const JournalFailure(
        JournalFailureKind.unexpected,
        '候选读取失败',
      ),
    );
    await pumpPicker(tester, repository: repository);

    expect(find.textContaining('候选读取失败'), findsOneWidget);
    expect(find.text('重新读取'), findsOneWidget);

    repository.tasksFailure = null;
    await tester.tap(find.text('重新读取'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    await tester.pump(const Duration(milliseconds: 80));

    expect(
      find.byKey(const ValueKey<String>('journal-task-option-t1')),
      findsOneWidget,
    );
    await tester.tap(
      find.byKey(const ValueKey<String>('journal-task-option-t1')),
    );
    await tester.pump();

    expect(find.text('已选 1 项'), findsWidgets);
    expect(
      find.byKey(const Key('journal-task-picker-selected-tags')),
      findsOneWidget,
    );
    expect(find.text('确认引用 (1)'), findsOneWidget);
  });
}
