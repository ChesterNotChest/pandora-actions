import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/cheerful_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/task_detail/task_detail_body.dart';
import 'package:pandora_actions/field/features/task_detail/task_detail_models.dart';
import 'package:pandora_actions/field/navigation/field_page_visibility.dart';

import 'fakes.dart';

double _contrast(Color a, Color b) {
  final double x = a.computeLuminance();
  final double y = b.computeLuminance();
  return ((x > y ? x : y) + .05) / ((x < y ? x : y) + .05);
}

void main() {
  testWidgets('任务详情标题卡按首标签最终底色取可读标题，身份卡保留创建者 浅/深', (tester) async {
    tester.view.physicalSize = const Size(1000, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final TaskDetailView view = TaskDetailView(
      id: 't1',
      name: '深棕详情任务',
      status: TaskStatus.ongoing,
      detail: '核对月视图的跨日任务。',
      startAt: DateTime(2026, 11, 19),
      deadline: DateTime(2026, 11, 25),
      creator: const TaskPerson(id: 'u1', name: '张一'),
      assignees: const <TaskPerson>[],
      viewerRole: TaskViewerRole.responsible,
      tagColorHex: '#5D4037',
    );
    final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
      view: view,
    );

    for (final Brightness brightness in Brightness.values) {
      final FieldPageVisibilityController visibility =
          FieldPageVisibilityController();
      addTearDown(visibility.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: CheerfulTheme.of(Brightness.light),
          darkTheme: CheerfulTheme.of(Brightness.dark),
          themeMode: brightness == Brightness.dark
              ? ThemeMode.dark
              : ThemeMode.light,
          home: FieldPageScope(
            controller: visibility,
            isVisible: true,
            child: TaskDetailBody(
              key: ValueKey<Brightness>(brightness),
              taskId: 't1',
              repository: repository,
              assigneeDirectory: FakeAssigneeDirectory(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final Finder titleFinder = find.text('深棕详情任务');
      expect(titleFinder, findsOneWidget);
      final Finder cardFinder = find
          .ancestor(of: titleFinder, matching: find.byType(PaperCard))
          .first;
      final PaperCard card = tester.widget<PaperCard>(cardFinder);
      final Color fill = card.color!;
      final Text title = tester.widget<Text>(titleFinder);
      expect(
        _contrast(title.style!.color!, fill),
        greaterThanOrEqualTo(4.5),
        reason: '$brightness 标题卡名称',
      );
      expect(
        find.descendant(of: cardFinder, matching: find.text('创建者：张一')),
        findsNothing,
        reason: '$brightness 标题卡不再重复人员字段',
      );
      final Finder creatorCard = find.byKey(const Key('task-identity-creator'));
      expect(creatorCard, findsOneWidget);
      final Text creator = tester.widget<Text>(
        find.descendant(of: creatorCard, matching: find.text('张一')),
      );
      final Color identityFill = brightness == Brightness.dark
          ? CheerfulTheme.darkColors.surface
          : CheerfulTheme.lightColors.surface;
      expect(
        _contrast(creator.style!.color!, identityFill),
        greaterThanOrEqualTo(4.5),
        reason: '$brightness 身份卡创建者',
      );
    }
    expect(tester.takeException(), isNull);
  });
}
