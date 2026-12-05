import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

const Key _pickerKey = Key('paper-date-time-picker');
const Key _hourWheelKey = Key('paper-date-time-picker-hour');
const Key _minuteWheelKey = Key('paper-date-time-picker-minute');
const Key _confirmKey = Key('paper-date-time-picker-confirm');
const Key _cancelKey = Key('paper-date-time-picker-cancel');
const Key _yearToggleKey = Key('paper-date-time-picker-year-toggle');
const Key _yearPickerKey = Key('paper-date-time-picker-year-picker');
const Key _fieldKey = Key('date-time-field');

Finder get _picker => find.byKey(_pickerKey);

Future<void> _pumpField(
  WidgetTester tester, {
  required DateTime initial,
  required ValueChanged<DateTime> onChanged,
  bool enabled = true,
  Size viewport = const Size(390, 844),
  double textScale = 1,
  DateTime? firstDate,
  DateTime? lastDate,
}) async {
  tester.view.physicalSize = viewport;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      builder: (BuildContext context, Widget? child) {
        return MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(AppSpace.md),
          child: _DateTimeFieldHost(
            key: _fieldKey,
            initial: initial,
            enabled: enabled,
            firstDate: firstDate,
            lastDate: lastDate,
            onChanged: onChanged,
          ),
        ),
      ),
    ),
  );
}

class _DateTimeFieldHost extends StatefulWidget {
  const _DateTimeFieldHost({
    super.key,
    required this.initial,
    required this.onChanged,
    required this.enabled,
    this.firstDate,
    this.lastDate,
  });

  final DateTime initial;
  final ValueChanged<DateTime> onChanged;
  final bool enabled;
  final DateTime? firstDate;
  final DateTime? lastDate;

  @override
  State<_DateTimeFieldHost> createState() => _DateTimeFieldHostState();
}

class _DateTimeFieldHostState extends State<_DateTimeFieldHost> {
  late DateTime _value = widget.initial;

  @override
  Widget build(BuildContext context) {
    return PaperDateTimeField(
      label: '开始日期与时间',
      dateTime: _value,
      enabled: widget.enabled,
      firstDate: widget.firstDate,
      lastDate: widget.lastDate,
      onChanged: (DateTime value) {
        setState(() {
          _value = value;
        });
        widget.onChanged(value);
      },
    );
  }
}

Future<void> _openPicker(WidgetTester tester) async {
  await tester.tap(
    find.descendant(
      of: find.byKey(_fieldKey),
      matching: find.byType(TextField),
    ),
  );
  await tester.pumpAndSettle();
  expect(_picker, findsOneWidget);
  expect(find.byType(DatePickerDialog), findsNothing);
  expect(find.byType(TimePickerDialog), findsNothing);
}

Future<void> _cancel(WidgetTester tester) async {
  await tester.tap(find.byKey(_cancelKey));
  await tester.pumpAndSettle();
  expect(_picker, findsNothing);
}

Future<void> _stepWheel(WidgetTester tester, Key key, int steps) async {
  for (int index = 0; index < steps.abs(); index++) {
    final Rect rect = tester.getRect(find.byKey(key));
    await tester.tapAt(
      Offset(rect.center.dx, steps > 0 ? rect.bottom - 4 : rect.top + 4),
    );
    await tester.pumpAndSettle();
  }
}

Future<void> _openYearPicker(WidgetTester tester) async {
  await tester.tap(find.byKey(_yearToggleKey));
  await tester.pumpAndSettle();
  expect(find.byKey(_yearPickerKey), findsOneWidget);
}

Future<void> _selectYear(WidgetTester tester, int year) async {
  final Finder picker = find.byKey(_yearPickerKey);
  final Finder yearText = find.descendant(
    of: picker,
    matching: find.text('$year'),
  );
  await tester.scrollUntilVisible(
    yearText,
    80,
    scrollable: find.descendant(of: picker, matching: find.byType(Scrollable)),
  );
  await tester.tap(yearText);
  await tester.pumpAndSettle();
  expect(picker, findsNothing);
}

