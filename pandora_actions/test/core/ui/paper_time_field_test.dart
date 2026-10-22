import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

/// 时间选择器的表盘是 CustomPaint；用 painter 类型避开对话框背景等其它绘制层。
Finder _dial(WidgetTester tester) {
  final Finder dialog = find.byType(TimePickerDialog);
  final Finder paints = find.descendant(
    of: dialog,
    matching: find.byWidgetPredicate(
      (Widget widget) =>
          widget is CustomPaint &&
          '${widget.painter.runtimeType}'.contains('DialPainter'),
    ),
  );
  expect(paints, findsOneWidget);
  return paints;
}

double _labelRadius(WidgetTester tester) =>
    tester.getSize(_dial(tester)).shortestSide / 2 - 28;

Offset _dialPoint(
  WidgetTester tester, {
  required int value,
  required int count,
}) {
  final Rect rect = tester.getRect(_dial(tester));
  final double radius = _labelRadius(tester) - 4;
  final double theta =
      (math.pi / 2 - value / count * 2 * math.pi) % (2 * math.pi);
  return rect.center +
      Offset(radius * math.cos(theta), -radius * math.sin(theta));
}

/// 表盘小时 0..23 是双环：0..11 在外环，12..23 在内环。
Future<void> _tapHour(WidgetTester tester, int hour) async {
  final Rect rect = tester.getRect(_dial(tester));
  final double labelRadius = _labelRadius(tester);
  final double radius = hour >= 12 ? labelRadius - 28 + 4 : labelRadius - 4;
  final double theta = (math.pi / 2 - hour / 12 * 2 * math.pi) % (2 * math.pi);
  await tester.tapAt(
    rect.center + Offset(radius * math.cos(theta), -radius * math.sin(theta)),
  );
  await tester.pumpAndSettle();
}

Future<void> _tapMinute(WidgetTester tester, int minute) async {
  await tester.tapAt(_dialPoint(tester, value: minute, count: 60));
  await tester.pumpAndSettle();
}

