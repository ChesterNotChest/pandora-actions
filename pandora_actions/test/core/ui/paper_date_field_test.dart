import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

void main() {
  Future<void> chooseDay(WidgetTester tester, int day) async {
    final Finder dialog = find.byType(DatePickerDialog);
    expect(dialog, findsOneWidget);
    final Finder dayCell = find.descendant(
      of: dialog,
      matching: find.text('$day'),
    );
    expect(dayCell, findsOneWidget);
    await tester.tap(dayCell);
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: dialog, matching: find.text('确定')));
    await tester.pumpAndSettle();
  }

  Future<void> pumpField(
    WidgetTester tester, {
    required DateTime date,
    required ValueChanged<DateTime> onChanged,
    bool enabled = true,
    String? errorText,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: PaperDateField(
              key: const Key('date-field'),
              label: '开始时间',
              date: date,
              enabled: enabled,
              errorText: errorText,
              onChanged: onChanged,
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('点按只读字段打开 Material 日期选择器且不弹文本键盘；取消不改值', (
    WidgetTester tester,
  ) async {
    final DateTime initial = DateTime(2026, 9, 10, 9, 30);
    DateTime? changed;
    await pumpField(
      tester,
      date: initial,
      onChanged: (DateTime value) => changed = value,
    );

    expect(find.text('2026.09.10 周四'), findsOneWidget);
    await tester.tap(find.byKey(const Key('date-field')));
    await tester.pumpAndSettle();

    expect(find.byType(DatePickerDialog), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(DatePickerDialog),
        matching: find.text('2026年9月'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(DatePickerDialog),
        matching: find.text('取消'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(DatePickerDialog),
        matching: find.text('确定'),
      ),
      findsOneWidget,
    );
    expect(find.text('Cancel'), findsNothing);
    expect(find.text('September 2026'), findsNothing);
    expect(
      find.byTooltip(
        MaterialLocalizations.of(tester.element(find.byType(DatePickerDialog)))
            .inputDateModeButtonLabel,
      ),
      findsNothing,
    );
    expect(tester.testTextInput.isVisible, isFalse);
    expect(
      tester
          .widget<TextField>(
            find.descendant(
              of: find.byKey(const Key('date-field')),
              matching: find.byType(TextField),
            ),
          )
          .readOnly,
      isTrue,
    );

    await tester.tap(
      find.descendant(
        of: find.byType(DatePickerDialog),
        matching: find.text('取消'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(DatePickerDialog), findsNothing);
    expect(changed, isNull);
    expect(find.text('2026.09.10 周四'), findsOneWidget);
  });

  testWidgets('确认后回传所选日历日，并保留既有业务时刻与字段错误语义', (WidgetTester tester) async {
    final DateTime initial = DateTime(2026, 9, 10, 9, 30, 25, 123);
    DateTime? changed;
    await pumpField(
      tester,
      date: initial,
      errorText: '截止时间不能早于开始时间',
      onChanged: (DateTime value) => changed = value,
    );

    expect(find.text('截止时间不能早于开始时间'), findsOneWidget);
    await tester.tap(find.byKey(const Key('date-field')));
    await tester.pumpAndSettle();
    await chooseDay(tester, 20);

    expect(changed, DateTime(2026, 9, 20, 9, 30, 25, 123));
    expect(find.text('2026.09.10 周四'), findsOneWidget);
  });

  testWidgets('提交中禁用时点按不打开选择器', (WidgetTester tester) async {
    await pumpField(
      tester,
      date: DateTime(2026, 9, 10),
      enabled: false,
      onChanged: (_) {},
    );

    await tester.tap(find.byKey(const Key('date-field')));
    await tester.pumpAndSettle();

    expect(find.byType(DatePickerDialog), findsNothing);
  });

  testWidgets('选择器返回前已进入提交态：mounted 且禁用时不写回', (WidgetTester tester) async {
    final ValueNotifier<bool> enabled = ValueNotifier<bool>(true);
    addTearDown(enabled.dispose);
    DateTime? changed;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: ValueListenableBuilder<bool>(
            valueListenable: enabled,
            builder: (BuildContext context, bool value, Widget? child) {
              return PaperDateField(
                key: const Key('date-field'),
                label: '开始时间',
                date: DateTime(2026, 9, 10, 9, 30),
                enabled: value,
                onChanged: (DateTime date) => changed = date,
              );
            },
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const Key('date-field')));
    await tester.pumpAndSettle();
    expect(find.byType(DatePickerDialog), findsOneWidget);

    // 浮层打开期间外部进入提交中：选择器仍在，但返回时不得再写回。
    enabled.value = false;
    await tester.pump();
    await chooseDay(tester, 20);

    expect(find.byType(DatePickerDialog), findsNothing);
    expect(changed, isNull);
  });
}