void main() {
  testWidgets('最早日期和时分禁选并按创建时刻向上取整', (tester) async {
    DateTime? result;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              result = await showPaperDateTimePicker(
                context: context,
                initialDateTime: DateTime(2027, 1, 15, 10, 24),
                minimumDateTime: DateTime(2027, 1, 15, 10, 23, 12),
              );
            },
            child: const Text('打开'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('打开'));
    await tester.pumpAndSettle();
    final day = tester.widget<InkResponse>(
      find.byKey(const Key('paper-date-time-picker-day-2027-01-14')),
    );
    expect(day.onTap, isNull);
    await tester.drag(find.byKey(_hourWheelKey), const Offset(0, 300));
    await tester.pumpAndSettle();
    await tester.drag(find.byKey(_minuteWheelKey), const Offset(0, 300));
    await tester.pumpAndSettle();
    expect(find.text('10:24'), findsOneWidget);
    await tester.tap(find.byKey(_confirmKey));
    await tester.pumpAndSettle();
    expect(result, DateTime(2027, 1, 15, 10, 24));
  });

  testWidgets(
    'paperDateTimeField_opensOneDialogWithSummaryCalendarAndTwoCompactWheels',
    (WidgetTester tester) async {
      await _pumpField(
        tester,
        initial: DateTime.utc(2026, 10, 22, 14, 30),
        onChanged: (_) {},
      );
      expect(find.text('2026.10.22 周四 14:30'), findsOneWidget);
      await _openPicker(tester);

      expect(
        find.descendant(of: _picker, matching: find.text('开始日期与时间')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: _picker, matching: find.text('10月22日周四')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: _picker, matching: find.text('14:30')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: _picker, matching: find.text('2026年10月')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: _picker, matching: find.text('小时')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: _picker, matching: find.text('分钟')),
        findsOneWidget,
      );

      final Finder hourWheel = find.byKey(_hourWheelKey);
      final Finder minuteWheel = find.byKey(_minuteWheelKey);
      expect(tester.getSize(hourWheel).height, 50);
      expect(tester.getSize(minuteWheel).height, 50);
      // 上下邻项通过 10 高渐变遮罩渐隐；遮罩不拦截触摸，轮体仍为 50。
      for (final Key fadeKey in const <Key>[
        Key('paper-date-time-picker-wheel-fade-top'),
        Key('paper-date-time-picker-wheel-fade-bottom'),
      ]) {
        final Finder fade = find.byKey(fadeKey);
        expect(fade, findsOneWidget);
        expect(tester.getSize(fade).height, 10);
        final DecoratedBox box = tester.widget<DecoratedBox>(fade);
        final BoxDecoration decoration = box.decoration as BoxDecoration;
        expect(decoration.gradient, isA<LinearGradient>());
      }
      // 当前行之外，上下邻项都必须露出并可见，而不是旋转表盘。
      expect(
        find.descendant(of: hourWheel, matching: find.text('13')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: hourWheel, matching: find.text('15')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: minuteWheel, matching: find.text('29')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: minuteWheel, matching: find.text('31')),
        findsOneWidget,
      );

      // 24 小时制且没有自由文本输入。
      expect(
        find.descendant(of: _picker, matching: find.text('上午')),
        findsNothing,
      );
      expect(
        find.descendant(of: _picker, matching: find.text('下午')),
        findsNothing,
      );
      expect(
        find.descendant(of: _picker, matching: find.text('AM')),
        findsNothing,
      );
      expect(
        find.descendant(of: _picker, matching: find.text('PM')),
        findsNothing,
      );
      expect(
        find.descendant(of: _picker, matching: find.byType(TextField)),
        findsNothing,
      );
      expect(tester.testTextInput.isVisible, isFalse);
      await _cancel(tester);
    },
  );

  testWidgets(
    'paperDateTimeField_confirmCommitsDateAndMinuteTogether_andPreservesUtc',
    (WidgetTester tester) async {
      DateTime? changed;
      await _pumpField(
        tester,
        initial: DateTime.utc(2026, 10, 22, 9, 15, 45, 123, 456),
        onChanged: (DateTime value) => changed = value,
      );
      await _openPicker(tester);

      await tester.tap(
        find.byKey(const Key('paper-date-time-picker-day-2026-10-23')),
      );
      await tester.pumpAndSettle();
      await _stepWheel(tester, _hourWheelKey, 5);
      await _stepWheel(tester, _minuteWheelKey, 15);
      expect(
        find.descendant(of: _picker, matching: find.text('10月23日周五')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: _picker, matching: find.text('14:30')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(_confirmKey));
      await tester.pumpAndSettle();

      expect(_picker, findsNothing);
      expect(changed, DateTime.utc(2026, 10, 23, 14, 30));
      expect(changed?.isUtc, isTrue);
      expect(find.text('2026.10.23 周五 14:30'), findsOneWidget);
    },
  );

  testWidgets('paperDateTimeField_cancelAfterEditing_keepsOriginalValue', (
    WidgetTester tester,
  ) async {
    DateTime? changed;
    final DateTime initial = DateTime(2026, 10, 22, 8, 5, 42, 123, 456);
    await _pumpField(
      tester,
      initial: initial,
      onChanged: (DateTime value) => changed = value,
    );
    await _openPicker(tester);

    await tester.tap(
      find.byKey(const Key('paper-date-time-picker-day-2026-10-23')),
    );
    await tester.pumpAndSettle();
    await _stepWheel(tester, _hourWheelKey, 1);
    await _stepWheel(tester, _minuteWheelKey, 1);
    await _cancel(tester);

    expect(changed, isNull);
    expect(find.text('2026.10.22 周四 08:05'), findsOneWidget);
  });

  testWidgets(
    'paperDateTimeField_yearJump2026To2036_respectsBounds_andCancelKeepsValue',
    (WidgetTester tester) async {
      DateTime? changed;
      await _pumpField(
        tester,
        initial: DateTime.utc(2026, 9, 10, 14, 30),
        firstDate: DateTime.utc(2026, 1, 15),
        lastDate: DateTime.utc(2036, 3, 20),
        onChanged: (DateTime value) => changed = value,
      );
      await _openPicker(tester);
      expect(
        find.descendant(of: _picker, matching: find.text('9月10日周四')),
        findsOneWidget,
      );

      await _openYearPicker(tester);
      await _selectYear(tester, 2036);
      // 年份只用于浏览：选到上限年时夹取到合法末月，日期摘要尚未改变。
      expect(
        find.descendant(of: _picker, matching: find.text('2036年3月')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: _picker, matching: find.text('9月10日周四')),
        findsOneWidget,
      );
      final PaperIconButton nextMonth = tester.widget<PaperIconButton>(
        find.byKey(const Key('paper-date-time-picker-next-month')),
      );
      expect(nextMonth.enabled, isFalse);

      await tester.tap(
        find.byKey(const Key('paper-date-time-picker-day-2036-03-20')),
      );
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: _picker, matching: find.text('3月20日周四')),
        findsOneWidget,
      );
      await _cancel(tester);
      expect(changed, isNull);
      expect(find.text('2026.09.10 周四 14:30'), findsOneWidget);

      // 重新打开并再次跳到 2036，点日期后确定才一次写回。
      await _openPicker(tester);
      await _openYearPicker(tester);
      await _selectYear(tester, 2036);
      await tester.tap(
        find.byKey(const Key('paper-date-time-picker-day-2036-03-20')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(_confirmKey));
      await tester.pumpAndSettle();

      expect(_picker, findsNothing);
      expect(changed, DateTime.utc(2036, 3, 20, 14, 30));
      expect(find.text('2036.03.20 周四 14:30'), findsOneWidget);
    },
  );

  testWidgets(
    'paperDateTimeField_wheelDragsVertically_withOneMinuteGranularity',
    (WidgetTester tester) async {
      await _pumpField(
        tester,
        initial: DateTime.utc(2026, 10, 22, 8, 58),
        onChanged: (_) {},
      );
      await _openPicker(tester);

      await tester.drag(find.byKey(_hourWheelKey), const Offset(0, -96));
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: _picker, matching: find.text('11:58')),
        findsOneWidget,
      );

      // 分钟 58→59 走一格；到 59 后继续向前不越界，00–59 边界可操作。
      await _stepWheel(tester, _minuteWheelKey, 1);
      expect(
        find.descendant(of: _picker, matching: find.text('11:59')),
        findsOneWidget,
      );
      await _stepWheel(tester, _minuteWheelKey, 1);
      expect(
        find.descendant(of: _picker, matching: find.text('11:59')),
        findsOneWidget,
      );
      await _cancel(tester);
    },
  );

  testWidgets('paperDateTimeField_hourAndMinuteEndpoints_stayIn24HourRange', (
    WidgetTester tester,
  ) async {
    await _pumpField(
      tester,
      initial: DateTime.utc(2026, 10, 23, 23, 59),
      onChanged: (_) {},
    );
    await _openPicker(tester);

    expect(
      find.descendant(of: _picker, matching: find.text('23:59')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: find.byKey(_hourWheelKey), matching: find.text('23')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(_minuteWheelKey),
        matching: find.text('59'),
      ),
      findsOneWidget,
    );
    await _stepWheel(tester, _hourWheelKey, 1);
    await _stepWheel(tester, _minuteWheelKey, 1);
    expect(
      find.descendant(of: _picker, matching: find.text('23:59')),
      findsOneWidget,
    );
    await _cancel(tester);
  });

  testWidgets('paperDateTimeField_disabledDoesNotOpenDialogOrWriteBack', (
    WidgetTester tester,
  ) async {
    DateTime? changed;
    await _pumpField(
      tester,
      initial: DateTime.utc(2026, 10, 22, 14, 30),
      enabled: false,
      onChanged: (DateTime value) => changed = value,
    );
    final Finder field = find.byKey(_fieldKey);
    expect(
      tester
          .widget<TextField>(
            find.descendant(of: field, matching: find.byType(TextField)),
          )
          .enabled,
      isFalse,
    );
    await tester.tap(
      find.descendant(of: field, matching: find.byType(TextField)),
      warnIfMissed: false,
    );
    await tester.pumpAndSettle();
    expect(_picker, findsNothing);
    expect(changed, isNull);
  });

  testWidgets('paperDateTimeField_disabledWhileDialogOpen_doesNotWriteBack', (
    WidgetTester tester,
  ) async {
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
              return PaperDateTimeField(
                key: _fieldKey,
                label: '开始日期与时间',
                dateTime: DateTime.utc(2026, 10, 22, 14, 30),
                enabled: value,
                onChanged: (DateTime next) => changed = next,
              );
            },
          ),
        ),
      ),
    );
    await _openPicker(tester);

    enabled.value = false;
    await tester.pump();
    await tester.tap(
      find.byKey(const Key('paper-date-time-picker-day-2026-10-23')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(_confirmKey));
    await tester.pumpAndSettle();

    expect(_picker, findsNothing);
    expect(changed, isNull);
  });

  testWidgets(
    'paperDateTimeField_sixWeekMonthAtTextScale13_keepsConfirmVisibleAndWheels50',
    (WidgetTester tester) async {
      await _pumpField(
        tester,
        initial: DateTime.utc(2026, 8, 10, 14, 30),
        onChanged: (_) {},
        viewport: const Size(390, 844),
        textScale: 1.3,
      );
      await _openPicker(tester);

      expect(
        find.descendant(of: _picker, matching: find.text('2026年8月')),
        findsOneWidget,
      );
      // 2026 年 8 月从周六开始并有 31 天，必须排满六周。
      expect(
        find.byKey(const Key('paper-date-time-picker-day-2026-08-31')),
        findsOneWidget,
      );
      expect(tester.getSize(find.byKey(_hourWheelKey)).height, 50);
      expect(tester.getSize(find.byKey(_minuteWheelKey)).height, 50);

      final Rect confirm = tester.getRect(find.byKey(_confirmKey));
      expect(confirm.top, greaterThanOrEqualTo(0));
      expect(confirm.bottom, lessThanOrEqualTo(844));
      expect(tester.takeException(), isNull);
      await _cancel(tester);
    },
  );

  testWidgets(
    'paperDateTimeField_narrowShortDialogScrollsContent_butKeepsWheelAndActions',
    (WidgetTester tester) async {
      await _pumpField(
        tester,
        initial: DateTime.utc(2026, 8, 10, 14, 30),
        onChanged: (_) {},
        viewport: const Size(330, 560),
        textScale: 1.3,
      );
      await _openPicker(tester);

      expect(tester.getSize(find.byKey(_hourWheelKey)).height, 50);
      expect(tester.getSize(find.byKey(_minuteWheelKey)).height, 50);
      final Rect cancel = tester.getRect(find.byKey(_cancelKey));
      final Rect confirm = tester.getRect(find.byKey(_confirmKey));
      expect(cancel.top, greaterThanOrEqualTo(0));
      expect(confirm.bottom, lessThanOrEqualTo(560));
      expect(tester.takeException(), isNull);

      // 内容超出时只滚弹窗内容；滚到双轮后仍可触摸改分钟，底部动作不动。
      await tester.drag(
        find.byKey(const Key('paper-date-time-picker-month')),
        const Offset(0, -160),
      );
      await tester.pumpAndSettle();
      final Rect hourWheel = tester.getRect(find.byKey(_hourWheelKey));
      final Rect minuteWheel = tester.getRect(find.byKey(_minuteWheelKey));
      expect(hourWheel.top, greaterThanOrEqualTo(0));
      expect(minuteWheel.bottom, lessThanOrEqualTo(560));
      await _stepWheel(tester, _minuteWheelKey, 1);
      expect(
        find.descendant(of: _picker, matching: find.text('14:31')),
        findsOneWidget,
      );
      expect(tester.getRect(find.byKey(_confirmKey)), confirm);
      await _cancel(tester);
    },
  );

  test('applySelectedDateTime_clearsSubMinuteParts_andKeepsWallClockZone', () {
    expect(
      applySelectedDateTime(
        DateTime.utc(2026, 10, 22, 14, 30, 45, 123, 456),
        DateTime.utc(2026, 10, 23),
        16,
        5,
      ),
      DateTime.utc(2026, 10, 23, 16, 5),
    );
    final DateTime local = applySelectedDateTime(
      DateTime(2026, 10, 22, 14, 30, 45, 123, 456),
      DateTime(2026, 10, 23),
      0,
      0,
    );
    expect(local, DateTime(2026, 10, 23));
    expect(local.isUtc, isFalse);
    expect(
      () =>
          applySelectedDateTime(DateTime.utc(2026), DateTime.utc(2026), 24, 0),
      throwsArgumentError,
    );
    expect(
      () =>
          applySelectedDateTime(DateTime.utc(2026), DateTime.utc(2026), 0, 60),
      throwsArgumentError,
    );
  });
}
