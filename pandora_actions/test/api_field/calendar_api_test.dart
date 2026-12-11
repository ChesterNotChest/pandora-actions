import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:pandora_actions/core/ui/task_status.dart';
import 'package:pandora_actions/field/features/calendar/api/calendar_api_repository.dart';
import 'package:pandora_actions/field/features/calendar/calendar_models.dart';
import 'package:pandora_actions/field/features/calendar/calendar_repository.dart';
import 'package:pandora_actions/field/features/calendar/calendar_week_time_layout.dart';

import 'support.dart';

Map<String, Object?> taskSummary(
  int id, {
  String start = '2026-10-01T01:00:00.000Z',
  String end = '2026-10-01T10:00:00.000Z',
  List<Object?>? tags,
}) => <String, Object?>{
  'id': id,
  'name': '任务 $id',
  'status': 'IN_PROGRESS',
  'startTime': start,
  'endTime': end,
  'creatorId': 7,
  'tags': ?tags,
};

http.Response taskPage({
  required int page,
  required int size,
  required List<int> ids,
  required int total,
  required bool last,
}) => jsonResponse(<String, Object?>{
  'items': ids.map(taskSummary).toList(),
  'page': page,
  'size': size,
  'total': total,
  'last': last,
});

int queryInt(http.Request request, String name) =>
    int.parse(request.url.queryParameters[name]!);

/// 视图页固定只读「我参与且已审核通过」的任务，两个条件都必须在请求上。
void expectViewFilters(http.Request request) {
  expect(request.url.queryParametersAll['status'], <String>[
    'IN_PROGRESS',
    'TO_BE_CLOSED',
    'CLOSED',
  ]);
  expect(request.url.queryParameters['associatedOnly'], 'true');
}

