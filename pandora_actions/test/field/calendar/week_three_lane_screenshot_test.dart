import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/task_status.dart';
import 'package:pandora_actions/field/features/calendar/calendar_metrics.dart';
import 'package:pandora_actions/field/features/calendar/calendar_models.dart';
import 'package:pandora_actions/field/features/person_calendar/field_person_calendar_page.dart';
import 'package:pandora_actions/shared/people_lookup/people_lookup_repository.dart';

import 'calendar_test_support.dart';
import 'calendar_visual_support.dart';
import '../person_calendar/support/person_calendar_support.dart';

const String outputDir = '.cache/refine-week-three-lane-overlap';
final DateTime selectedDay = DateTime.utc(2026, 10, 15);

List<CalendarTask> threeLaneTasks() => <CalendarTask>[
  calendarTask(
    'long-a',
    'A 版本发布',
    DateTime.utc(2026, 10, 15, 9),
    end: DateTime.utc(2026, 10, 15, 18),
    status: TaskStatus.ongoing,
    tagColorHex: '#AABBCC',
  ),
  calendarTask(
    'long-b',
    'B 联调验收',
    DateTime.utc(2026, 10, 15, 10),
    end: DateTime.utc(2026, 10, 15, 18),
    status: TaskStatus.ongoing,
    tagColorHex: '#D98B83',
  ),
  calendarTask(
    'long-c',
    'C 复核',
    DateTime.utc(2026, 10, 15, 10),
    end: DateTime.utc(2026, 10, 15, 18),
    status: TaskStatus.ongoing,
    tagColorHex: '#A9B96C',
  ),
  calendarTask(
    'local-d',
    'D 需求评审',
    DateTime.utc(2026, 10, 15, 11),
    end: DateTime.utc(2026, 10, 15, 12),
    status: TaskStatus.closed,
    tagColorHex: '#AF8DBC',
  ),
  calendarTask(
    'local-e',
    'E 客户沟通',
    DateTime.utc(2026, 10, 15, 14),
    end: DateTime.utc(2026, 10, 15, 14, 30),
    status: TaskStatus.ongoing,
    tagColorHex: '#7299C4',
  ),
  calendarTask(
    'local-f',
    'F 发布检查',
    DateTime.utc(2026, 10, 15, 14),
    end: DateTime.utc(2026, 10, 15, 14, 30),
    status: TaskStatus.closed,
    tagColorHex: '#AF8DBC',
  ),
];

Future<GlobalKey> pumpWeekScreenshot(WidgetTester tester) async {
  final GlobalKey key = await pumpCalendarVisual(
    tester,
    config: CalendarVisualConfig(
      size: const Size(390, 844),
      dark: false,
      textScale: 1,
      businessToday: selectedDay,
    ),
    repository: FakeCalendarRepository(threeLaneTasks()),
  );
  final Finder dayCell = find.byKey(CalendarKeys.dayCell(selectedDay));
  await tester.ensureVisible(dayCell);
  final Rect cellRect = tester.getRect(dayCell);
  await tester.tapAt(cellRect.topLeft + const Offset(8, 8));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump();
  return key;
}