void main() {
  Future<void> pumpField(
    WidgetTester tester, {
    required DateTime time,
    required ValueChanged<DateTime> onChanged,
    bool enabled = true,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: PaperTimeField(
              key: const Key('time-field'),
              label: '开始时间',
              time: time,
              enabled: enabled,
              onChanged: onChanged,
            ),
          ),
        ),
      ),
    );
  }

  testWidgets(
    'paperTimeField_opensChinese24HourDialOnlyPicker_andCancelKeepsValue',
    (WidgetTester tester) async {
      final DateTime initial = DateTime.utc(2026, 10, 22, 14, 30, 45, 123, 456);
      DateTime? changed;
      await pumpField(
        tester,
        time: initial,
        onChanged: (DateTime value) => changed = value,
      );

      expect(find.text('14:30'), findsOneWidget);
      await tester.tap(find.byKey(const Key('time-field')));
      await tester.pumpAndSettle();

      final Finder dialog = find.byType(TimePickerDialog);
      expect(dialog, findsOneWidget);
      final MaterialLocalizations localizations = MaterialLocalizations.of(
        tester.element(dialog),
      );
      expect(localizations.cancelButtonLabel, '取消');
      expect(localizations.okButtonLabel, '确定');
      expect(
        find.descendant(of: dialog, matching: find.text('14')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: dialog, matching: find.text('30')),
        findsOneWidget,
      );
      // 24 小时制：不出现上午/下午，也不出现 12 小时 AM/PM。
      expect(
        find.descendant(of: dialog, matching: find.text('下午')),
        findsNothing,
      );
      expect(
        find.descendant(of: dialog, matching: find.text('上午')),
        findsNothing,
      );
      expect(
        find.descendant(of: dialog, matching: find.text('PM')),
        findsNothing,
      );
      expect(
        find.descendant(of: dialog, matching: find.text('AM')),
        findsNothing,
      );
      // dialOnly：表盘模式没有输入模式切换，也没有任何可自由输入的文本字段。
      expect(
        find.byTooltip(localizations.inputTimeModeButtonLabel),
        findsNothing,
      );
      expect(
        find.descendant(of: dialog, matching: find.byType(TextField)),
        findsNothing,
      );
      expect(tester.testTextInput.isVisible, isFalse);
      expect(
        tester
            .widget<TextField>(
              find.descendant(
                of: find.byKey(const Key('time-field')),
                matching: find.byType(TextField),
              ),
            )
            .readOnly,
        isTrue,
      );

      await tester.tap(find.descendant(of: dialog, matching: find.text('取消')));
      await tester.pumpAndSettle();

      expect(find.byType(TimePickerDialog), findsNothing);
      expect(changed, isNull);
      expect(find.text('14:30'), findsOneWidget);
    },
  );

  testWidgets('paperTimeField_writesBackExactMinute_andKeepsDate', (
    WidgetTester tester,
  ) async {
    DateTime? changed;
    await pumpField(
      tester,
      time: DateTime.utc(2026, 10, 22, 9, 15, 45, 123, 456),
      onChanged: (DateTime value) => changed = value,
    );

    await tester.tap(find.byKey(const Key('time-field')));
    await tester.pumpAndSettle();

    await _tapHour(tester, 16);
    await _tapMinute(tester, 5);
    await tester.tap(
      find.descendant(
        of: find.byType(TimePickerDialog),
        matching: find.text('确定'),
      ),
    );
    await tester.pumpAndSettle();

    // 只改时分，日期/UTC 标记保留；秒、毫秒、微秒归零。
    expect(changed, DateTime.utc(2026, 10, 22, 16, 5));
    expect(changed?.isUtc, isTrue);
  });

  test('paperTimeField_applySelectedTime_keepsDateAndClearsSubMinuteParts', () {
    expect(
      applySelectedTime(
        DateTime.utc(2026, 10, 22, 14, 30, 45, 123, 456),
        const TimeOfDay(hour: 16, minute: 5),
      ),
      DateTime.utc(2026, 10, 22, 16, 5),
    );
    final DateTime local = applySelectedTime(
      DateTime(2026, 10, 22, 14, 30, 45, 123, 456),
      const TimeOfDay(hour: 0, minute: 0),
    );
    expect(local, DateTime(2026, 10, 22));
    expect(local.isUtc, isFalse);
    expect(paperTimeText(DateTime.utc(2026, 10, 22, 9, 5)), '09:05');
  });

  testWidgets(
    'paperTimeField_disabledDoesNotOpen_andInactiveAfterOpenDoesNotWrite',
    (WidgetTester tester) async {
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
                return PaperTimeField(
                  key: const Key('time-field'),
                  label: '开始时间',
                  time: DateTime.utc(2026, 10, 22, 14, 30),
                  enabled: value,
                  onChanged: (DateTime time) => changed = time,
                );
              },
            ),
          ),
        ),
      );

      enabled.value = false;
      await tester.pump();
      await tester.tap(find.byKey(const Key('time-field')));
      await tester.pumpAndSettle();
      expect(find.byType(TimePickerDialog), findsNothing);

      enabled.value = true;
      await tester.pump();
      await tester.tap(find.byKey(const Key('time-field')));
      await tester.pumpAndSettle();
      expect(find.byType(TimePickerDialog), findsOneWidget);

      // 浮层已打开时页面进入提交态：选择器仍可见，但返回时不得写回草稿。
      await _tapHour(tester, 16);
      await _tapMinute(tester, 5);
      enabled.value = false;
      await tester.pump();
      await tester.tap(
        find.descendant(
          of: find.byType(TimePickerDialog),
          matching: find.text('确定'),
        ),
      );
      await tester.pumpAndSettle();

      expect(changed, isNull);
      expect(find.text('14:30'), findsOneWidget);
    },
  );
}
