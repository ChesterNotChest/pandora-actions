import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:pandora_actions/field/features/calendar/api/calendar_api_repository.dart';
import 'package:pandora_actions/field/features/calendar/calendar_models.dart';
import 'package:pandora_actions/field/features/calendar/calendar_repository.dart';

import 'support.dart';

Map<String, Object?> task(int id) => <String, Object?>{
  'id': id,
  'name': '业务任务 $id',
  'status': 'IN_PROGRESS',
  'creatorId': 7,
  'startTime': '2026-10-19T01:00:00.000Z',
  'endTime': '2026-10-19T10:00:00.000Z',
};

/// 按请求中的 page/size 返回服务端分页切片，模拟后端在同一日期交集集合上分页。
http.Response pageFor(http.Request request, List<int> ids) {
  final int page = int.parse(request.url.queryParameters['page'] ?? '0');
  final int size = int.parse(request.url.queryParameters['size'] ?? '20');
  final int start = page * size;
  final int end = start + size < ids.length ? start + size : ids.length;
  return jsonResponse(<String, Object?>{
    'items': (start >= ids.length ? const <int>[] : ids.sublist(start, end))
        .map(task)
        .toList(),
    'page': page,
    'size': size,
    'total': ids.length,
    'last': end >= ids.length,
  });
}

http.Response detail(int id, {List<int>? assignees = const <int>[8, 9]}) =>
    jsonResponse(<String, Object?>{...task(id), 'assigneeIds': assignees});

CalendarQuery day({int offset = 0, int limit = 20}) => CalendarQuery(
  start: DateTime(2026, 10, 19),
  end: DateTime(2026, 10, 19),
  offset: offset,
  limit: limit,
);

