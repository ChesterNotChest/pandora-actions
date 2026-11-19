import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/daily_plans/daily_plan_models.dart';

import 'page_support.dart';
import 'support.dart';

final DateTime _novWeek = DateTime.utc(2026, 11, 2);
final DateTime _octWeek = DateTime.utc(2026, 10, 26);

DailyPlan _span(
  int id,
  DateTime startWall,
  DateTime endWall, {
  String? content,
}) => DailyPlan(
  id: id,
  content: content ?? '事项 $id',
  startInstant: testBusinessTime.toInstant(startWall),
  endInstant: testBusinessTime.toInstant(endWall),
);

Finder _segment(int id, DateTime weekStart, int startColumn) =>
    find.byKey(DailyPlansKeys.barSegment(id, weekStart, startColumn));

Finder _day(DateTime day) => find.byKey(DailyPlansKeys.dayTarget(day));

Future<TestGesture> _longPress(WidgetTester tester, Finder source) async {
  final TestGesture gesture = await tester.startGesture(
    tester.getCenter(source),
  );
  await tester.pump(kLongPressTimeout + const Duration(milliseconds: 80));
  return gesture;
}

Future<void> _release(
  WidgetTester tester,
  TestGesture gesture,
  Offset target,
) async {
  await gesture.moveTo(target);
  await tester.pump(const Duration(milliseconds: 80));
  await gesture.up();
  await tester.pump(const Duration(milliseconds: 200));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('同周跨天渲染一条连续条并可点击编辑', (WidgetTester tester) async {
    await pumpDailySection(
      tester,
      repository: FakeDailyPlansRepository(
        plans: <DailyPlan>[
          _span(
            1,
            DateTime.utc(2026, 11, 3, 9),
            DateTime.utc(2026, 11, 5, 18),
            content: '跨天整理',
          ),
        ],
      ),
    );

    final Finder segment = _segment(1, _novWeek, 1);
    expect(segment, findsOneWidget);
    expect(find.byKey(DailyPlansKeys.bar(1)), findsOneWidget);

    final Rect tue = tester.getRect(_day(DateTime.utc(2026, 11, 3)));
    final Rect bar = tester.getRect(segment);
    expect(bar.left, closeTo(tue.left + 1, .01));
    expect(bar.width, closeTo(tue.width * 3 - 2, .01));
    expect(bar.top, closeTo(tue.top + 38, .01));
    expect(bar.height, closeTo(28, .01));

    await tester.tap(segment);
    await tester.pumpAndSettle();
    expect(find.byKey(DailyPlansKeys.editor), findsOneWidget);
    expect(find.text('跨天整理'), findsWidgets);
  });

  testWidgets('跨周跨月两个周段各自覆盖本周且可编辑', (WidgetTester tester) async {
    await pumpDailySection(
      tester,
      repository: FakeDailyPlansRepository(
        plans: <DailyPlan>[
          _span(
            1,
            DateTime.utc(2026, 10, 30, 9),
            DateTime.utc(2026, 11, 3, 18),
            content: '跨月复盘',
          ),
        ],
      ),
    );

    final Finder firstWeek = _segment(1, _octWeek, 4);
    final Finder secondWeek = _segment(1, _novWeek, 0);
    expect(firstWeek, findsOneWidget);
    expect(secondWeek, findsOneWidget);
    expect(find.byKey(DailyPlansKeys.bar(1)), findsNWidgets(2));

    final Rect friday = tester.getRect(_day(DateTime.utc(2026, 10, 30)));
    final Rect sunday = tester.getRect(_day(DateTime.utc(2026, 11, 1)));
    final Rect monday = tester.getRect(_day(DateTime.utc(2026, 11, 2)));
    final Rect firstRect = tester.getRect(firstWeek);
    final Rect secondRect = tester.getRect(secondWeek);

    expect(firstRect.left, closeTo(friday.left + 1, .01));
    expect(firstRect.width, closeTo(friday.width * 3 - 2, .01));
    expect(firstRect.bottom, lessThanOrEqualTo(sunday.bottom + .01));
    expect(secondRect.left, closeTo(monday.left + 1, .01));
    expect(secondRect.width, closeTo(monday.width * 2 - 2, .01));
    expect(secondRect.top, greaterThanOrEqualTo(monday.top - .01));
    expect(secondRect.top, greaterThan(firstRect.bottom));

    await tester.tap(secondWeek);
    await tester.pumpAndSettle();
    expect(find.byKey(DailyPlansKeys.editor), findsOneWidget);
    expect(find.text('跨月复盘'), findsWidgets);
  });

  testWidgets('重叠跨天条分轨不互盖且+3只列真正隐藏项', (WidgetTester tester) async {
    await pumpDailySection(
      tester,
      repository: FakeDailyPlansRepository(
        plans: <DailyPlan>[
          _span(
            1,
            DateTime.utc(2026, 11, 3, 9),
            DateTime.utc(2026, 11, 5, 18),
            content: '跨天主项',
          ),
          _span(
            2,
            DateTime.utc(2026, 11, 3, 8, 30),
            DateTime.utc(2026, 11, 4, 18),
            content: '并行确认',
          ),
          _span(
            3,
            DateTime.utc(2026, 11, 5, 10),
            DateTime.utc(2026, 11, 5, 18),
            content: '单日可见',
          ),
          _span(
            4,
            DateTime.utc(2026, 11, 5, 11),
            DateTime.utc(2026, 11, 5, 18),
            content: '隐藏一',
          ),
          _span(
            5,
            DateTime.utc(2026, 11, 5, 12),
            DateTime.utc(2026, 11, 5, 18),
            content: '隐藏二',
          ),
          _span(
            6,
            DateTime.utc(2026, 11, 5, 13),
            DateTime.utc(2026, 11, 5, 18),
            content: '隐藏三',
          ),
        ],
      ),
    );

    final Rect spanRect = tester.getRect(_segment(1, _novWeek, 1));
    final Rect parallelRect = tester.getRect(_segment(2, _novWeek, 1));
    expect(spanRect.overlaps(parallelRect), isFalse, reason: '重叠事项分轨不互盖');
    expect(
      spanRect.left < parallelRect.right && parallelRect.left < spanRect.right,
      isTrue,
    );

    expect(find.byKey(DailyPlansKeys.bar(4)), findsNothing);
    expect(find.byKey(DailyPlansKeys.bar(5)), findsNothing);
    expect(find.byKey(DailyPlansKeys.bar(6)), findsNothing);
    expect(find.text('+3'), findsOneWidget);

    await tester.tap(
      find.byKey(DailyPlansKeys.hiddenHint(DateTime.utc(2026, 11, 5))),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(DailyPlansKeys.hiddenMenu), findsOneWidget);
    for (int id in <int>[4, 5, 6]) {
      expect(find.byKey(DailyPlansKeys.hiddenItem(id)), findsOneWidget);
    }
    expect(find.byKey(DailyPlansKeys.hiddenItem(1)), findsNothing);
    expect(find.byKey(DailyPlansKeys.hiddenItem(3)), findsNothing);
  });

  testWidgets('起始日被更强事项占满时条从首个可见日开始且浮窗准确', (WidgetTester tester) async {
    await pumpDailySection(
      tester,
      repository: FakeDailyPlansRepository(
        plans: <DailyPlan>[
          _span(
            1,
            DateTime.utc(2026, 11, 3, 9),
            DateTime.utc(2026, 11, 5, 18),
            content: '后出现事项',
          ),
          _span(
            2,
            DateTime.utc(2026, 11, 2, 8),
            DateTime.utc(2026, 11, 3, 18),
            content: '周一第一条',
          ),
          _span(
            3,
            DateTime.utc(2026, 11, 2, 9),
            DateTime.utc(2026, 11, 3, 18),
            content: '周一第二条',
          ),
        ],
      ),
    );

    final Finder visibleSegment = _segment(1, _novWeek, 2);
    expect(visibleSegment, findsOneWidget);
    expect(_segment(1, _novWeek, 1), findsNothing);
    expect(find.byKey(DailyPlansKeys.bar(1)), findsOneWidget);

    final Rect tuesday = tester.getRect(_day(DateTime.utc(2026, 11, 3)));
    final Rect wednesday = tester.getRect(_day(DateTime.utc(2026, 11, 4)));
    final Rect spanRect = tester.getRect(visibleSegment);
    expect(spanRect.width, closeTo(tuesday.width * 2 - 2, .01));
    expect(spanRect.left, closeTo(wednesday.left + 1, .01));
    expect(spanRect.left, greaterThanOrEqualTo(tuesday.right - .01));
    expect(find.text('+1'), findsOneWidget);

    await tester.tap(
      find.byKey(DailyPlansKeys.hiddenHint(DateTime.utc(2026, 11, 3))),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(DailyPlansKeys.hiddenItem(1)), findsOneWidget);
    expect(find.byKey(DailyPlansKeys.hiddenItem(2)), findsNothing);
    expect(find.byKey(DailyPlansKeys.hiddenItem(3)), findsNothing);
  });

  testWidgets('长按跨天条拖动保留开始时刻、结束时刻与跨度', (WidgetTester tester) async {
    final DailyPlan plan = _span(
      1,
      DateTime.utc(2026, 11, 3, 14, 30, 45, 123),
      DateTime.utc(2026, 11, 5, 16, 15),
      content: '拖动跨天',
    );
    final FakeDailyPlansRepository repository = FakeDailyPlansRepository(
      plans: <DailyPlan>[plan],
    );
    await pumpDailySection(tester, repository: repository);

    final TestGesture gesture = await _longPress(
      tester,
      _segment(1, _novWeek, 1),
    );
    await _release(
      tester,
      gesture,
      tester.getCenter(_day(DateTime.utc(2026, 11, 6))),
    );

    expect(repository.updates, hasLength(1));
    expect(repository.plans, hasLength(1));
    final DailyPlan moved = repository.plans.single;
    final DateTime startWall = testBusinessTime.toWall(moved.startInstant);
    final DateTime endWall = testBusinessTime.toWall(moved.endInstant);
    expect(
      DateTime.utc(startWall.year, startWall.month, startWall.day),
      DateTime.utc(2026, 11, 6),
    );
    expect(startWall.hour, 14);
    expect(startWall.minute, 30);
    expect(startWall.second, 45);
    expect(startWall.millisecond, 123);
    expect(
      DateTime.utc(endWall.year, endWall.month, endWall.day),
      DateTime.utc(2026, 11, 8),
    );
    expect(endWall.hour, 16);
    expect(endWall.minute, 15);
    expect(
      DateTime.utc(endWall.year, endWall.month, endWall.day)
          .difference(
            DateTime.utc(startWall.year, startWall.month, startWall.day),
          )
          .inDays,
      2,
    );
    expect(find.byKey(DailyPlansKeys.bar(1)), findsOneWidget);
  });
}
