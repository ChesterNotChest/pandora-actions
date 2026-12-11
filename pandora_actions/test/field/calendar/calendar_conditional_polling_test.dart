import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pandora_actions/core/api/backend_api.dart';
import 'package:pandora_actions/core/ui/field_page_frame.dart';
import 'package:pandora_actions/field/api/backend_api_field_api.dart';
import 'package:pandora_actions/field/features/calendar/api/calendar_api_repository.dart';
import 'package:pandora_actions/field/features/calendar/calendar_controller.dart';
import 'package:pandora_actions/field/features/calendar/calendar_continuous_month_view.dart';
import 'package:pandora_actions/field/features/calendar/calendar_metrics.dart';
import 'package:pandora_actions/field/features/calendar/calendar_models.dart';
import 'package:pandora_actions/field/features/calendar/calendar_repository.dart';

import 'calendar_test_support.dart';
import '../../api_field/support.dart';
import '../../core/auth/fakes.dart';

class _PollingRepository extends FakeCalendarRepository {
  _PollingRepository()
    : super([calendarTask('1', '原任务', defaultBusinessToday)]);
  final intents = <bool>[];
  bool unchanged = false;

  @override
  Future<CalendarTaskPage> readTasks(
    CalendarQuery query, {
    bool conditional = false,
  }) async {
    intents.add(conditional);
    final page = await super.readTasks(query, conditional: conditional);
    return CalendarTaskPage(
      tasks: page.tasks,
      hasMore: page.hasMore,
      total: page.total,
      notModified: conditional && unchanged,
    );
  }
}

class _PartialFailureRepository implements FieldCalendarRepository {
  bool failSecondPage = false;
  bool cachedNewPage = false;
  Completer<void>? secondPageGate;
  int laterPageCalls = 0;

  @override
  Future<CalendarTaskPage> readTasks(
    CalendarQuery query, {
    bool conditional = false,
  }) async {
    if (query.offset == 0) {
      if (conditional && failSecondPage) cachedNewPage = true;
      return CalendarTaskPage(
        tasks: [
          calendarTask(
            '1',
            cachedNewPage ? '缓存的新任务' : '原任务',
            defaultBusinessToday,
          ),
        ],
        hasMore: true,
        notModified: conditional && !failSecondPage,
      );
    }
    if (query.offset > query.limit) laterPageCalls++;
    final gate = secondPageGate;
    if (conditional && gate != null) {
      await gate.future;
      return const CalendarTaskPage(tasks: [], hasMore: true);
    }
    if (conditional && failSecondPage) {
      throw const CalendarFailure(CalendarFailureKind.timeout, 'timeout');
    }
    return CalendarTaskPage(
      tasks: const [],
      hasMore: false,
      notModified: conditional,
    );
  }
}