void main() {
  test('日视图仅补全当前页详情，真实姓名/用户名映射且共享用户请求合并', () async {
    final FieldApiTestHarness harness = FieldApiTestHarness((request) async {
      switch (request.url.path) {
        case '/api/tasks':
          expect(
            request.url.queryParameters['rangeStart'],
            '2026-10-18T16:00:00.000Z',
          );
          expect(
            request.url.queryParameters['rangeEnd'],
            '2026-10-19T15:59:59.999Z',
          );
          return pageFor(request, <int>[1, 2, 3]);
        case '/api/tasks/1':
          return detail(1, assignees: <int>[8, 9, 8]);
        case '/api/tasks/2':
          return detail(2, assignees: <int>[9, 8]);
        case '/api/users/7':
          return jsonResponse(<String, Object?>{
            'userId': 7,
            'realName': '李维',
            'username': 'liwei',
          });
        case '/api/users/8':
          return jsonResponse(<String, Object?>{
            'userId': 8,
            'realName': '苏文岚',
          });
        case '/api/users/9':
          return jsonResponse(<String, Object?>{
            'userId': 9,
            'realName': '  ',
            'username': 'ChesterNotChest',
          });
        default:
          fail('Unexpected request ${request.url}');
      }
    });
    final repository = CalendarApiRepository(await harness.build());
    addTearDown(harness.dispose);
    final result = await repository.readTasks(day(limit: 2));
    expect(result.total, 3);
    expect(result.hasMore, isTrue);
    expect(result.tasks.map((t) => t.creatorName), <String>['李维', '李维']);
    expect(result.tasks.first.assigneeNames, <String>[
      '苏文岚',
      'ChesterNotChest',
    ]);
    expect(result.tasks.last.assigneeNames, <String>['ChesterNotChest', '苏文岚']);
    expect(
      result.tasks.every((t) => t.peopleLoaded && !t.peopleReadFailed),
      isTrue,
    );
    for (final id in <int>[7, 8, 9]) {
      expect(
        harness.requests.where((r) => r.url.path == '/api/users/$id'),
        hasLength(1),
      );
    }
    expect(harness.requests.any((r) => r.url.path == '/api/tasks/3'), isFalse);
    expect(
      harness.requests.every(
        (r) => r.headers['Authorization'] == 'Bearer test-token',
      ),
      isTrue,
    );
  });

  test('月周范围不读取人员，日视图刷新重新读姓名和关联关系', () async {
    String name = '原姓名';
    final harness = FieldApiTestHarness((request) async {
      if (request.url.path == '/api/tasks') return pageFor(request, <int>[1]);
      if (request.url.path == '/api/tasks/1') {
        return detail(1, assignees: <int>[]);
      }
      if (request.url.path == '/api/users/7') {
        return jsonResponse(<String, Object?>{'userId': 7, 'realName': name});
      }
      fail('Unexpected request ${request.url}');
    });
    final repository = CalendarApiRepository(await harness.build());
    addTearDown(harness.dispose);
    await repository.readTasks(
      CalendarQuery(start: DateTime(2026, 10, 1), end: DateTime(2026, 10, 31)),
    );
    await repository.readTasks(
      CalendarQuery(start: DateTime(2026, 10, 19), end: DateTime(2026, 10, 25)),
    );
    expect(harness.requests, hasLength(2));
    final first = await repository.readTasks(day());
    expect(first.tasks.single.creatorName, '原姓名');
    expect(first.tasks.single.assigneeNames, isEmpty);
    expect(first.tasks.single.peopleLoaded, isTrue);
    expect(first.tasks.single.peopleReadFailed, isFalse);
    name = '新姓名';
    expect((await repository.readTasks(day())).tasks.single.creatorName, '新姓名');
  });

  test('单个人员被拒绝时保留任务和已解析姓名，不伪装成无人关联', () async {
    final harness = FieldApiTestHarness((request) async {
      if (request.url.path == '/api/tasks') return pageFor(request, <int>[1]);
      if (request.url.path == '/api/tasks/1') {
        return detail(1, assignees: <int>[8]);
      }
      if (request.url.path == '/api/users/7') {
        return jsonResponse(<String, Object?>{'userId': 7, 'realName': '李维'});
      }
      return errorResponse(403, code: 'FORBIDDEN', message: '不可查看人员');
    });
    final repository = CalendarApiRepository(await harness.build());
    addTearDown(harness.dispose);
    final item = (await repository.readTasks(day())).tasks.single;
    expect(item.title, '业务任务 1');
    expect(item.creatorName, '李维');
    expect(item.peopleLoaded, isTrue);
    expect(item.peopleReadFailed, isTrue);
  });

  test('详情缺失创建者不伪造完整人员信息，后续刷新可以恢复', () async {
    bool broken = true;
    final harness = FieldApiTestHarness((request) async {
      if (request.url.path == '/api/tasks') return pageFor(request, <int>[1]);
      if (request.url.path == '/api/tasks/1') {
        return broken
            ? jsonResponse(<String, Object?>{
                ...task(1),
                'creatorId': null,
                'assigneeIds': <int>[],
              })
            : detail(1, assignees: <int>[]);
      }
      return jsonResponse(<String, Object?>{'userId': 7, 'realName': '李维'});
    });
    final repository = CalendarApiRepository(await harness.build());
    addTearDown(harness.dispose);
    final brokenItem = (await repository.readTasks(day())).tasks.single;
    expect(brokenItem.peopleLoaded, isFalse);
    expect(brokenItem.peopleReadFailed, isTrue);
    broken = false;
    final restored = (await repository.readTasks(day())).tasks.single;
    expect(restored.peopleReadFailed, isFalse);
    expect(restored.peopleLoaded, isTrue);
  });

  test('会话失效继续作为拒绝，不降级为任务已成功读取', () async {
    final harness = FieldApiTestHarness((request) async {
      if (request.url.path == '/api/tasks') return pageFor(request, <int>[1]);
      if (request.url.path == '/api/tasks/1') return detail(1);
      return errorResponse(401, code: 'UNAUTHORIZED', message: '登录失效');
    });
    final repository = CalendarApiRepository(await harness.build());
    addTearDown(harness.dispose);
    await expectLater(
      repository.readTasks(day()),
      throwsA(
        isA<CalendarFailure>().having(
          (e) => e.kind,
          'kind',
          CalendarFailureKind.denied,
        ),
      ),
    );
  });

  test('相同姓名不同人员保留两条，真实资料标识错误不显示错人', () async {
    final harness = FieldApiTestHarness((request) async {
      if (request.url.path == '/api/tasks') return pageFor(request, <int>[1]);
      if (request.url.path == '/api/tasks/1') return detail(1);
      if (request.url.path == '/api/users/7') {
        return jsonResponse(<String, Object?>{'userId': 999, 'realName': '错人'});
      }
      return jsonResponse(<String, Object?>{
        'userId': int.parse(request.url.pathSegments.last),
        'realName': '同名人员',
      });
    });
    final repository = CalendarApiRepository(await harness.build());
    addTearDown(harness.dispose);
    final item = (await repository.readTasks(day())).tasks.single;
    expect(item.creatorName, isNull);
    expect(item.assigneeNames, <String>['同名人员', '同名人员']);
    expect(item.peopleReadFailed, isTrue);
  });

  test('大量日任务详情的并发有界，后续分页不重复补全首批详情', () async {
    int active = 0;
    int peak = 0;
    final harness = FieldApiTestHarness((request) async {
      if (request.url.path == '/api/tasks') {
        return pageFor(request, List<int>.generate(12, (i) => i + 1));
      }
      if (request.url.path.startsWith('/api/tasks/')) {
        active++;
        if (active > peak) peak = active;
        await Future<void>.delayed(const Duration(milliseconds: 2));
        active--;
        return detail(
          int.parse(request.url.pathSegments.last),
          assignees: <int>[],
        );
      }
      return jsonResponse(<String, Object?>{'userId': 7, 'realName': '李维'});
    });
    final repository = CalendarApiRepository(await harness.build());
    addTearDown(harness.dispose);
    final result = await repository.readTasks(day(offset: 4, limit: 6));
    expect(result.tasks.map((t) => t.id), <String>[
      '5',
      '6',
      '7',
      '8',
      '9',
      '10',
    ]);
    // 第 1 页最后还有 11、12 未进入本窗口，所以即使该页 last=true，
    // 也不能把窗口判成已到末尾。
    expect(result.hasMore, isTrue);
    expect(result.total, 12);
    expect(peak, lessThanOrEqualTo(4));
    expect(
      harness.requests.where((r) => r.url.path.startsWith('/api/tasks/')),
      hasLength(6),
    );
  });
}