Future<GlobalKey> pumpPersonWeekScreenshot(WidgetTester tester) async {
  const Size size = Size(390, 844);
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final GlobalKey key = GlobalKey();
  await tester.pumpWidget(
    RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        home: MediaQuery(
          data: const MediaQueryData(
            size: size,
            devicePixelRatio: 1,
            padding: EdgeInsets.only(top: 24),
            viewPadding: EdgeInsets.only(top: 24),
          ),
          child: Scaffold(
            body: FieldPersonCalendarPage(
              personId: '77',
              person: const LookupPerson(
                id: '77',
                name: '林知远',
                username: 'zhiyuan.lin',
                position: '员工',
              ),
              calendarRepository: FakeCalendarRepository(threeLaneTasks()),
              journalMonthRepository: FakePersonJournalRepository(),
              overviewRepository: FakePersonOverviewRepository(
                overview: sampleOverview(
                  completed: 21,
                  executable: 24,
                  name: '林知远',
                  phone: '13800002026',
                  email: 'zhiyuan.lin@pandora.example',
                ),
              ),
              onOpenJournal: (_) {},
              onOpenTask: (_) {},
              clock: fixedClock(selectedDay),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 24));
  await tester.pumpAndSettle();
  await tester.tap(
    find.byKey(const ValueKey<String>('person-calendar-mode-week')),
  );
  await tester.pumpAndSettle();
  return key;
}

Future<void> captureRootPng(WidgetTester tester, String fileName) async {
  final RenderView view = tester.binding.renderViews.first;
  final ContainerLayer? layer = view.debugLayer;
  if (layer is! OffsetLayer) {
    throw StateError('根渲染层不是 OffsetLayer：$fileName');
  }
  await tester.runAsync(() async {
    final ui.Image image = await layer.toImage(
      Offset.zero & view.size,
      pixelRatio: 2,
    );
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) throw StateError('截图编码失败：$fileName');
      final Directory root = _repositoryRoot();
      final Directory output = Directory('${root.path}/$outputDir')
        ..createSync(recursive: true);
      File('${output.path}/$fileName')
          .writeAsBytesSync(data.buffer.asUint8List(), flush: true);
    } finally {
      image.dispose();
    }
  });
}

Directory _repositoryRoot() {
  Directory current = Directory.current.absolute;
  while (true) {
    final bool hasPackage = File('${current.path}/pandora_actions/pubspec.yaml')
        .existsSync();
    final bool hasCi = File('${current.path}/scripts/ci/run_checks.py')
        .existsSync();
    if (hasPackage && hasCi) return current;
    final Directory parent = current.parent;
    if (parent.path == current.path) {
      throw StateError('找不到仓库根目录');
    }
    current = parent;
  }
}

void main() {
  setUpAll(loadNotoSansScForTests);

  testWidgets('weekThreeLane_captureMainWeekAndPopover', (tester) async {
    final GlobalKey key = await pumpWeekScreenshot(tester);
    expect(
      find.byKey(CalendarKeys.weekOverlapBlock(selectedDay, 11 * 60)),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(CalendarKeys.weekOverlapBlock(selectedDay, 11 * 60)),
        matching: find.text('+4'),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    await captureCalendarPngTo(
      tester,
      key,
      outputDir,
      'main-week-three-lane-390x844.png',
    );

    expect(
      find.byKey(CalendarKeys.weekTaskPiece('long-c', selectedDay, 10 * 60)),
      findsOneWidget,
    );
    expect(
      find.byKey(CalendarKeys.weekTaskPiece('long-c', selectedDay, 12 * 60)),
      findsOneWidget,
    );
    expect(
      find.byKey(
        CalendarKeys.weekTaskPiece('long-c', selectedDay, 14 * 60 + 30),
      ),
      findsOneWidget,
    );

    await tester.tap(
      find.byKey(CalendarKeys.weekOverlapBlock(selectedDay, 11 * 60)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(find.byKey(CalendarKeys.weekOverlapPopover), findsOneWidget);
    expect(tester.takeException(), isNull);
    await captureRootPng(tester, 'main-week-overlap-popover-390x844.png');
  });

  testWidgets('weekThreeLane_capturePersonCompactWeek', (tester) async {
    final GlobalKey key = await pumpPersonWeekScreenshot(tester);
    expect(
      tester.getSize(find.byKey(const Key('person-calendar-card'))).height,
      396,
    );
    expect(
      find.byKey(CalendarKeys.weekOverlapBlock(selectedDay, 11 * 60)),
      findsOneWidget,
    );
    expect(
      find.byKey(CalendarKeys.weekOverlapBlock(selectedDay, 14 * 60)),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    await captureCalendarPngTo(
      tester,
      key,
      outputDir,
      'person-detail-week-three-lane-390x844.png',
    );
  });
}
