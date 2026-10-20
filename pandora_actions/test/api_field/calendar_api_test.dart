import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:pandora_actions/field/features/calendar/api/calendar_api_repository.dart';
import 'package:pandora_actions/field/features/calendar/calendar_models.dart';
import 'package:pandora_actions/field/features/calendar/calendar_repository.dart';

import 'support.dart';

void main() {
  test('calendar 日期过滤传给服务端，并只读取目标分页', () async {
    final FieldApiTestHarness harness = FieldApiTestHarness((
      http.Request request,
    ) async {
      final int page = int.parse(request.url.queryParameters['page'] ?? '0');
      expect(request.url.queryParameters['size'], '1');
      expect(
        DateTime.parse(request.url.queryParameters['rangeStart']!),
        DateTime.utc(2026, 10, 1),
      );
      expect(
        DateTime.parse(request.url.queryParameters['rangeEnd']!),
        DateTime.utc(2026, 10, 10, 23, 59, 59, 999, 999),
      );
      if (page == 0) {
        return jsonResponse(<String, Object?>{
          'items': <Object?>[
            <String, Object?>{
              'id': 1,
              'name': '范围内一',
              'status': 'IN_PROGRESS',
              'startTime': '2026-10-02T09:00:00',
              'endTime': '2026-10-03T18:00:00',
              'creatorId': 7,
            },
          ],
          'page': 0,
          'size': 1,
          'total': 2,
          'last': false,
        });
      }
      return jsonResponse(<String, Object?>{
        'items': <Object?>[
          <String, Object?>{
            'id': 3,
            'name': '范围内二',
            'status': 'PENDING_REVIEW',
            'startTime': '2026-10-05T09:00:00',
            'endTime': '2026-10-05T18:00:00',
          },
        ],
        'page': 1,
        'size': 1,
        'total': 2,
        'last': true,
      });
    });
    final api = await harness.build();
    addTearDown(harness.dispose);
    final CalendarApiRepository repository = CalendarApiRepository(api);
    final CalendarQuery query = CalendarQuery(
      start: DateTime(2026, 10, 1),
      end: DateTime(2026, 10, 10),
      limit: 1,
    );

    final CalendarTaskPage first = await repository.readTasks(query);
    expect(first.tasks.single.id, '1');
    expect(first.hasMore, isTrue);
    expect(first.total, 2);
    expect(first.tasks.single.status?.label, '进行中');
    // 列表契约只有 creatorId，没有姓名/关联人姓名；不得把 id 编造成姓名。
    expect(first.tasks.single.creatorId, '7');
    expect(first.tasks.single.creatorName, isNull);
    expect(first.tasks.single.assigneeNames, isEmpty);
    expect(first.tasks.single.creatorLabel, '未提供');
    expect(first.tasks.single.assigneeLabel, '未提供');

    final CalendarTaskPage second = await repository.readTasks(
      query.copyWith(offset: 1),
    );
    expect(second.tasks.single.id, '3');
    expect(second.hasMore, isFalse);
    expect(second.tasks.single.status?.label, '待审核');

    expect(harness.requests.length, 2);
    expect(harness.requests.every((r) => r.url.path == '/api/tasks'), isTrue);
    expect(
      harness.requests.every(
        (r) => r.headers['Authorization'] == 'Bearer test-token',
      ),
      isTrue,
    );
  });

  test('calendar 403 映射为 denied；参数异常不伪造空页', () async {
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
}
