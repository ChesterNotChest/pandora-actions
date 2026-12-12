import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:pandora_actions/field/features/calendar/api/calendar_api_repository.dart';

import '../../api_field/support.dart';
import 'calendar_test_support.dart';

void main() {
  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
  }

  http.Response page({bool task = false}) => http.Response(
    jsonEncode({
      'success': true,
      'data': {
        'items': task
            ? [
                {
                  'id': 1,
                  'name': '重试恢复任务',
                  'status': 'IN_PROGRESS',
                  'startTime': '2026-09-15T01:00:00.000Z',
                  'endTime': '2026-09-15T02:00:00.000Z',
                  'creatorId': 42,
                },
              ]
            : [],
        'page': 0,
        'size': 100,
        'total': task ? 1 : 0,
        'last': true,
      },
    }),
    200,
    headers: {'content-type': 'application/json', 'etag': '"calendar"'},
  );

  testWidgets('进入返回不发If-None-Match', (tester) async {
    final headers = <String?>[];
    final harness = FieldApiTestHarness((request) async {
      headers.add(request.headers['If-None-Match']);
      return page();
    });
    addTearDown(harness.dispose);
    await pumpCalendarPage(
      tester,
      repository: CalendarApiRepository(await harness.build()),
    );
    await settle(tester);
    expect(headers, isNotEmpty);
    expect(headers.every((value) => value == null), isTrue);
    await tester.tap(find.byKey(const ValueKey<String>('calendar-mode-week')));
    await settle(tester);
    headers.clear();
    await tester.tap(find.byKey(const ValueKey<String>('calendar-mode-month')));
    await settle(tester);
    expect(headers, isNotEmpty);
    expect(headers.every((value) => value == null), isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('数据区重试发普通GET', (tester) async {
    var fail = true;
    final headers = <String?>[];
    final harness = FieldApiTestHarness((request) async {
      headers.add(request.headers['If-None-Match']);
      if (fail) return errorResponse(503, code: 'UNAVAILABLE', message: '稍后重试');
      if (request.headers['If-None-Match'] != null) {
        return http.Response('', 304);
      }
      return page(task: true);
    });
    addTearDown(harness.dispose);
    await pumpCalendarPage(
      tester,
      repository: CalendarApiRepository(await harness.build()),
    );
    await settle(tester);
    expect(find.text('重新读取'), findsWidgets);
    headers.clear();
    fail = false;
    await tester.tap(find.text('重新读取').first);
    await settle(tester);
    expect(headers, isNotEmpty);
    expect(headers.every((value) => value == null), isTrue);
    expect(find.text('重新读取'), findsNothing);
    expect(find.textContaining('重试恢复任务'), findsWidgets);
    headers.clear();
    await tester.pump(const Duration(seconds: 16));
    await settle(tester);
    expect(headers, contains('"calendar"'));
    expect(find.textContaining('重试恢复任务'), findsWidgets);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('下拉手势发普通GET', (tester) async {
    final headers = <String?>[];
    final harness = FieldApiTestHarness((request) async {
      headers.add(request.headers['If-None-Match']);
      return page();
    });
    addTearDown(harness.dispose);
    await pumpCalendarPage(
      tester,
      repository: CalendarApiRepository(await harness.build()),
    );
    await settle(tester);
    headers.clear();
    final surface = find.byKey(const Key('calendar-period-swipe'));
    final origin = tester.getTopLeft(surface) + const Offset(2, 2);
    await tester.dragFrom(origin, const Offset(0, 220));
    await settle(tester);
    expect(headers, isNotEmpty);
    expect(headers.every((value) => value == null), isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
