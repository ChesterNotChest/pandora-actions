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

  http.Response page() => http.Response(
    jsonEncode({
      'success': true,
      'data': {'items': [], 'page': 0, 'size': 100, 'total': 0, 'last': true},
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
      return fail
          ? errorResponse(503, code: 'UNAVAILABLE', message: '稍后重试')
          : page();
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
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