void main() {
  test('混合200304组成完整范围', () async {
    var polling = false;
    final requests = <String>[];
    final harness = FieldApiTestHarness((request) async {
      final page = int.parse(request.url.queryParameters['page']!);
      final etag = request.headers['If-None-Match'];
      requests.add('$page:$etag');
      if (polling && page == 0) return http.Response('', 304);
      final ids = page == 0 ? [1, 2] : [polling ? 4 : 3];
      return http.Response(
        jsonEncode({
          'success': true,
          'data': {
            'items': ids
                .map(
                  (id) => {
                    'id': id,
                    'name': '任务$id',
                    'status': 'IN_PROGRESS',
                    'startTime': '2026-09-15T01:00:00.000Z',
                    'endTime': '2026-09-15T02:00:00.000Z',
                    'creatorId': 42,
                  },
                )
                .toList(),
            'page': page,
            'size': 2,
            'total': 3,
            'last': page == 1,
          },
        }),
        200,
        headers: {
          'content-type': 'application/json',
          'etag': '"page$page-${polling ? 2 : 1}"',
        },
      );
    });
    final controller = CalendarController(
      repository: CalendarApiRepository(await harness.build()),
      clock: fixedClock(defaultBusinessToday),
      rangePageSize: 2,
    );
    addTearDown(() {
      controller.dispose();
      harness.dispose();
    });
    await controller.refresh();
    expect(controller.rangeTasks.map((t) => t.id).toSet(), {'1', '2', '3'});
    polling = true;
    expect(await controller.poll(), isTrue);
    expect(controller.rangeTasks.map((t) => t.id).toSet(), {'1', '2', '4'});
    expect(requests, ['0:null', '1:null', '0:"page0-1"', '1:"page1-1"']);
  });

  test('轮询在途主动刷新仍发起完整GET，迟到304不回放', () async {
    final oldResponse = Completer<http.Response>();
    final started = Completer<void>();
    final headers = <String?>[];
    final client = MockClient((request) async {
      headers.add(request.headers['If-None-Match']);
      if (headers.length == 2) {
        started.complete();
        return oldResponse.future;
      }
      if (headers.length == 4) return http.Response('', 304);
      final id = headers.length == 1 ? 1 : 2;
      return http.Response(
        jsonEncode({
          'success': true,
          'data': {
            'items': [
              {
                'id': id,
                'name': '任务$id',
                'status': 'IN_PROGRESS',
                'startTime': '2026-09-15T01:00:00.000Z',
                'endTime': '2026-09-15T02:00:00.000Z',
                'creatorId': 42,
              },
            ],
            'page': 0,
            'size': 100,
            'total': 1,
            'last': true,
          },
        }),
        200,
        headers: {'content-type': 'application/json', 'etag': '"v$id"'},
      );
    });
    final backend = BackendApi(
      baseUrl: Uri.parse('https://example.test'),
      token: () => 'a',
      httpClient: client,
    );
    final api = BackendApiFieldApi.forBackground(
      backend: backend,
      currentUserId: () => '42',
    );
    final controller = CalendarController(
      repository: CalendarApiRepository(api),
      clock: fixedClock(defaultBusinessToday),
    );
    addTearDown(() {
      controller.dispose();
      backend.close();
      client.close();
    });
    await controller.refresh();
    controller.selectDay(DateTime.utc(2026, 9, 16));
    final oldPoll = controller.poll();
    await started.future;
    await controller.refresh();
    expect(controller.rangeTasks.single.id, '2');
    oldResponse.complete(http.Response('', 304));
    await oldPoll;
    expect(controller.rangeTasks.single.id, '2');
    expect(controller.selectedDay, DateTime.utc(2026, 9, 16));
    expect(await controller.poll(), isTrue);
    expect(controller.rangeTasks.single.id, '2');
    expect(headers, [null, '"v1"', null, '"v2"']);
  });
  for (final status in [401, 403]) {
    test('$status清缓存并停止日历轮询，同时保持会话语义', () async {
      final headers = <String?>[];
      var unauthorized = 0;
      final client = MockClient((request) async {
        headers.add(request.headers['If-None-Match']);
        if (headers.length == 2) {
          return errorResponse(status, code: 'DENIED', message: 'denied');
        }
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'items': <Object>[],
              'page': 0,
              'size': 100,
              'total': 0,
              'last': true,
            },
          }),
          200,
          headers: {'content-type': 'application/json', 'etag': '"calendar"'},
        );
      });
      final backend = BackendApi(
        baseUrl: Uri.parse('https://example.test'),
        token: () => 'a',
        httpClient: client,
        onUnauthorized: () => unauthorized++,
      );
      final api = BackendApiFieldApi.forBackground(
        backend: backend,
        currentUserId: () => '42',
      );
      final repository = CalendarApiRepository(api);
      final controller = CalendarController(
        repository: repository,
        clock: fixedClock(defaultBusinessToday),
      );
      addTearDown(() {
        controller.dispose();
        backend.close();
        client.close();
      });
      await controller.refresh();
      expect(await controller.poll(), isFalse);
      expect(controller.pollingStopped, isTrue);
      expect(await controller.poll(), isFalse);
      expect(headers, [null, '"calendar"']);
      await repository.readTasks(controller.rangeQuery, conditional: true);
      expect(headers, [null, '"calendar"', null]);
      expect(unauthorized, status == 401 ? 1 : 0);
    });
  }
  test('真实条件缓存部分分页失败后全304恢复完整范围', () async {
    var round = 0;
    final requests = <String>[];
    final harness = FieldApiTestHarness((request) async {
      final page = int.parse(request.url.queryParameters['page']!);
      final etag = request.headers['If-None-Match'];
      requests.add('$round:$page:$etag');
      if (round == 1 && page == 1) return http.Response('failure', 503);
      if (round == 2) return http.Response('', 304);
      final ids = page == 0 ? [round == 1 ? 4 : 1, 2] : [3];
      final items = ids
          .map(
            (id) => {
              'id': id,
              'name': '任务$id',
              'status': 'IN_PROGRESS',
              'startTime': '2026-09-15T01:00:00.000Z',
              'endTime': '2026-09-15T02:00:00.000Z',
              'creatorId': 42,
            },
          )
          .toList();
      return http.Response(
        jsonEncode({
          'success': true,
          'data': {
            'items': items,
            'page': page,
            'size': 2,
            'total': 3,
            'last': page == 1,
          },
        }),
        200,
        headers: {'content-type': 'application/json', 'etag': '"$round-$page"'},
      );
    });
    final controller = CalendarController(
      repository: CalendarApiRepository(await harness.build()),
      clock: fixedClock(defaultBusinessToday),
      rangePageSize: 2,
    );
    addTearDown(() {
      controller.dispose();
      harness.dispose();
    });
    await controller.refresh();
    expect(controller.rangeTasks.map((t) => t.id).toSet(), {'1', '2', '3'});
    round = 1;
    expect(await controller.poll(), isFalse);
    expect(controller.rangeTasks.map((t) => t.id).toSet(), {'1', '2', '3'});
    round = 2;
    expect(await controller.poll(), isTrue);
    expect(controller.rangeTasks.map((t) => t.id).toSet(), {'2', '3', '4'});
    expect(requests, [
      '0:0:null',
      '0:1:null',
      '1:0:"0-0"',
      '1:1:"0-1"',
      '2:0:"1-0"',
      '2:1:"0-1"',
    ]);
  });

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
  }

  testWidgets('条件轮询200替换月视图任务', (tester) async {
    final repository = _PollingRepository();
    await pumpCalendarPage(tester, repository: repository);
    await settle(tester);
    expect(find.textContaining('原任务'), findsWidgets);
    repository.tasks = [
      calendarTask('2', '更新任务一', defaultBusinessToday),
      calendarTask('3', '更新任务二', defaultBusinessToday),
    ];
    repository.intents.clear();
    await tester.pump(const Duration(seconds: 16));
    await settle(tester);
    expect(repository.intents, isNotEmpty);
    expect(repository.intents.every((intent) => intent), isTrue);
    expect(find.textContaining('原任务'), findsNothing);
    expect(find.textContaining('更新任务一'), findsWidgets);
    expect(find.textContaining('更新任务二'), findsWidgets);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('页面主动刷新不被在途304覆盖', (tester) async {
    var refreshed = false;
    var holdPoll = true;
    final release = Completer<void>();
    final headers = <String?>[];
    final harness = FieldApiTestHarness((request) async {
      final etag = request.headers['If-None-Match'];
      headers.add(etag);
      if (etag != null) {
        if (holdPoll) await release.future;
        return http.Response('', 304);
      }
      final title = refreshed ? '刷新新任务' : '刷新前任务';
      return http.Response(
        jsonEncode({
          'success': true,
          'data': {
            'items': [
              {
                'id': 1,
                'name': title,
                'status': 'IN_PROGRESS',
                'startTime': '2026-09-15T01:00:00.000Z',
                'endTime': '2026-09-15T02:00:00.000Z',
                'creatorId': 42,
              },
            ],
            'page': 0,
            'size': 100,
            'total': 1,
            'last': true,
          },
        }),
        200,
        headers: {
          'content-type': 'application/json',
          'etag': refreshed ? '"v2"' : '"v1"',
        },
      );
    });
    final repository = CalendarApiRepository(await harness.build());
    addTearDown(harness.dispose);
    await pumpCalendarPage(tester, repository: repository);
    await settle(tester);
    expect(find.textContaining('刷新前任务'), findsWidgets);
    headers.clear();
    await tester.pump(const Duration(seconds: 16));
    await tester.pump();
    expect(headers.where((value) => value == '"v1"'), isNotEmpty);
    headers.clear();
    refreshed = true;
    await tester
        .widget<FieldPageFrame>(find.byType(FieldPageFrame))
        .onRefresh!();
    await settle(tester);
    expect(headers, isNotEmpty);
    expect(headers.every((value) => value == null), isTrue);
    expect(find.textContaining('刷新新任务'), findsWidgets);
    holdPoll = false;
    release.complete();
    await settle(tester);
    expect(find.textContaining('刷新新任务'), findsWidgets);
    expect(find.textContaining('刷新前任务'), findsNothing);
    headers.clear();
    await tester.pump(const Duration(seconds: 16));
    await settle(tester);
    expect(headers.where((value) => value == '"v2"'), isNotEmpty);
    expect(find.textContaining('刷新新任务'), findsWidgets);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('返回月视图时在途304不吞掉完整读取', (tester) async {
    var refreshed = false;
    var holdPoll = true;
    final release = Completer<void>();
    final headers = <String?>[];
    final harness = FieldApiTestHarness((request) async {
      final etag = request.headers['If-None-Match'];
      headers.add(etag);
      if (etag != null) {
        if (holdPoll) await release.future;
        return http.Response('', 304);
      }
      return http.Response(
        jsonEncode({
          'success': true,
          'data': {
            'items': [
              {
                'id': 1,
                'name': refreshed ? '返回新任务' : '返回前任务',
                'status': 'IN_PROGRESS',
                'startTime': '2026-09-15T01:00:00.000Z',
                'endTime': '2026-09-15T02:00:00.000Z',
                'creatorId': 42,
              },
            ],
            'page': 0,
            'size': 100,
            'total': 1,
            'last': true,
          },
        }),
        200,
        headers: {
          'content-type': 'application/json',
          'etag': refreshed ? '"v2"' : '"v1"',
        },
      );
    });
    addTearDown(harness.dispose);
    await pumpCalendarPage(
      tester,
      repository: CalendarApiRepository(await harness.build()),
    );
    await settle(tester);
    expect(find.textContaining('返回前任务'), findsWidgets);
    headers.clear();
    await tester.pump(const Duration(seconds: 16));
    await tester.pump();
    expect(headers.where((value) => value == '"v1"'), isNotEmpty);
    refreshed = true;
    await tester.tap(find.byKey(const ValueKey<String>('calendar-mode-week')));
    await settle(tester);
    headers.clear();
    await tester.tap(find.byKey(const ValueKey<String>('calendar-mode-month')));
    await settle(tester);
    expect(headers, isNotEmpty);
    expect(headers.every((value) => value == null), isTrue);
    expect(find.textContaining('返回新任务'), findsWidgets);
    holdPoll = false;
    release.complete();
    await settle(tester);
    expect(find.textContaining('返回新任务'), findsWidgets);
    expect(find.textContaining('返回前任务'), findsNothing);
    headers.clear();
    await tester.pump(const Duration(seconds: 16));
    await settle(tester);
    expect(headers.where((value) => value == '"v2"'), isNotEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('定时轮询使用条件读取且无变化保留任务', (tester) async {
    final repository = _PollingRepository();
    await pumpCalendarPage(tester, repository: repository);
    await settle(tester);
    expect(repository.intents, isNotEmpty);
    expect(repository.intents.every((value) => !value), isTrue);
    final grid = find.byKey(CalendarKeys.monthGrid);
    await tester.drag(grid, const Offset(0, -180));
    await settle(tester);
    final scroll = tester.state<ScrollableState>(
      find.descendant(of: grid, matching: find.byType(Scrollable)).first,
    );
    final before = scroll.position.pixels;
    expect(before, isNot(0));
    repository.intents.clear();
    repository.unchanged = true;
    await tester.pump(const Duration(seconds: 16));
    await settle(tester);
    expect(repository.intents, isNotEmpty);
    expect(repository.intents.every((value) => value), isTrue);
    expect(find.textContaining('原任务'), findsWidgets);
    expect(scroll.position.pixels, closeTo(before, .01));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('304不显示加载或刷新提示', (tester) async {
    final repository = _PollingRepository();
    await pumpCalendarPage(tester, repository: repository);
    await settle(tester);
    repository.unchanged = true;
    final pending = Completer<void>();
    repository.gate = pending;
    await tester.pump(const Duration(seconds: 16));
    await tester.pump();
    expect(find.textContaining('原任务'), findsWidgets);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byType(RefreshProgressIndicator), findsNothing);
    pending.complete();
    repository.gate = null;
    await settle(tester);
    expect(find.textContaining('原任务'), findsWidgets);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byType(RefreshProgressIndicator), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('真实条件请求304保留月视图任务与滚动', (tester) async {
    final headers = <String?>[];
    final harness = FieldApiTestHarness((request) async {
      final condition = request.headers['If-None-Match'];
      headers.add(condition);
      if (condition != null) return http.Response('', 304);
      return http.Response(
        jsonEncode({
          'success': true,
          'data': {
            'items': [
              {
                'id': 1,
                'name': '条件任务',
                'status': 'IN_PROGRESS',
                'startTime': '2026-09-15T01:00:00.000Z',
                'endTime': '2026-09-15T02:00:00.000Z',
                'creatorId': 42,
              },
            ],
            'page': 0,
            'size': 100,
            'total': 1,
            'last': true,
          },
        }),
        200,
        headers: {'content-type': 'application/json', 'etag': '"calendar"'},
      );
    });
    final repository = CalendarApiRepository(await harness.build());
    addTearDown(harness.dispose);
    await pumpCalendarPage(tester, repository: repository);
    await settle(tester);
    expect(find.textContaining('条件任务'), findsWidgets);
    final grid = find.byKey(CalendarKeys.monthGrid);
    await tester.drag(grid, const Offset(0, -180));
    await settle(tester);
    final scroll = tester.state<ScrollableState>(
      find.descendant(of: grid, matching: find.byType(Scrollable)).first,
    );
    final before = scroll.position.pixels;
    final selectedBefore = tester
        .widget<CalendarContinuousMonthView>(
          find.byType(CalendarContinuousMonthView),
        )
        .selectedDay;
    expect(before, isNot(0));
    headers.clear();
    await tester.pump(const Duration(seconds: 16));
    await settle(tester);
    expect(headers.where((header) => header == '"calendar"'), isNotEmpty);
    expect(find.textContaining('条件任务'), findsWidgets);
    expect(scroll.position.pixels, closeTo(before, .01));
    expect(
      tester
          .widget<CalendarContinuousMonthView>(
            find.byType(CalendarContinuousMonthView),
          )
          .selectedDay,
      selectedBefore,
    );
    expect(find.byType(CircularProgressIndicator), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  for (final failure in ['TLS', '连接', '超时']) {
    testWidgets('$failure失败保留任务与滚动位置', (tester) async {
      var fail = false;
      final auth = FakeAuthRepository(session: fakeSession(token: 'a'));
      final runtime = fakeRuntimeHandle(
        repository: auth,
        defines: {'PANDORA_API_BASE_URL': 'https://example.test'},
      );
      await runtime.session.login(username: 'a', password: 'a');
      final headers = <String?>[];
      final client = MockClient((request) async {
        final etag = request.headers['If-None-Match'];
        headers.add(etag);
        if (fail) {
          if (failure == 'TLS') throw const HandshakeException('TLS failure');
          if (failure == '连接') {
            throw const SocketException('connection failure');
          }
          throw TimeoutException('timeout');
        }
        if (etag != null) return http.Response('', 304);
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'items': [
                {
                  'id': 1,
                  'name': 'TLS前任务',
                  'status': 'IN_PROGRESS',
                  'startTime': '2026-09-15T01:00:00.000Z',
                  'endTime': '2026-09-15T02:00:00.000Z',
                  'creatorId': 42,
                },
              ],
              'page': 0,
              'size': 100,
              'total': 1,
              'last': true,
            },
          }),
          200,
          headers: {'content-type': 'application/json', 'etag': '"tls"'},
        );
      });
      final backend = BackendApi.fromRuntime(runtime, httpClient: client);
      final api = BackendApiFieldApi.forBackground(
        backend: backend,
        currentUserId: () => '42',
      );
      addTearDown(() {
        backend.close();
        runtime.dispose();
        client.close();
      });
      await pumpCalendarPage(tester, repository: CalendarApiRepository(api));
      await settle(tester);
      final grid = find.byKey(CalendarKeys.monthGrid);
      await tester.drag(grid, const Offset(0, -180));
      await settle(tester);
      final scroll = tester.state<ScrollableState>(
        find.descendant(of: grid, matching: find.byType(Scrollable)).first,
      );
      final before = scroll.position.pixels;
      expect(before, isNot(0));
      fail = true;
      await tester.pump(const Duration(seconds: 16));
      await settle(tester);
      expect(find.textContaining('TLS前任务'), findsWidgets);
      expect(scroll.position.pixels, closeTo(before, .01));
      expect(runtime.session.isSignedIn, isTrue);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('网络不可达，请检查连接后重试。'), findsNothing);
      expect(find.text('请求超时，请稍后重试。'), findsNothing);
      final afterFailure = headers.length;
      fail = false;
      await tester.pump(const Duration(seconds: 31));
      await settle(tester);
      expect(headers.length, greaterThan(afterFailure));
      expect(headers.last, '"tls"');
      expect(find.textContaining('TLS前任务'), findsWidgets);
      expect(runtime.session.isSignedIn, isTrue);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets('拒绝访问后停止轮询', (tester) async {
    final repository = _PollingRepository();
    await pumpCalendarPage(tester, repository: repository);
    await settle(tester);
    repository.failure = const CalendarFailure(
      CalendarFailureKind.denied,
      'denied',
    );
    await tester.pump(const Duration(seconds: 16));
    await settle(tester);
    final count = repository.calls;
    await tester.pump(const Duration(seconds: 90));
    await settle(tester);
    expect(repository.calls, count);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  for (final status in [401, 403]) {
    testWidgets('$status条件请求失败后页面停止轮询', (tester) async {
      var denied = false;
      final headers = <String?>[];
      final harness = FieldApiTestHarness((request) async {
        headers.add(request.headers['If-None-Match']);
        if (denied) {
          return errorResponse(status, code: 'DENIED', message: 'denied');
        }
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'items': <Object>[],
              'page': 0,
              'size': 100,
              'total': 0,
              'last': true,
            },
          }),
          200,
          headers: {'content-type': 'application/json', 'etag': '"calendar"'},
        );
      });
      final repository = CalendarApiRepository(await harness.build());
      addTearDown(harness.dispose);
      await pumpCalendarPage(tester, repository: repository);
      await settle(tester);
      denied = true;
      await tester.pump(const Duration(seconds: 16));
      await settle(tester);
      expect(headers.where((header) => header == '"calendar"'), isNotEmpty);
      final stoppedAt = headers.length;
      await tester.pump(const Duration(seconds: 90));
      await settle(tester);
      expect(headers.length, stoppedAt);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets('网络失败退避并在成功后恢复', (tester) async {
    final repository = _PollingRepository();
    await pumpCalendarPage(tester, repository: repository);
    await settle(tester);
    repository.failure = const CalendarFailure(
      CalendarFailureKind.timeout,
      'timeout',
    );
    await tester.pump(const Duration(seconds: 16));
    await settle(tester);
    var count = repository.calls;
    expect(find.textContaining('原任务'), findsWidgets);
    expect(find.text('读取超时，请重试'), findsNothing);
    await tester.pump(const Duration(seconds: 27));
    await settle(tester);
    expect(repository.calls, count);
    await tester.pump(const Duration(seconds: 3));
    await settle(tester);
    expect(repository.calls, greaterThan(count));
    count = repository.calls;
    await tester.pump(const Duration(seconds: 54));
    await settle(tester);
    expect(repository.calls, count);
    await tester.pump(const Duration(seconds: 6));
    await settle(tester);
    expect(repository.calls, greaterThan(count));
    count = repository.calls;
    await tester.pump(const Duration(seconds: 110));
    await settle(tester);
    expect(repository.calls, count);
    await tester.pump(const Duration(seconds: 10));
    await settle(tester);
    expect(repository.calls, greaterThan(count));
    count = repository.calls;
    await tester.pump(const Duration(seconds: 110));
    await settle(tester);
    expect(repository.calls, count);
    repository.failure = null;
    repository.unchanged = true;
    await tester.pump(const Duration(seconds: 10));
    await settle(tester);
    expect(repository.calls, greaterThan(count));
    expect(find.textContaining('原任务'), findsWidgets);
    expect(find.text('读取超时，请重试'), findsNothing);
    count = repository.calls;
    await tester.pump(const Duration(seconds: 16));
    await settle(tester);
    expect(repository.calls, greaterThan(count));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('部分分页已更新但后页失败，随后全304仍发布完整范围', (tester) async {
    final repository = _PartialFailureRepository();
    await pumpCalendarPage(tester, repository: repository);
    await settle(tester);
    expect(find.textContaining('原任务'), findsWidgets);
    repository.failSecondPage = true;
    await tester.pump(const Duration(seconds: 16));
    await settle(tester);
    expect(find.textContaining('原任务'), findsWidgets);
    expect(find.textContaining('缓存的新任务'), findsNothing);
    repository.failSecondPage = false;
    await tester.pump(const Duration(seconds: 31));
    await settle(tester);
    expect(find.textContaining('缓存的新任务'), findsWidgets);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('耗时成功后从完成时刻重新计时', (tester) async {
    final repository = _PollingRepository();
    await pumpCalendarPage(tester, repository: repository);
    await settle(tester);
    final gate = Completer<void>();
    repository.gate = gate;
    await tester.pump(const Duration(seconds: 16));
    await tester.pump();
    final during = repository.calls;
    await tester.pump(const Duration(seconds: 5));
    expect(repository.calls, during);
    repository.gate = null;
    gate.complete();
    await settle(tester);
    final completed = repository.calls;
    await tester.pump(const Duration(seconds: 13));
    await settle(tester);
    expect(repository.calls, completed);
    await tester.pump(const Duration(seconds: 2));
    await settle(tester);
    expect(repository.calls, greaterThan(completed));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('退避期间主动完整刷新不受阻且成功后重置计时', (tester) async {
    final repository = _PollingRepository();
    await pumpCalendarPage(tester, repository: repository);
    await settle(tester);
    repository.failure = const CalendarFailure(
      CalendarFailureKind.network,
      'offline',
    );
    await tester.pump(const Duration(seconds: 16));
    await settle(tester);
    repository.failure = null;
    repository.intents.clear();
    await tester
        .widget<FieldPageFrame>(find.byType(FieldPageFrame))
        .onRefresh!();
    await settle(tester);
    expect(repository.intents, isNotEmpty);
    expect(repository.intents.every((conditional) => !conditional), isTrue);
    final count = repository.calls;
    await tester.pump(const Duration(seconds: 13));
    await settle(tester);
    expect(repository.calls, count);
    await tester.pump(const Duration(seconds: 3));
    await settle(tester);
    expect(repository.calls, greaterThan(count));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('范围超时后旧轮次停止分页且重试发布缓存', (tester) async {
    final repository = _PartialFailureRepository();
    await pumpCalendarPage(tester, repository: repository);
    await settle(tester);
    final gate = Completer<void>();
    repository.failSecondPage = true;
    repository.secondPageGate = gate;
    await tester.pump(const Duration(seconds: 16));
    await tester.pump();
    await tester.pump(const Duration(seconds: 11));
    await settle(tester);
    expect(find.textContaining('原任务'), findsWidgets);
    repository.secondPageGate = null;
    repository.failSecondPage = false;
    gate.complete();
    await settle(tester);
    expect(repository.laterPageCalls, 0);
    await tester.pump(const Duration(seconds: 31));
    await settle(tester);
    expect(find.textContaining('缓存的新任务'), findsWidgets);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
