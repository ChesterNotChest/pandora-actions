import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/calendar/calendar_controller.dart';
import 'package:pandora_actions/field/features/calendar/calendar_period_transition.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/field/pages/field_calendar_page.dart';
import 'package:pandora_actions/field/navigation/field_page_visibility.dart';

import 'calendar_test_support.dart';

void main() {
  /// 页面相对正文视口顶部的纵向位置：落位时为 0。
  double pageTop(WidgetTester tester, Finder page) =>
      tester.getRect(page).top -
      tester.getRect(find.byKey(const Key('calendar-period-swipe'))).top;

  testWidgets('翻页中页面被覆盖后立即返回，目标页已落位且无残留旧页', (tester) async {
    // 月视图整页纵向翻月：视口取高屏，避免 6 周月在格内先吃掉纵向手势。
    tester.view.physicalSize = const Size(500, 1340);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final visibility = FieldPageVisibilityController(visible: true);
    addTearDown(visibility.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: ValueListenableBuilder<bool>(
          valueListenable: visibility.visible,
          child: FieldCalendarPage(
            repository: FakeCalendarRepository(),
            clock: fixedClock(defaultBusinessToday),
          ),
          builder: (context, visible, child) => FieldPageScope(
            controller: visibility,
            isVisible: visible,
            child: child!,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.drag(
      find.byKey(const Key('calendar-period-swipe')),
      const Offset(0, -160),
    );
    await tester.pump();
    final target = find.byKey(
      CalendarPeriodKeys.page(CalendarLevel.month, DateTime(2026, 10)),
    );
    expect(pageTop(tester, target), greaterThan(0));
    visibility.markHidden();
    await tester.pump();
    visibility.markVisible();
    await tester.pump();
    expect(pageTop(tester, target), closeTo(0, 1));
    expect(
      find.byKey(
        CalendarPeriodKeys.page(CalendarLevel.month, DateTime(2026, 9)),
      ),
      findsNothing,
    );
    await disposeCalendarPage(tester);
  });

  testWidgets('动画途中开启减少动画立即落位，不保留滑行中间帧', (tester) async {
    tester.view.physicalSize = const Size(500, 1340);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final setting = ValueNotifier<bool>(false);
    addTearDown(setting.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        builder: (context, child) => ValueListenableBuilder<bool>(
          valueListenable: setting,
          builder: (context, disabled, _) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: disabled),
            child: child!,
          ),
        ),
        home: FieldCalendarPage(
          repository: FakeCalendarRepository(),
          clock: fixedClock(defaultBusinessToday),
        ),
      ),
    );
    await tester.pump();
    await tester.drag(
      find.byKey(const Key('calendar-period-swipe')),
      const Offset(0, -160),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    final target = find.byKey(
      CalendarPeriodKeys.page(CalendarLevel.month, DateTime(2026, 10)),
    );
    expect(pageTop(tester, target), greaterThan(0));
    setting.value = true;
    await tester.pump();
    expect(pageTop(tester, target), closeTo(0, 1));
    expect(
      find.text(AppDate.month(DateTime(2026, 9))),
      findsNothing,
      reason: '页眉的旧日期过渡也应立即结束',
    );
    expect(
      find.byKey(
        CalendarPeriodKeys.page(CalendarLevel.month, DateTime(2026, 9)),
      ),
      findsNothing,
    );
    await disposeCalendarPage(tester);
  });

  testWidgets('抬手开始翻页时旧页面续接跟手位置，不跳回起点', (tester) async {
    await pumpCalendarPage(tester, repository: FakeCalendarRepository());
    final oldPage = find.byKey(
      CalendarPeriodKeys.page(CalendarLevel.month, DateTime(2026, 9)),
    );
    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(const Key('calendar-period-swipe'))),
    );
    await gesture.moveBy(const Offset(0, -30));
    await tester.pump();
    await gesture.moveBy(const Offset(0, -90));
    await tester.pump();
    final double beforeRelease = pageTop(tester, oldPage);
    expect(beforeRelease, lessThan(-50));
    await gesture.up();
    await tester.pump();
    expect(
      pageTop(tester, oldPage),
      closeTo(beforeRelease, 1),
      reason: '跟手位移必须在抬手后同一帧继续，不能先归零再启动滑入',
    );
    await tester.pump(const Duration(milliseconds: 400));
    await disposeCalendarPage(tester);
  });
}