void main() {
  test('不支持条件轮询的平台始终发送普通 GET', () async {
    final headers = <String?>[];
    final harness = FieldApiTestHarness((request) async {
      headers.add(request.headers['If-None-Match']);
      final response = taskPage(
        page: 0,
        size: 20,
        ids: [1],
        total: 1,
        last: true,
      );
      return http.Response(
        response.body,
        200,
        headers: {'content-type': 'application/json', 'etag': '"tasks-web"'},
      );
    });
    final repository = CalendarApiRepository(
      await harness.build(),
      conditionalReadsEnabled: false,
    );
    final query = CalendarQuery(
      start: DateTime(2026, 10, 1),
      end: DateTime(2026, 10, 31),
      limit: 20,
    );
    await repository.readTasks(query);
    final next = await repository.readTasks(query, conditional: true);
    expect(next.notModified, isFalse);
    expect(headers, [null, null]);
  });

  test('混合 304 与 200 分页组成完整范围', () async {
    final seen = <String?>[];
    final harness = FieldApiTestHarness((request) async {
      final page = queryInt(request, 'page');
      final etag = request.headers['If-None-Match'];
      seen.add(etag);
      if (page == 0 && etag != null) return http.Response('', 304);
      final response = taskPage(
        page: page,
        size: 100,
        ids: page == 0
            ? List.generate(100, (i) => i + 1)
            : [etag == null ? 101 : 102],
        total: 101,
        last: page == 1,
      );
      return http.Response(
        response.body,
        200,
        headers: {'content-type': 'application/json', 'etag': '"page-$page"'},
      );
    });
    addTearDown(harness.dispose);
    final repository = CalendarApiRepository(await harness.build());
    final query = CalendarQuery(
      start: DateTime(2026, 10, 1),
      end: DateTime(2026, 10, 31),
      limit: 200,
    );
    await repository.readTasks(query);
    final result = await repository.readTasks(query, conditional: true);
    expect(result.notModified, isFalse);
    expect(result.tasks.length, 101);
    expect(result.tasks.map((task) => task.id).toList(), [
      ...List.generate(100, (index) => '${index + 1}'),
      '102',
    ]);
    expect(result.total, 101);
    expect(result.hasMore, isFalse);
    expect(seen, [null, null, '"page-0"', '"page-1"']);
  });

  test('普通读取播种缓存，轮询携带条件头并复用 304', () async {
    final headers = <String?>[];
    final harness = FieldApiTestHarness((request) async {
      final etag = request.headers['If-None-Match'];
      headers.add(etag);
      if (etag != null) return http.Response('', 304);
      final response = taskPage(
        page: 0,
        size: 20,
        ids: [1],
        total: 1,
        last: true,
      );
      return http.Response(
        response.body,
        200,
        headers: {'content-type': 'application/json', 'etag': '"tasks-a"'},
      );
    });
    final repository = CalendarApiRepository(await harness.build());
    final query = CalendarQuery(
      start: DateTime(2026, 10, 1),
      end: DateTime(2026, 10, 31),
      offset: 0,
      limit: 20,
    );
    final first = await repository.readTasks(query);
    final poll = await repository.readTasks(query, conditional: true);
    expect(first.notModified, isFalse);
    expect(poll.notModified, isTrue);
    expect(poll.tasks.single.id, first.tasks.single.id);
    expect(headers, [null, '"tasks-a"']);
  });

  for (final String? personId in <String?>[null, '77']) {
    for (final int days in <int>[1, 7, 31]) {
      test('待关闭保留在${personId == null ? '本人' : '人员详情'}日历 $days 天查询中', () async {
        final harness = FieldApiTestHarness((request) async {
          expect(request.url.path, '/api/tasks');
          expect(request.url.queryParametersAll['status'], <String>[
            'IN_PROGRESS',
            'TO_BE_CLOSED',
            'CLOSED',
          ]);
          if (personId == null) {
            expectViewFilters(request);
          } else {
            expect(request.url.queryParameters['associatedUserId'], personId);
            expect(
              request.url.queryParameters.containsKey('associatedOnly'),
              isFalse,
            );
          }
          return jsonResponse({
            'items': [taskSummary(100)..['status'] = 'TO_BE_CLOSED'],
            'page': 0,
            'size': 20,
            'total': 1,
            'last': true,
          });
        });
        final api = await harness.build();
        addTearDown(harness.dispose);
        final page = await CalendarApiRepository(api, personScopeId: personId)
            .readTasks(
              CalendarQuery(
                start: DateTime.utc(2026, 10, 1),
                end: DateTime.utc(2026, 10, days),
                limit: 20,
              ),
            );
        expect(page.tasks.single.status, TaskStatus.toBeClosed);
        expect(page.total, 1);
      });
    }
  }

  test('本人创建且本人关联的任务保留在日历结果中', () async {
    final harness = FieldApiTestHarness((request) async {
      expectViewFilters(request);
      return jsonResponse({
        'items': [taskSummary(99)..['creatorId'] = 42],
        'page': 0,
        'size': 20,
        'total': 1,
        'last': true,
      });
    });
    final api = await harness.build();
    addTearDown(harness.dispose);
    final page = await CalendarApiRepository(api).readTasks(
      CalendarQuery(
        start: DateTime(2026, 10, 1),
        end: DateTime(2026, 10, 2),
        limit: 20,
      ),
    );
    expect(page.tasks.single.id, '99');
    expect(page.tasks.single.creatorId, '42');
    expect(page.total, 1);
  });

  test('服务端日期交集与按需分页：日粒度归一、offset 非对齐、total/last 判末页', () async {
    const Map<int, List<int>> serverPages = <int, List<int>>{
      0: <int>[1, 2],
      1: <int>[3, 4],
      2: <int>[5],
    };
    final FieldApiTestHarness harness = FieldApiTestHarness((
      http.Request request,
    ) async {
      expect(request.url.path, '/api/tasks');
      expectViewFilters(request);
      expect(
        request.url.queryParameters['rangeStart'],
        '2026-09-30T16:00:00.000Z',
      );
      expect(
        request.url.queryParameters['rangeEnd'],
        '2026-10-10T15:59:59.999Z',
      );
      final int page = queryInt(request, 'page');
      final int size = queryInt(request, 'size');
      expect(size, 2);
      return taskPage(
        page: page,
        size: size,
        ids: serverPages[page] ?? const <int>[],
        total: 5,
        last: page == 2,
      );
    });
    final api = await harness.build();
    addTearDown(harness.dispose);
    final CalendarApiRepository repository = CalendarApiRepository(api);
    final CalendarQuery query = CalendarQuery(
      start: DateTime(2026, 10, 1, 18, 30),
      end: DateTime(2026, 10, 10, 7, 15),
      limit: 2,
    );

    final CalendarTaskPage first = await repository.readTasks(query);
    expect(first.tasks.map((CalendarTask t) => t.id), <String>['1', '2']);
    expect(first.hasMore, isTrue);
    expect(first.total, 5);

    // offset=1 不落在 size=2 的页边界上：先取第 0 页并跳过 1 条，
    // 再从第 1 页补足本窗口，而不是把 offset 四舍五入成整页。
    final CalendarTaskPage second = await repository.readTasks(
      query.copyWith(offset: 1),
    );
    expect(second.tasks.map((CalendarTask t) => t.id), <String>['2', '3']);
    expect(second.hasMore, isTrue);
    expect(second.total, 5);

    // offset=4 只取包含它的第 2 页；末页刚好只剩 1 条也由 last 判结束。
    final CalendarTaskPage third = await repository.readTasks(
      query.copyWith(offset: 4),
    );
    expect(third.tasks.single.id, '5');
    expect(third.hasMore, isFalse);
    expect(third.total, 5);

    expect(harness.requests, hasLength(4));
    expect(
      harness.requests.every((http.Request r) => r.url.path == '/api/tasks'),
      isTrue,
    );
    expect(
      harness.requests.every(
        (http.Request r) => r.headers['Authorization'] == 'Bearer test-token',
      ),
      isTrue,
    );
  });

  test('calendarApi_tagName_usesSameFirstTagAsColor', () async {
    final FieldApiTestHarness harness = FieldApiTestHarness((
      http.Request request,
    ) async {
      expect(request.url.path, '/api/tasks');
      return jsonResponse(<String, Object?>{
        'items': <Object?>[
          taskSummary(
            10,
            tags: <Object?>[
              <String, Object?>{
                'colorTagHex': '#AABBCC',
                'content': ' 研发 ',
                'tagId': 11,
              },
              <String, Object?>{
                'colorTagHex': '#112233',
                'content': '运营',
                'tagId': 12,
              },
            ],
          ),
        ],
        'page': 0,
        'size': 100,
        'total': 1,
        'last': true,
      });
    });
    final api = await harness.build();
    addTearDown(harness.dispose);
    final CalendarTaskPage page = await CalendarApiRepository(api).readTasks(
      CalendarQuery(start: DateTime(2026, 10, 1), end: DateTime(2026, 10, 2)),
    );

    final CalendarTask task = page.tasks.single;
    expect(task.tagColorHex, '#AABBCC');
    expect(task.tagName, '研发');
    expect(task.tagName, isNot('运营'), reason: '名称必须与颜色来自同一 TagView');
    expect(harness.requests, hasLength(1), reason: '跨日摘要读取不补任务详情');
  });

  test('CalendarTask tagName participates in equality and hashCode', () {
    final DateTime start = DateTime.utc(2026, 10, 1, 9);
    final DateTime end = DateTime.utc(2026, 10, 1, 10);
    CalendarTask task(String? tagName) => CalendarTask(
      id: 'task-1',
      title: '带标签的任务',
      start: start,
      end: end,
      tagColorHex: '#AABBCC',
      tagName: tagName,
    );

    final CalendarTask research = task('研发');
    final CalendarTask same = task('研发');
    final CalendarTask operations = task('运营');

    expect(research, same);
    expect(research.hashCode, same.hashCode);
    expect(research, isNot(operations));
  });

  test('limit 超过后端 100 时拆页读取，total 保留服务端过滤后总数', () async {
    final FieldApiTestHarness harness = FieldApiTestHarness((
      http.Request request,
    ) async {
      expect(request.url.path, '/api/tasks');
      expectViewFilters(request);
      expect(
        request.url.queryParameters['rangeStart'],
        '2026-09-30T16:00:00.000Z',
      );
      expect(
        request.url.queryParameters['rangeEnd'],
        '2026-10-31T15:59:59.999Z',
      );
      final int page = queryInt(request, 'page');
      final int size = queryInt(request, 'size');
      expect(size, 100, reason: '后端单页上限 100，适配器不得越界请求');
      if (page == 0) {
        return taskPage(
          page: 0,
          size: 100,
          ids: List<int>.generate(100, (int index) => index + 1),
          total: 150,
          last: false,
        );
      }
      expect(page, 1);
      return taskPage(
        page: 1,
        size: 100,
        ids: List<int>.generate(50, (int index) => index + 101),
        total: 150,
        last: true,
      );
    });
    final api = await harness.build();
    addTearDown(harness.dispose);
    final CalendarApiRepository repository = CalendarApiRepository(api);

    final CalendarTaskPage result = await repository.readTasks(
      CalendarQuery(
        start: DateTime(2026, 10, 1),
        end: DateTime(2026, 10, 31),
        limit: 150,
      ),
    );

    expect(result.tasks, hasLength(150));
    expect(result.tasks.first.id, '1');
    expect(result.tasks.last.id, '150');
    expect(result.hasMore, isFalse);
    expect(result.total, 150);
    expect(harness.requests, hasLength(2));
    expect(
      harness.requests.every((http.Request r) => r.url.path == '/api/tasks'),
      isTrue,
      reason: '月范围不逐条补人员详情',
    );
  });

  test('满页不猜末页：本页刚好塞满时以 last/total 判 hasMore', () async {
    bool lastPage = true;
    final FieldApiTestHarness harness = FieldApiTestHarness((
      http.Request request,
    ) async {
      expect(queryInt(request, 'size'), 3);
      return taskPage(
        page: queryInt(request, 'page'),
        size: 3,
        ids: <int>[1, 2, 3],
        total: lastPage ? 3 : 6,
        last: lastPage,
      );
    });
    final api = await harness.build();
    addTearDown(harness.dispose);
    final CalendarApiRepository repository = CalendarApiRepository(api);
    final CalendarQuery query = CalendarQuery(
      start: DateTime(2026, 10, 1),
      end: DateTime(2026, 10, 2),
      limit: 3,
    );

    final CalendarTaskPage end = await repository.readTasks(query);
    expect(end.tasks, hasLength(3));
    expect(end.hasMore, isFalse, reason: '满页但 last=true 时不能再猜还有下一页');

    lastPage = false;
    final CalendarTaskPage more = await repository.readTasks(query);
    expect(more.tasks, hasLength(3));
    expect(more.hasMore, isTrue, reason: '满页且 total 大于窗口已取条数');
    expect(more.total, 6);
  });

  test('日视图只补当前页人员，且单日 rangeEnd 不漏当日下午任务', () async {
    final FieldApiTestHarness harness = FieldApiTestHarness((
      http.Request request,
    ) async {
      if (request.url.path == '/api/tasks') {
        expect(
          request.url.queryParameters['rangeStart'],
          '2026-10-18T16:00:00.000Z',
        );
        expect(
          request.url.queryParameters['rangeEnd'],
          '2026-10-19T15:59:59.999Z',
        );
        expect(queryInt(request, 'page'), 1);
        expect(queryInt(request, 'size'), 1);
        return jsonResponse(<String, Object?>{
          'items': <Object?>[
            taskSummary(
              2,
              start: '2026-10-19T07:00:00.000Z',
              end: '2026-10-19T10:00:00.000Z',
              tags: <Object?>[
                <String, Object?>{
                  'colorTagHex': '#AABBCC',
                  'content': ' 现场 ',
                  'tagId': 11,
                },
              ],
            ),
          ],
          'page': 1,
          'size': 1,
          'total': 2,
          'last': true,
        });
      }
      if (request.url.path == '/api/tasks/2') {
        return jsonResponse(<String, Object?>{
          ...taskSummary(
            2,
            start: '2026-10-19T07:00:00.000Z',
            end: '2026-10-19T10:00:00.000Z',
          ),
          'assigneeIds': <int>[],
        });
      }
      if (request.url.path == '/api/users/7') {
        return jsonResponse(<String, Object?>{'userId': 7, 'realName': '李维'});
      }
      fail('Unexpected request ${request.url}');
    });
    final api = await harness.build();
    addTearDown(harness.dispose);
    final CalendarApiRepository repository = CalendarApiRepository(api);

    final CalendarTaskPage page = await repository.readTasks(
      CalendarQuery(
        start: DateTime(2026, 10, 19),
        end: DateTime(2026, 10, 19),
        offset: 1,
        limit: 1,
      ),
    );

    expect(page.tasks.single.id, '2');
    expect(page.tasks.single.creatorName, '李维');
    // 日视图 enrich 会重建 CalendarTask，标签颜色与名称必须一起复制。
    expect(page.tasks.single.tagColorHex, '#AABBCC');
    expect(page.tasks.single.tagName, '现场');
    expect(page.hasMore, isFalse);
    expect(page.total, 2);
    expect(
      harness.requests.where((http.Request r) => r.url.path == '/api/tasks/1'),
      isEmpty,
      reason: '只补当前返回页，不为前一页任务读详情',
    );
    expect(
      harness.requests.where((http.Request r) => r.url.path == '/api/tasks/2'),
      hasLength(1),
    );
  });

  test('calendarApi_keepsBusinessWallClockMinutes', () async {
    final FieldApiTestHarness harness = FieldApiTestHarness((
      http.Request request,
    ) async {
      expect(request.url.path, '/api/tasks');
      expectViewFilters(request);
      expect(
        request.url.queryParameters['rangeStart'],
        '2026-10-21T16:00:00.000Z',
      );
      expect(
        request.url.queryParameters['rangeEnd'],
        '2026-10-22T15:59:59.999Z',
      );
      return jsonResponse(<String, Object?>{
        'items': <Object?>[
          taskSummary(
            42,
            start: '2026-10-22T01:00:00.000Z',
            end: '2026-10-22T02:30:00.000Z',
          ),
        ],
        'page': 0,
        'size': 20,
        'total': 1,
        'last': true,
      });
    });
    final api = await harness.build();
    addTearDown(harness.dispose);
    final CalendarApiRepository repository = CalendarApiRepository(api);

    final CalendarTaskPage page = await repository.readTasks(
      CalendarQuery(
        start: DateTime.utc(2026, 10, 22),
        end: DateTime.utc(2026, 10, 22),
        limit: 20,
      ),
    );

    final CalendarTask task = page.tasks.single;
    // +08:00 业务时区：UTC 01:00 → 墙钟 09:00，UTC 02:30 → 墙钟 10:30。
    expect(task.start, DateTime.utc(2026, 10, 22, 9));
    expect(task.end, DateTime.utc(2026, 10, 22, 10, 30));
    expect(task.startDay, DateTime.utc(2026, 10, 22));
    expect(task.endDay, DateTime.utc(2026, 10, 22));
  });

  test('calendarApi_utcFullDaysUseBusinessDayAllDayPartition', () async {
    final FieldApiTestHarness harness = FieldApiTestHarness((
      http.Request request,
    ) async {
      expect(request.url.path, '/api/tasks');
      expectViewFilters(request);
      expect(
        request.url.queryParameters['rangeStart'],
        '2026-10-18T16:00:00.000Z',
      );
      expect(
        request.url.queryParameters['rangeEnd'],
        '2026-10-25T15:59:59.999Z',
      );
      return jsonResponse(<String, Object?>{
        'items': <Object?>[
          taskSummary(
            43,
            // +08:00 业务日：10.22 00:00 → 10.24 00:00，完整覆盖两个自然日。
            start: '2026-10-21T16:00:00.000Z',
            end: '2026-10-23T16:00:00.000Z',
          ),
        ],
        'page': 0,
        'size': 20,
        'total': 1,
        'last': true,
      });
    });
    final api = await harness.build();
    addTearDown(harness.dispose);
    final CalendarApiRepository repository = CalendarApiRepository(api);

    final CalendarTaskPage page = await repository.readTasks(
      CalendarQuery(
        start: DateTime.utc(2026, 10, 19),
        end: DateTime.utc(2026, 10, 25),
        limit: 20,
      ),
    );
    final CalendarTask task = page.tasks.single;
    expect(task.start, DateTime.utc(2026, 10, 22));
    expect(task.end, DateTime.utc(2026, 10, 24));

    final WeekTimeLayout layout = CalendarWeekTimeLayout.compute(
      weekStart: DateTime.utc(2026, 10, 19),
      tasks: <CalendarTask>[task],
    );
    expect(layout.segments, isEmpty, reason: '换算后的完整业务日只进全天区');
    final WeekAllDaySegment allDay = layout.allDaySegments.single;
    expect(allDay.startDayIndex, 3, reason: '周一为 0，10.22 周四是第 3 列');
    expect(allDay.endDayIndex, 5);
    expect(allDay.dayCount, 2);
    expect(allDay.startDay, DateTime.utc(2026, 10, 22));
    expect(allDay.endDayExclusive, DateTime.utc(2026, 10, 24));
  });

  test('calendarApi_missingTimeFailsWithoutPlaceholder', () async {
    for (final Object? startTime in <Object?>[
      null,
      '2026-10-22T09:15:00', // 无显式偏移，不能按设备本地时区猜测
    ]) {
      final FieldApiTestHarness harness = FieldApiTestHarness(
        (http.Request request) async => jsonResponse(<String, Object?>{
          'items': <Object?>[
            <String, Object?>{
              'id': 7,
              'name': '缺少或无法解析时刻的任务',
              'status': 'IN_PROGRESS',
              'startTime': startTime,
              'endTime': '2026-10-22T02:30:00.000Z',
              'creatorId': 7,
            },
          ],
          'page': 0,
          'size': 20,
          'total': 1,
          'last': true,
        }),
      );
      final api = await harness.build();
      addTearDown(harness.dispose);
      final CalendarApiRepository repository = CalendarApiRepository(api);

      await expectLater(
        repository.readTasks(
          CalendarQuery(
            start: DateTime.utc(2026, 10, 22),
            end: DateTime.utc(2026, 10, 22),
            limit: 20,
          ),
        ),
        throwsA(isA<CalendarFailure>()),
        reason: '缺失或无法解析时刻必须如实失败，不能为任务猜测位置',
      );
    }
  });

  test('末毫秒任务进入范围：rangeEnd 精确到 23:59:59.999', () async {
    final FieldApiTestHarness harness = FieldApiTestHarness((
      http.Request request,
    ) async {
      expect(request.url.path, '/api/tasks');
      expectViewFilters(request);
      expect(
        request.url.queryParameters['rangeStart'],
        '2026-10-17T16:00:00.000Z',
      );
      expect(
        request.url.queryParameters['rangeEnd'],
        '2026-10-19T15:59:59.999Z',
      );
      expect(queryInt(request, 'page'), 0);
      expect(queryInt(request, 'size'), 20);
      return jsonResponse(<String, Object?>{
        'items': <Object?>[
          taskSummary(
            9,
            start: '2026-10-19T15:59:59.500Z',
            end: '2026-10-19T16:00:05.000Z',
          ),
        ],
        'page': 0,
        'size': 20,
        'total': 1,
        'last': true,
      });
    });
    final api = await harness.build();
    addTearDown(harness.dispose);
    final CalendarApiRepository repository = CalendarApiRepository(api);

    final CalendarTaskPage page = await repository.readTasks(
      CalendarQuery(
        start: DateTime(2026, 10, 18),
        end: DateTime(2026, 10, 19),
        limit: 20,
      ),
    );

    expect(page.tasks.single.id, '9');
    // 末毫秒任务保留业务墙钟时分（UTC 15:59:59.500 +08:00 = 23:59:59.500），
    // 日期归属仍是 10.19；旧的“截到当天零点”断言已按新规格更新。
    expect(
      page.tasks.single.start,
      DateTime.utc(2026, 10, 19, 23, 59, 59, 500),
    );
    expect(page.tasks.single.startDay, DateTime.utc(2026, 10, 19));
    expect(page.hasMore, isFalse);
    expect(
      harness.requests.where((http.Request r) => r.url.path == '/api/tasks/9'),
      isEmpty,
      reason: '跨日范围不逐条补人员详情，边界断言不影响摘要读取',
    );
  });

  test('calendar 403 映射为 denied', () async {
    final FieldApiTestHarness harness = FieldApiTestHarness(
      (http.Request request) async =>
          errorResponse(403, code: 'FORBIDDEN', message: '无权查看任务'),
    );
    final api = await harness.build();
    addTearDown(harness.dispose);
    final CalendarApiRepository repository = CalendarApiRepository(api);

    await expectLater(
      repository.readTasks(
        CalendarQuery(start: DateTime(2026, 10, 1), end: DateTime(2026, 10, 2)),
      ),
      throwsA(
        isA<CalendarFailure>().having(
          (CalendarFailure f) => f.kind,
          'kind',
          CalendarFailureKind.denied,
        ),
      ),
    );
  });

  test('targetTasksUseAssociatedUserIdAndPropagate403', () async {
    Map<String, Object?>? seen;
    final FieldApiTestHarness harness = FieldApiTestHarness((
      http.Request request,
    ) async {
      expect(request.headers['Authorization'], 'Bearer test-token');
      expect(request.url.path, '/api/tasks');
      expect(request.url.queryParameters['associatedUserId'], '77');
      expect(
        request.url.queryParametersAll.containsKey('associatedOnly'),
        isFalse,
        reason: 'associationUserId 与 associatedOnly=true 互斥，同时发送会 400',
      );
      expect(request.url.queryParametersAll['status'], <String>[
        'IN_PROGRESS',
        'TO_BE_CLOSED',
        'CLOSED',
      ]);
      seen = request.url.queryParameters;
      return jsonResponse(<String, Object?>{
        'items': <Object?>[taskSummary(31)],
        'page': 0,
        'size': 20,
        'total': 1,
        'last': true,
      });
    });
    final api = await harness.build();
    addTearDown(harness.dispose);
    final CalendarApiRepository repository = CalendarApiRepository(
      api,
      personScopeId: '77',
    );
    final CalendarTaskPage page = await repository.readTasks(
      CalendarQuery(
        start: DateTime.utc(2026, 10, 1),
        end: DateTime.utc(2026, 10, 31),
        limit: 20,
      ),
    );
    expect(page.tasks.single.id, '31');
    expect(seen?['associatedUserId'], '77');

    final FieldApiTestHarness denied = FieldApiTestHarness(
      (http.Request request) async =>
          errorResponse(403, code: 'FORBIDDEN', message: '无权查看该员工任务'),
    );
    final deniedApi = await denied.build();
    addTearDown(denied.dispose);
    await expectLater(
      CalendarApiRepository(deniedApi, personScopeId: '77').readTasks(
        CalendarQuery(
          start: DateTime.utc(2026, 10, 1),
          end: DateTime.utc(2026, 10, 31),
          limit: 20,
        ),
      ),
      throwsA(
        isA<CalendarFailure>().having(
          (CalendarFailure failure) => failure.kind,
          'kind',
          CalendarFailureKind.denied,
        ),
      ),
    );
    expect(
      denied.requests.single.url.queryParameters['associatedUserId'],
      '77',
    );
    expect(
      denied.requests.single.url.queryParametersAll.containsKey(
        'associatedOnly',
      ),
      isFalse,
    );
  });

  test('非法 offset/limit 明确失败且不发请求，不伪造空页', () async {
    final FieldApiTestHarness harness = FieldApiTestHarness(
      (http.Request request) async => fail('非法分页不应发请求'),
    );
    final api = await harness.build();
    addTearDown(harness.dispose);
    final CalendarApiRepository repository = CalendarApiRepository(api);

    for (final CalendarQuery query in <CalendarQuery>[
      CalendarQuery(
        start: DateTime(2026, 10, 1),
        end: DateTime(2026, 10, 2),
        limit: 0,
      ),
      CalendarQuery(
        start: DateTime(2026, 10, 1),
        end: DateTime(2026, 10, 2),
        offset: -1,
      ),
    ]) {
      await expectLater(
        repository.readTasks(query),
        throwsA(
          isA<CalendarFailure>().having(
            (CalendarFailure f) => f.kind,
            'kind',
            CalendarFailureKind.unknown,
          ),
        ),
      );
    }
    expect(harness.requests, isEmpty);
  });
}
