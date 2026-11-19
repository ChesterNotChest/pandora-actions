import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/theme/cheerful_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/personal_top_tasks/personal_top_tasks_models.dart';
import 'package:pandora_actions/field/features/personal_top_tasks/widgets/personal_top_task_row.dart';

import 'fake_personal_top_tasks_repository.dart';
import 'page_test_harness.dart';

double _contrast(Color a, Color b) {
  final double x = a.computeLuminance();
  final double y = b.computeLuminance();
  return ((x > y ? x : y) + .05) / ((x < y ? x : y) + .05);
}

PersonalTopTaskSummary _tagged(String id, String title, String tagHex) =>
    PersonalTopTaskSummary(
      taskId: id,
      title: title,
      status: TaskStatus.ongoing,
      tagColorHex: tagHex,
    );

void main() {
  testWidgets('候选任务复选框在深色标签底上仍可辨未选框与已选勾', (tester) async {
    final PersonalTopTaskSummary selected = _tagged(
      't1',
      '深棕标签已选任务',
      '#5D4037',
    );
    final PersonalTopTaskSummary unselected = _tagged(
      't2',
      '青绿标签未选任务',
      '#38877D',
    );
    final FakePersonalTopTasksRepository repository =
        FakePersonalTopTasksRepository(
          saved: <PersonalTopTaskSummary>[selected],
          candidates: <PersonalTopTaskSummary>[selected, unselected],
        );
    await pumpPersonalTopTasksPage(tester, repository: repository);
    await enterEditMode(tester);
    await openPicker(tester);

    for (final (String id, String hex) in <(String, String)>[
      ('t1', '#5D4037'),
      ('t2', '#38877D'),
    ]) {
      final Finder checkbox = find.byKey(
        Key('personal-top-tasks-candidate-check-$id'),
      );
      expect(checkbox, findsOneWidget);
      final BuildContext context = tester.element(checkbox);
      final AppColors colors = AppTheme.colors(context);
      final Color fill = colors.tagTint(hex);
      final CheckboxTheme theme = tester.widget<CheckboxTheme>(
        find.ancestor(of: checkbox, matching: find.byType(CheckboxTheme)).first,
      );
      final BorderSide side = theme.data.side!;
      expect(
        _contrast(side.color, fill),
        greaterThanOrEqualTo(4.5),
        reason: '$id 未选框轮廓必须能压在同色标签底上辨认',
      );

      final Color? selectedFill = theme.data.fillColor!.resolve(<WidgetState>{
        WidgetState.selected,
      });
      final Color? check = theme.data.checkColor!.resolve(<WidgetState>{
        WidgetState.selected,
      });
      expect(selectedFill, isNotNull);
      expect(check, isNotNull);
      expect(
        _contrast(selectedFill!, fill),
        greaterThanOrEqualTo(4.5),
        reason: '$id 已选勾底色必须与任务卡底色可辨',
      );
      expect(
        _contrast(check!, selectedFill),
        greaterThanOrEqualTo(4.5),
        reason: '$id 已选勾形体必须在勾底色上可辨',
      );
      expect(side.width, AppStroke.strong);
    }

    // 状态胶囊保留自己的状态底色与前景算法，不随任务卡标签色白化。
    expect(find.byType(TaskStatusChip), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('名单行标题与拖动/移出控件按标签底取可读前景 浅/深', (tester) async {
    final PersonalTopTaskSummary task = _tagged('t1', '深棕标签名单任务', '#5D4037');
    for (final Brightness brightness in Brightness.values) {
      await tester.pumpWidget(
        MaterialApp(
          theme: CheerfulTheme.of(Brightness.light),
          darkTheme: CheerfulTheme.of(Brightness.dark),
          themeMode: brightness == Brightness.dark
              ? ThemeMode.dark
              : ThemeMode.light,
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 390,
                child: PersonalTopTaskRow(
                  key: ValueKey<Brightness>(brightness),
                  task: task,
                  editing: true,
                  dragEnabled: true,
                  onOpenDetail: () {},
                  onRemove: () {},
                  onMoveUp: () {},
                  onMoveDown: () {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final Finder row = find.byType(PersonalTopTaskRow);
      final PaperCard card = tester.widget<PaperCard>(
        find.descendant(of: row, matching: find.byType(PaperCard)),
      );
      final Color fill = card.color!;
      final Text title = tester.widget<Text>(
        find.descendant(of: row, matching: find.text('深棕标签名单任务')),
      );
      expect(
        _contrast(title.style!.color!, fill),
        greaterThanOrEqualTo(4.5),
        reason: '$brightness 名单标题',
      );

      final PaperIcon drag = tester.widget<PaperIcon>(
        find.descendant(
          of: row,
          matching: find.byWidgetPredicate(
            (Widget widget) =>
                widget is PaperIcon && widget.glyph == PaperGlyph.dragHandle,
          ),
        ),
      );
      expect(
        _contrast(drag.color!, fill),
        greaterThanOrEqualTo(4.5),
        reason: '$brightness 拖动把手',
      );

      final PaperIconButton remove = tester.widget<PaperIconButton>(
        find.byKey(const Key('personal-top-tasks-remove-t1')),
      );
      expect(
        _contrast(remove.color!, fill),
        greaterThanOrEqualTo(4.5),
        reason: '$brightness 移出按钮',
      );
    }
    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.takeException(), isNull);
  });
}
