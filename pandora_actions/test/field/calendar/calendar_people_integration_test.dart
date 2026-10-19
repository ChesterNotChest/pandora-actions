import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/calendar/api/calendar_api_repository.dart';
import 'package:pandora_actions/field/features/calendar/calendar_metrics.dart';

import '../../api_field/support.dart';
import 'calendar_test_support.dart';
import 'calendar_visual_support.dart';

void main() {
  setUpAll(loadNotoSansScForTests);

  for (final bool dark in <bool>[false, true]) {
    testWidgets('真实适配器到日视图人员显示，${dark ? '暗色' : '浅色'} 360 宽 1.3 字号', (
      tester,
    ) async {
      final Map<String, Object?> summary = <String, Object?>{
        'id': 1,
        'name': '客户现场需求复盘',
        'creatorId': 7,
        'status': 'IN_PROGRESS',
        'startTime': '2026-10-19T09:00:00',
        'endTime': '2026-10-19T18:00:00',
      };
      final harness = FieldApiTestHarness((request) async {
        if (request.url.path == '/api/tasks') {
          return jsonResponse(<String, Object?>{
            'items': <Object?>[summary],
            'page': 0,
            'size': 100,
            'total': 1,
            'last': true,
          });
        }
        if (request.url.path == '/api/tasks/1') {
          return jsonResponse(<String, Object?>{
            ...summary,
            'assigneeIds': <int>[8],
          });
        }
        if (request.url.path == '/api/users/7') {
          return jsonResponse(<String, Object?>{'userId': 7, 'realName': '李维'});
        }
        if (request.url.path == '/api/users/8') {
          return jsonResponse(<String, Object?>{
            'userId': 8,
            'realName': '苏文岚',
          });
        }
        fail('Unexpected request ${request.url}');
      });
      final repository = CalendarApiRepository(await harness.build());
      addTearDown(harness.dispose);
      final GlobalKey shot = await pumpCalendarVisual(
        tester,
        config: CalendarVisualConfig(
          size: const Size(360, 800),
          dark: dark,
          textScale: 1.3,
          businessToday: DateTime(2026, 10, 19),
        ),
        repository: repository,
      );
      final day = DateTime(2026, 10, 19);
      final Rect cell = tester.getRect(find.byKey(CalendarKeys.dayCell(day)));
      await tester.tapAt(cell.topLeft + const Offset(8, 8));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.byKey(CalendarKeys.weekDayHeader(day)));
      await tester.pump(const Duration(milliseconds: 400));
      for (
        int i = 0;
        i < 25 && find.text('发起 李维 · 接收 苏文岚').evaluate().isEmpty;
        i++
      ) {
        await tester.pump(const Duration(milliseconds: 20));
      }
      expect(find.text('发起 李维 · 接收 苏文岚'), findsOneWidget);
      expect(find.textContaining('姓名未提供'), findsNothing);
      expect(find.textContaining('接收 未提供'), findsNothing);
      expect(find.textContaining('ID 7'), findsNothing);
      expect(tester.takeException(), isNull);
      await captureCalendarPng(
        tester,
        shot,
        'people-aligned-360-1.3-${dark ? 'dark' : 'light'}.png',
      );
      await disposeCalendarPage(tester);
    });
  }
}
