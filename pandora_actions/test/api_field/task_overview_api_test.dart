import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/time/business_time.dart';
import 'package:pandora_actions/core/ui/task_status.dart';
import 'package:pandora_actions/field/features/task_overview/api/task_overview_api_repository.dart';
import 'package:pandora_actions/field/features/task_overview/task_overview_repository.dart';

import 'support.dart';

Map<String, Object?> task(int id, {String status = 'IN_PROGRESS'}) => {
  'id': id,
  'name': '跨月任务 $id',
  'status': status,
  'creatorId': 5,
  'responsibleUserId': 6,
  'departmentId': 10,
  'startTime': '2025-01-01T00:00:00Z',
  'endTime': '2027-01-01T00:00:00Z',
  'detail': '真实进度说明',
  'assigneeIds': [6],
};

void main() {
  test('创建人与负责人同时筛选且后续页沿用条件，不扩大我的任务范围', () async {
    final harness = FieldApiTestHarness((request) async {
      if (request.url.path == '/api/tasks') {
        expect(request.url.queryParameters['creatorId'], '5');
        expect(request.url.queryParameters['responsibleUserId'], '6');
        expect(request.url.queryParameters['mineOnly'], 'true');
        return jsonResponse({
          'items': [task(7)],
          'total': 2,
          'last': request.url.queryParameters['page'] == '1',
        });
      }
      if (request.url.path == '/api/tasks/7') return jsonResponse(task(7));
      if (request.url.path == '/api/users/6') {
        return jsonResponse({'userId': 6, 'realName': '当前负责人'});
      }
      fail('unexpected request: ${request.url}');
    });
    final api = await harness.build();
    addTearDown(harness.dispose);
    final repo = TaskOverviewApiRepository(api, BusinessTime.defaults);
    for (final page in [0, 1]) {
      final result = await repo.loadPage(
        page,
        creatorId: 5,
        responsibleUserId: 6,
      );
      expect(result.items.single.responsible?.name, '当前负责人');
      expect(result.total, 2);
      expect(result.last, page == 1);
    }
    expect(harness.requests.where((r) => r.method != 'GET'), isEmpty);
  });

  test('人物筛选不保留被普通getter拒绝的归档或无权任务', () async {
    final harness = FieldApiTestHarness((request) async {
      if (request.url.path == '/api/tasks') {
        return jsonResponse({
          'items': [task(7), task(8)],
          'total': 2,
          'last': true,
        });
      }
      if (request.url.path == '/api/tasks/7') {
        return errorResponse(404, code: 'NOT_FOUND', message: '任务不存在');
      }
      if (request.url.path == '/api/tasks/8') {
        return errorResponse(403, code: 'FORBIDDEN', message: '无权查看');
      }
      fail('unexpected request: ${request.url}');
    });
    final api = await harness.build();
    addTearDown(harness.dispose);
    final result = await TaskOverviewApiRepository(
      api,
      BusinessTime.defaults,
    ).loadPage(0, creatorId: 5, responsibleUserId: 6);
    expect(result.items, isEmpty);
    expect(
      harness.requests.any((r) => r.url.path.contains('/archive')),
      isFalse,
    );
    expect(harness.requests.where((r) => r.method != 'GET'), isEmpty);
  });

  test('个人排序和置顶写入仅提交本人偏好', () async {
    final harness = FieldApiTestHarness((request) async {
      if (request.method == 'PUT') return jsonResponse(true);
      if (request.url.path == '/api/tasks') {
        return jsonResponse({
          'items': [
            {...task(7), 'pinned': true},
          ],
          'total': 1,
          'last': true,
        });
      }
      if (request.url.path == '/api/tasks/7') return jsonResponse(task(7));
      return jsonResponse({'userId': 6, 'realName': '关联人'});
    });
    final api = await harness.build();
    addTearDown(harness.dispose);
    final repo = TaskOverviewApiRepository(api, BusinessTime.defaults);
    final page = await repo.loadPage(0);
    expect(page.items.single.pinned, isTrue);
    final query = harness.requests
        .firstWhere((r) => r.url.path == '/api/tasks')
        .url
        .queryParameters;
    expect(query['personalOrder'], 'true');
    await repo.setPinned('7', false);
    final request = harness.requests.last;
    expect(request.url.path, '/api/tasks/7/pin');
    expect(request.method, 'PUT');
    expect(jsonDecode(request.body), {'pinned': false});
  });
  test('范围、状态、关键词与业务时区日期筛选完整传给服务端，支持跨月周界和重置', () async {
    final harness = FieldApiTestHarness(
      (request) async => jsonResponse({'items': [], 'total': 0, 'last': true}),
    );
    final api = await harness.build();
    addTearDown(harness.dispose);
    final repo = TaskOverviewApiRepository(
      api,
      BusinessTime.defaults,
      clock: () => DateTime.parse('2026-10-31T17:00:00Z'),
    );
    for (final entry in {
      OverviewPeriod.today: [
        '2026-10-31T16:00:00.000Z',
        '2026-11-01T15:59:59.999Z',
      ],
      OverviewPeriod.thisWeek: [
        '2026-10-25T16:00:00.000Z',
        '2026-11-01T15:59:59.999Z',
      ],
      OverviewPeriod.thisMonth: [
        '2026-10-31T16:00:00.000Z',
        '2026-11-30T15:59:59.999Z',
      ],
    }.entries) {
      for (final page in [0, 1]) {
        await repo.loadPage(
          page,
          statuses: {TaskStatus.ongoing},
          keyword: ' 包装 ',
          scope: OverviewScope.visible,
          period: entry.key,
        );
        final query = harness.requests.last.url.queryParameters;
        expect(query['rangeStart'], entry.value[0]);
        expect(query['rangeEnd'], entry.value[1]);
        expect(query['mineOnly'], 'false');
        expect(query.containsKey('eventType'), isFalse);
        expect(query['page'], '$page');
        expect(query['keyword'], '包装');
        expect(query['status'], 'IN_PROGRESS');
      }
    }
    await repo.loadPage(0);
    final query = harness.requests.last.url.queryParameters;
    expect(query['mineOnly'], 'true');
    expect(query.containsKey('eventType'), isFalse);
    expect(query.containsKey('rangeStart'), isFalse);
    expect(query.containsKey('rangeEnd'), isFalse);
    expect(query.containsKey('keyword'), isFalse);
    expect(query.containsKey('status'), isFalse);
  });

  test('范围映射 mineOnly，默认我的任务，不发送已删除的事件类型参数', () async {
    final harness = FieldApiTestHarness(
      (request) async => jsonResponse({'items': [], 'total': 0, 'last': true}),
    );
    final api = await harness.build();
    addTearDown(harness.dispose);
    final repo = TaskOverviewApiRepository(api, BusinessTime.defaults);

    await repo.loadPage(0);
    var query = harness.requests.last.url.queryParameters;
    expect(query['mineOnly'], 'true');
    expect(query.containsKey('eventType'), isFalse);

    await repo.loadPage(0, scope: OverviewScope.visible);
    query = harness.requests.last.url.queryParameters;
    expect(query['mineOnly'], 'false');
    expect(query.containsKey('eventType'), isFalse);

    await repo.loadPage(0, scope: OverviewScope.mine);
    query = harness.requests.last.url.queryParameters;
    expect(query['mineOnly'], 'true');
    expect(query.containsKey('eventType'), isFalse);
    expect(query.containsKey('associatedOnly'), isFalse);
  });

  test('负偏移业务时区与跨年周界按配置换算', () async {
    final harness = FieldApiTestHarness(
      (request) async => jsonResponse({'items': [], 'total': 0, 'last': true}),
    );
    final api = await harness.build();
    addTearDown(harness.dispose);
    final repo = TaskOverviewApiRepository(
      api,
      BusinessTime.parseOffset('-05:00'),
      clock: () => DateTime.parse('2027-01-01T01:00:00Z'),
    );
    await repo.loadPage(0, period: OverviewPeriod.thisWeek);
    final query = harness.requests.last.url.queryParameters;
    expect(query['rangeStart'], '2026-12-28T05:00:00.000Z');
    expect(query['rangeEnd'], '2027-01-04T04:59:59.999Z');
  });

  test('多个状态以并集参数交给服务端分页，全灭不请求', () async {
    final harness = FieldApiTestHarness((request) async {
      expect(request.url.queryParametersAll['status'], [
        'IN_PROGRESS',
        'CLOSED',
      ]);
      expect(request.url.queryParameters['keyword'], '林');
      return jsonResponse({'items': [], 'total': 0, 'last': true});
    });
    final api = await harness.build();
    addTearDown(harness.dispose);
    final repo = TaskOverviewApiRepository(api, BusinessTime.defaults);
    await repo.loadPage(
      0,
      statuses: {TaskStatus.ongoing, TaskStatus.closed},
      keyword: ' 林 ',
    );
    final calls = harness.requests.length;
    final empty = await repo.loadPage(0, statuses: {});
    expect(empty.total, 0);
    expect(harness.requests.length, calls);
  });

  test('详情状态与摘要不一致时按所选状态复核，不放回错误筛选结果', () async {
    final harness = FieldApiTestHarness((request) async {
      final path = request.url.path;
      if (path == '/api/tasks') {
        return jsonResponse({
          'items': [
            task(7, status: 'PENDING_REVIEW'),
            task(8, status: 'PENDING_REVIEW'),
          ],
          'total': 2,
          'last': true,
        });
      }
      if (path == '/api/tasks/7') {
        // 另一位审核人已通过：详情最终状态不再是待审核。
        return jsonResponse(task(7, status: 'IN_PROGRESS'));
      }
      if (path == '/api/tasks/8') {
        return jsonResponse(task(8, status: 'PENDING_REVIEW'));
      }
      if (path == '/api/users/6') {
        return jsonResponse({'userId': 6, 'realName': '林晓'});
      }
      return errorResponse(404, code: 'NOT_FOUND', message: '意外请求');
    });
    final api = await harness.build();
    addTearDown(harness.dispose);
    final repo = TaskOverviewApiRepository(api, BusinessTime.defaults);

    final pending = await repo.loadPage(
      0,
      statuses: {TaskStatus.pendingReview},
    );
    expect(pending.items.single.id, '8', reason: '只保留详情后仍为待审核的任务');
    expect(pending.total, 2, reason: '总数保持服务端筛选口径，不按本页复核结果改写');
    expect(pending.last, isTrue);

    final all = await repo.loadPage(0);
    expect(all.items.map((item) => item.id).toList(), [
      '7',
      '8',
    ], reason: '未选择状态时不因详情状态变化丢弃任务');
  });

  test('分页保留服务端全部可见集合，不加日期或创建人筛选，人员失败不丢任务', () async {
    final harness = FieldApiTestHarness((request) async {
      expect(request.headers['authorization'], isNotEmpty);
      if (request.url.path == '/api/tasks') {
        expect(request.url.queryParameters, {
          'page': '2',
          'size': '20',
          'mineOnly': 'true',
          'personalOrder': 'true',
        });
        return jsonResponse({
          'items': [task(7), task(8)],
          'total': 42,
          'last': true,
        });
      }
      if (request.url.path == '/api/tasks/8') {
        return errorResponse(403, code: 'FORBIDDEN', message: '权限已撤销');
      }
      if (request.url.path == '/api/tasks/7') return jsonResponse(task(7));
      return errorResponse(403, code: 'FORBIDDEN', message: '无权读取人员资料');
    });
    final api = await harness.build();
    addTearDown(harness.dispose);
    final result = await TaskOverviewApiRepository(
      api,
      BusinessTime.defaults,
    ).loadPage(2);
    expect(result.total, 42);
    expect(result.last, isTrue);
    expect(result.items.single.id, '7');
    expect(result.items.single.detail!.detail, '真实进度说明');
    expect(result.items.single.detail!.creator.id, '5');
    expect(result.items.single.detail!.assignees.single.name, '姓名不可用');
    expect(
      result.items.single.detail!.assignees.single.name,
      isNot(contains('6')),
      reason: '回退文案不得拼入用户 id',
    );
    expect(result.items.single.detailError, isNotNull);
    expect(
      harness.requests.any((request) => request.url.path == '/api/users/5'),
      isFalse,
      reason: '总表不展示创建人，不读取其资料',
    );
  });

  test('创建人资料不可读不影响已展示字段，也不产生补充读取失败', () async {
    final harness = FieldApiTestHarness((request) async {
      if (request.url.path == '/api/tasks') {
        return jsonResponse({
          'items': [task(7)],
          'total': 1,
          'last': true,
        });
      }
      if (request.url.path == '/api/tasks/7') return jsonResponse(task(7));
      if (request.url.path == '/api/users/6') {
        return jsonResponse({'userId': 6, 'realName': '林晓'});
      }
      if (request.url.path == '/api/users/5') {
        return errorResponse(403, code: 'FORBIDDEN', message: '无权读取创建人');
      }
      return errorResponse(500, code: 'INTERNAL_ERROR', message: '意外请求');
    });
    final api = await harness.build();
    addTearDown(harness.dispose);
    final result = await TaskOverviewApiRepository(
      api,
      BusinessTime.defaults,
    ).loadPage(0);
    expect(result.items.single.detail!.assignees.single.name, '林晓');
    expect(result.items.single.detailError, isNull);
    expect(
      harness.requests.any((request) => request.url.path == '/api/users/5'),
      isFalse,
    );
  });

  test('无效分页不冒充空态，补充请求身份失效整页失败', () async {
    for (final invalidPage in [true, false]) {
      final harness = FieldApiTestHarness((request) async {
        if (request.url.path == '/api/tasks') {
          return jsonResponse(
            invalidPage
                ? {'items': [], 'last': true}
                : {
                    'items': [task(7)],
                    'total': 1,
                    'last': true,
                  },
          );
        }
        return errorResponse(401, code: 'UNAUTHORIZED', message: '请重新登录');
      });
      final api = await harness.build();
      addTearDown(harness.dispose);
      await expectLater(
        TaskOverviewApiRepository(api, BusinessTime.defaults).loadPage(0),
        throwsA(
          isA<AppFailure>().having(
            (e) => e.kind,
            'kind',
            invalidPage
                ? FailureKind.malformedResponse
                : FailureKind.unauthorized,
          ),
        ),
      );
    }
  });
}
