import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:pandora_actions/core/time/business_time.dart';
import 'package:pandora_actions/field/features/annotations/annotation_repository.dart';
import 'package:pandora_actions/field/features/task_detail/api/task_detail_api_repository.dart';
import 'package:pandora_actions/field/features/task_detail/task_detail_models.dart';

import 'support.dart';

Map<String, Object?> taskJson({
  int id = 55,
  int creatorId = 7,
  int? responsibleUserId,
  String status = 'PENDING_REVIEW',
  List<int> assignees = const <int>[8],
  String startTime = '2026-10-01T01:00:00.000Z',
  String endTime = '2026-10-08T10:00:00.000Z',
  bool? reviewEligible,
}) => <String, Object?>{
  'id': id,
  'name': '待审核任务',
  'detail': '任务详情',
  'status': status,
  'source': creatorId == 42 ? 'PERSONAL' : 'COMPANY',
  'creatorId': creatorId,
  'responsibleUserId': responsibleUserId ?? creatorId,
  'departmentId': 10,
  'startTime': startTime,
  'endTime': endTime,
  'completedTime': status == 'CLOSED' ? '2026-10-09T02:00:00.000Z' : null,
  'createdTime': '2026-09-30T02:00:00.000Z',
  'assigneeIds': assignees,
  'reviewEligible': ?reviewEligible,
};

Map<String, Object?> userJson(int id, String name, String position) =>
    <String, Object?>{
      'userId': id,
      'username': 'u$id',
      'realName': name,
      'age': null,
      'position': position,
      'phone': null,
      'mbti': null,
      'status': 'ENABLED',
      'createdAt': '2026-01-01T00:00:00.000Z',
      'updatedAt': '2026-01-01T00:00:00.000Z',
    };

void main() {
  test('交接专用接口保留负责人并绑定申请和通知', () async {
    final harness = FieldApiTestHarness((request) async {
      if (request.url.path == '/api/tasks/55' && request.method == 'GET') {
        return jsonResponse({
          ...taskJson(creatorId: 42, assignees: []),
          'handoverRequest': {
            'id': 9,
            'targetResponsibleUserId': 8,
            'reviewEligible': true,
          },
        });
      }
      if (request.url.path == '/api/users/42') {
        return jsonResponse(userJson(42, '原负责人', '员工'));
      }
      if (request.url.path == '/api/users/8') {
        return jsonResponse(userJson(8, '目标', '员工'));
      }
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      if (request.url.path == '/api/tasks/55/handover-requests') {
        expect(body, {
          'targetResponsibleUserId': 8,
          'idempotencyKey': 'retry-1',
        });
      } else {
        expect(request.url.path, '/api/tasks/55/handover-requests/9/review');
        expect(body, {'decision': 'REJECT', 'requestNotificationId': 17});
      }
      return jsonResponse(taskJson(creatorId: 42, assignees: []));
    });
    final api = await harness.build();
    addTearDown(harness.dispose);
    final repo = TaskDetailApiRepository(api);
    final view = await repo.loadTask('55');
    expect(view.responsible?.name, '原负责人');
    expect(view.handover?.target.name, '目标');
    expect(view.handover?.reviewEligible, isTrue);
    await repo.requestHandover('55', '8', 'retry-1');
    await repo.reviewHandover('55', 9, false, notificationId: 17);
  });
  test('普通创建上下文使用当前部门，候选池人员没有创建资格', () async {
    var assigned = true;
    final harness = FieldApiTestHarness((request) async {
      expect(request.url.path, '/api/users/42');
      return jsonResponse({
        ...userJson(42, '本人', '员工'),
        'department': assigned ? {'deptId': 10, 'deptName': '研发部'} : null,
      });
    });
    final api = await harness.build();
    addTearDown(harness.dispose);
    final repo = TaskDetailApiRepository(api);
    final inDepartment = await repo.loadCreationContext();
    expect(inDepartment.mayCreate, isTrue);
    expect(inDepartment.chooseDepartment, isFalse);
    expect(inDepartment.departmentId, 10);
    expect(inDepartment.departments, {10: '研发部'});
    assigned = false;
    final pool = await repo.loadCreationContext();
    expect(pool.mayCreate, isFalse);
    expect(pool.departmentId, isNull);
    expect(harness.requests, hasLength(2));
  });

  test('创始人与管理员加载有效部门所有页但不自动选中', () async {
    for (final role in ['创始人', '管理员']) {
      final harness = FieldApiTestHarness((request) async {
        if (request.url.path == '/api/users/42') {
          return jsonResponse(userJson(42, '本人', role));
        }
        expect(request.url.path, '/api/departments');
        final page = int.parse(request.url.queryParameters['page']!);
        return jsonResponse({
          'items': [
            {
              'deptId': page == 0 ? 10 : 20,
              'deptName': page == 0 ? '研发部' : '产品部',
              'restrictedBusiness': false,
            },
          ],
          'total': 2,
          'last': page == 1,
        });
      });
      final api = await harness.build();
      addTearDown(harness.dispose);
      final context = await TaskDetailApiRepository(api).loadCreationContext();
      expect(context.chooseDepartment, isTrue);
      expect(context.departmentId, isNull);
      expect(context.departments, {10: '研发部', 20: '产品部'});
      expect(harness.requests, hasLength(3));
    }
  });

  test('创建只提交显式部门且不提交任务负责人或旧归属字段', () async {
    final harness = FieldApiTestHarness((request) async {
      if (request.method == 'POST') {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        expect(body['departmentId'], 20);
        for (final key in [
          'responsibleUserId',
          'responsible_user_id',
          'creatorId',
          'deptId',
          'teamId',
        ]) {
          expect(body.containsKey(key), isFalse);
        }
        return jsonResponse({
          'task': taskJson(creatorId: 42, assignees: [])..['departmentId'] = 20,
        });
      }
      expect(request.url.path, '/api/users/42');
      return jsonResponse(userJson(42, '本人', '管理员'));
    });
    final api = await harness.build();
    addTearDown(harness.dispose);
    final result = await TaskDetailApiRepository(api).createTask(
      TaskDetailDraft(
        name: '显式部门',
        detail: '',
        startAt: DateTime.utc(2026, 10, 1),
        deadline: DateTime.utc(2026, 10, 2),
        assignees: const [],
        departmentId: 20,
      ),
    );
    expect(result.departmentId, 20);
    expect(result.responsible?.id, result.creator.id);
    expect(harness.requests.where((r) => r.method == 'POST'), hasLength(1));
  });

  test('创建请求携带 customerIds 且不补发绑定', () async {
    final harness = FieldApiTestHarness((request) async {
      if (request.method == 'POST' && request.url.path == '/api/tasks') {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        expect(body['customerIds'], <int>[5, 6]);
        return jsonResponse({
          'task': taskJson(creatorId: 42, assignees: <int>[]),
        });
      }
      if (request.url.path == '/api/users/42') {
        return jsonResponse(userJson(42, '本人', '员工'));
      }
      fail('unexpected request: ${request.url}');
    });
    final api = await harness.build();
    addTearDown(harness.dispose);
    final result = await TaskDetailApiRepository(api).createTask(
      TaskDetailDraft(
        name: '带客户任务',
        detail: '',
        startAt: DateTime.utc(2026, 10, 1),
        deadline: DateTime.utc(2026, 10, 2),
        assignees: const [],
        departmentId: 10,
        customerIds: const <int>[5, 6],
      ),
    );
    expect(result.id, '55');
    expect(
      harness.requests.where(
        (request) =>
            request.url.path.contains('/customers/') &&
            request.url.path != '/api/customers',
      ),
      isEmpty,
      reason: '客户关系必须随创建一次提交，不得创建后补发绑定',
    );
  });

  test('顺延后仅当前负责人获得维护入口且历史创建人保持不变', () async {
    var creatorId = 7;
    var responsibleId = 42;
    const eligible = false;
    final harness = FieldApiTestHarness((request) async {
      if (request.url.path == '/api/tasks/55') {
        return jsonResponse(
          taskJson(
            creatorId: creatorId,
            responsibleUserId: responsibleId,
            status: 'IN_PROGRESS',
            assignees: [],
            reviewEligible: eligible,
          ),
        );
      }
      if (request.url.path == '/api/users/7') {
        return jsonResponse(userJson(7, '历史创建人', '员工'));
      }
      if (request.url.path == '/api/users/42') {
        return jsonResponse(userJson(42, '当前负责人', '部门老总'));
      }
      fail('unexpected request: ${request.url}');
    });
    final api = await harness.build();
    addTearDown(harness.dispose);
    final repo = TaskDetailApiRepository(api);
    final current = await repo.loadTask('55');
    expect(current.creator.id, '7');
    expect(current.responsible?.id, '42');
    expect(current.departmentId, 10);
    expect(current.availableActions, {
      TaskDetailAction.edit,
      TaskDetailAction.terminate,
    });
    creatorId = 42;
    responsibleId = 7;
    final former = await repo.loadTask('55');
    expect(former.creator.id, '42');
    expect(former.responsible?.id, '7');
    expect(former.availableActions, isEmpty);
  });

  test('缺少负责人或所属部门的详情拒绝读取且不以创建人回退', () async {
    final raw = taskJson(creatorId: 42, assignees: [])
      ..remove('responsibleUserId');
    final harness = FieldApiTestHarness((request) async => jsonResponse(raw));
    final api = await harness.build();
    addTearDown(harness.dispose);
    await expectLater(
      TaskDetailApiRepository(api).loadTask('55'),
      throwsA(isA<TaskDetailFailure>()),
    );
    expect(harness.requests.length, 1);
    raw['responsibleUserId'] = 42;
    raw.remove('departmentId');
    await expectLater(
      TaskDetailApiRepository(api).loadTask('55'),
      throwsA(isA<TaskDetailFailure>()),
    );
    expect(harness.requests.length, 2);
  });

  test('审核资格只消费服务端投影且不扫描组织目录', () async {
    for (final eligible in [true, false]) {
      final harness = FieldApiTestHarness((request) async {
        switch (request.url.path) {
          case '/api/tasks/55':
            return jsonResponse(
              taskJson(assignees: [], reviewEligible: eligible),
            );
          case '/api/users/7':
            return jsonResponse(userJson(7, '创建者', '员工'));
          default:
            fail('unexpected request: ${request.url}');
        }
      });
      final api = await harness.build();
      addTearDown(harness.dispose);
      final view = await TaskDetailApiRepository(api).loadTask('55');

      expect(
        view.viewerRole,
        eligible ? TaskViewerRole.strictSuperior : TaskViewerRole.other,
      );
      if (eligible) {
        expect(
          view.availableActions,
          containsAll(<TaskDetailAction>{
            TaskDetailAction.accept,
            TaskDetailAction.reject,
          }),
        );
      } else {
        expect(view.availableActions, isEmpty);
      }
      expect(
        harness.requests.where((r) => r.url.path == '/api/users'),
        isEmpty,
        reason: '任务详情不得扫描人员目录',
      );
      for (final path in <String>[
        '/api/departments',
        '/api/teams',
        '/api/user-departments',
      ]) {
        expect(
          harness.requests.where((r) => r.url.path == path),
          isEmpty,
          reason: '任务详情不得扫描 $path',
        );
      }
      expect(
        harness.requests.where(
          (r) =>
              r.url.path.startsWith('/api/teams/') &&
              r.url.path.endsWith('/members'),
        ),
        isEmpty,
        reason: '任务详情不得扫描团队成员',
      );
    }
  });

  test('审核投影为 false 或缺失时详情可读且无审核动作', () async {
    Map<String, Object?> response = taskJson(
      assignees: [],
      reviewEligible: false,
    );
    final harness = FieldApiTestHarness((request) async {
      switch (request.url.path) {
        case '/api/tasks/55':
          return jsonResponse(response);
        case '/api/users/7':
          return jsonResponse(userJson(7, '创建者', '员工'));
        default:
          fail('unexpected request: ${request.url}');
      }
    });
    final api = await harness.build();
    addTearDown(harness.dispose);
    final repo = TaskDetailApiRepository(api);

    final withoutEligibility = await repo.loadTask('55');
    expect(withoutEligibility.name, '待审核任务');
    expect(withoutEligibility.status.label, '待审核');
    expect(withoutEligibility.detail, '任务详情');
    expect(withoutEligibility.viewerRole, TaskViewerRole.other);
    expect(withoutEligibility.availableActions, isEmpty);

    response = taskJson(assignees: []);
    final missing = await repo.loadTask('55');
    expect(missing.name, '待审核任务');
    expect(missing.status.label, '待审核');
    expect(missing.detail, '任务详情');
    expect(missing.viewerRole, TaskViewerRole.other);
    expect(missing.availableActions, isEmpty);
  });

  test('本人和不可审核状态不显示审核动作', () async {
    late Map<String, Object?> response;
    final harness = FieldApiTestHarness((request) async {
      switch (request.url.path) {
        case '/api/tasks/55':
          return jsonResponse(response);
        case '/api/users/7':
          return jsonResponse(userJson(7, '创建者', '员工'));
        case '/api/users/42':
          return jsonResponse(userJson(42, '本人', '部门老总'));
        default:
          fail('unexpected request: ${request.url}');
      }
    });
    final api = await harness.build();
    addTearDown(harness.dispose);
    final repo = TaskDetailApiRepository(api);

    response = taskJson(creatorId: 42, assignees: [], reviewEligible: true);
    final self = await repo.loadTask('55');
    expect(self.viewerRole, TaskViewerRole.responsible);
    expect(self.availableActions, <TaskDetailAction>{TaskDetailAction.edit});

    for (final status in ['IN_PROGRESS', 'REJECTED', 'CLOSED']) {
      response = taskJson(status: status, assignees: [], reviewEligible: true);
      final view = await repo.loadTask('55');
      expect(
        view.availableActions,
        isNot(contains(TaskDetailAction.accept)),
        reason: '$status 不可审核',
      );
      expect(
        view.availableActions,
        isNot(contains(TaskDetailAction.reject)),
        reason: '$status 不可审核',
      );
    }
  });

  for (final accept in [true, false]) {
    test('关闭申请通过生成 DTO 解码并审核：$accept', () async {
      final harness = FieldApiTestHarness((request) async {
        if (request.url.path == '/api/tasks/55') {
          return jsonResponse(
            taskJson(
              status: 'TO_BE_CLOSED',
              assignees: [],
              reviewEligible: true,
            ),
          );
        }
        if (request.url.path == '/api/tasks/55/review') {
          expect(
            jsonDecode(request.body)['decision'],
            accept ? 'ACCEPT' : 'REJECT',
          );
          return jsonResponse(
            taskJson(status: accept ? 'CLOSED' : 'IN_PROGRESS', assignees: []),
          );
        }
        if (request.url.path == '/api/users/7') {
          return jsonResponse(userJson(7, '创建者', '员工'));
        }
        fail('unexpected request: ${request.url}');
      });
      final api = await harness.build();
      addTearDown(harness.dispose);
      final repository = TaskDetailApiRepository(api);
      final pending = await repository.loadTask('55');
      expect(pending.status.label, '待验收');
      expect(pending.completedAt, isNull);
      expect(pending.availableActions, {
        TaskDetailAction.accept,
        TaskDetailAction.reject,
      });
      final result = accept
          ? await repository.acceptTask('55')
          : await repository.rejectTask('55');
      expect(result.status.label, accept ? '已完成' : '进行中');
      expect(result.completedAt != null, accept);
    });
  }

  test('任务详情从生成 DTO 解码用户姓名、职位资格并调用审核', () async {
    final FieldApiTestHarness harness = FieldApiTestHarness((
      http.Request request,
    ) async {
      if (request.url.path == '/api/tasks/55' && request.method == 'GET') {
        return jsonResponse(taskJson(reviewEligible: true));
      }
      if (request.url.path == '/api/users/7') {
        return jsonResponse(userJson(7, '创建者', '员工'));
      }
      if (request.url.path == '/api/users/8') {
        return jsonResponse(userJson(8, '关联人', '员工'));
      }
      if (request.url.path == '/api/tasks/55/review') {
        expect(request.method, 'POST');
        final Map<String, dynamic> body =
            jsonDecode(request.body) as Map<String, dynamic>;
        expect(body['decision'], 'ACCEPT');
        return jsonResponse(
          taskJson(status: 'IN_PROGRESS', assignees: <int>[8]),
        );
      }
      fail('unexpected request: ${request.url}');
    });
    final api = await harness.build();
    addTearDown(harness.dispose);
    final TaskDetailApiRepository repository = TaskDetailApiRepository(api);

    final TaskDetailView view = await repository.loadTask('55');
    expect(view.creator.name, '创建者');
    expect(view.assignees.single.name, '关联人');
    expect(view.viewerRole, TaskViewerRole.strictSuperior);
    expect(
      harness.requests.where((r) => r.url.path == '/api/users'),
      isEmpty,
      reason: '任务详情不扫描人员目录推断审核人是否存在',
    );
    expect(view.availableActions, contains(TaskDetailAction.accept));
    expect(view.availableActions, contains(TaskDetailAction.reject));
    expect(view.viewerRole, isNot(TaskViewerRole.responsible));

    final TaskDetailView accepted = await repository.acceptTask('55');
    expect(accepted.status.label, '进行中');
    expect(
      harness.requests.every(
        (r) => r.headers['Authorization'] == 'Bearer test-token',
      ),
      isTrue,
    );
  });

  test('任务创建、编辑关联人全部走生成 DTO 请求体且没有删除请求', () async {
    final FieldApiTestHarness harness = FieldApiTestHarness((
      http.Request request,
    ) async {
      if (request.url.path == '/api/tasks' && request.method == 'POST') {
        final Map<String, dynamic> body =
            jsonDecode(request.body) as Map<String, dynamic>;
        expect(body['name'], '新任务');
        expect(body['detail'], '详情');
        expect(body['assigneeUserIds'], <int>[8]);
        expect(body['initialTagIds'], <int>[3, 4]);
        expect(body.containsKey('creatorId'), isFalse);
        return jsonResponse(<String, Object?>{
          'task': taskJson(
            id: 60,
            creatorId: 42,
            status: 'IN_PROGRESS',
            assignees: <int>[8],
          ),
          'notice': null,
        });
      }
      if (request.url.path == '/api/tasks/55' && request.method == 'GET') {
        return jsonResponse(
          taskJson(creatorId: 42, status: 'IN_PROGRESS', assignees: <int>[8]),
        );
      }
      if (request.url.path == '/api/tasks/55' && request.method == 'PUT') {
        final Map<String, dynamic> body =
            jsonDecode(request.body) as Map<String, dynamic>;
        expect(body['name'], '编辑后的任务');
        expect(body.containsKey('status'), isFalse);
        expect(body.containsKey('initialTagIds'), isFalse);
        for (final key in [
          'departmentId',
          'responsibleUserId',
          'creatorId',
          'deptId',
          'teamId',
        ]) {
          expect(body.containsKey(key), isFalse, reason: '普通编辑不能修改归属或负责人');
        }
        return jsonResponse(<String, Object?>{
          'task': taskJson(
            creatorId: 42,
            status: 'IN_PROGRESS',
            assignees: <int>[8],
          ),
          'notice': null,
        });
      }
      if (request.url.path == '/api/tasks/55/assignees') {
        final Map<String, dynamic> body =
            jsonDecode(request.body) as Map<String, dynamic>;
        expect(body['userIds'], <int>[9]);
        expect(body.keys, unorderedEquals(['userIds']));
        return jsonResponse(
          taskJson(creatorId: 42, status: 'IN_PROGRESS', assignees: <int>[9]),
        );
      }
      if (request.url.path == '/api/users') {
        return jsonResponse(<String, Object?>{
          'items': <Object?>[
            <String, Object?>{
              'userId': 8,
              'username': 'u8',
              'realName': '关联人',
              'position': '员工',
              'status': 'ENABLED',
            },
            <String, Object?>{
              'userId': 9,
              'username': 'u9',
              'realName': '新关联人',
              'position': '员工',
              'status': 'ENABLED',
            },
            <String, Object?>{
              'userId': 42,
              'username': 'me',
              'realName': '本人',
              'position': '创始人',
              'status': 'ENABLED',
            },
          ],
          'page': 0,
          'size': 100,
          'total': 3,
          'last': true,
        });
      }
      if (request.url.path == '/api/users/8') {
        return jsonResponse(userJson(8, '关联人', '员工'));
      }
      if (request.url.path == '/api/users/42') {
        return jsonResponse(userJson(42, '本人', '创始人'));
      }
      if (request.url.path == '/api/users/9') {
        return jsonResponse(userJson(9, '新关联人', '员工'));
      }
      if (request.url.path == '/api/tasks/55' && request.method == 'DELETE') {
        return jsonResponse(null);
      }
      return errorResponse(404, code: 'NOT_FOUND', message: 'unexpected');
    });
    final api = await harness.build();
    addTearDown(harness.dispose);
    final TaskDetailApiRepository repository = TaskDetailApiRepository(api);

    final TaskDetailView created = await repository.createTask(
      TaskDetailDraft(
        name: '新任务',
        detail: '详情',
        startAt: DateTime(2026, 10, 1),
        deadline: DateTime(2026, 10, 8),
        assignees: const <TaskPerson>[TaskPerson(id: '8', name: '关联人')],
        initialTags: const <TagLabel>[
          TagLabel(3, '重要', '#FF0000'),
          TagLabel(4, '设计', '#00AA00'),
        ],
      ),
    );
    expect(created.id, '60');
    expect(created.status.label, '进行中');

    final TaskDetailView loaded = await repository.loadTask('55');
    expect(loaded.viewerRole, TaskViewerRole.responsible);
    expect(harness.requests.where((r) => r.url.path == '/api/users'), isEmpty);
    expect(loaded.availableActions, contains(TaskDetailAction.edit));
    expect(loaded.availableActions, contains(TaskDetailAction.terminate));

    final TaskDetailView edited = await repository.editTask(
      '55',
      TaskDetailDraft(
        name: '编辑后的任务',
        detail: '任务详情',
        startAt: DateTime(2026, 10, 1),
        deadline: DateTime(2026, 10, 8),
        assignees: const <TaskPerson>[TaskPerson(id: '9', name: '新关联人')],
      ),
    );
    expect(edited.assignees.single.name, '新关联人');

    final List<String> writes = harness.requests
        .where((http.Request r) => r.method != 'GET')
        .map((http.Request r) => '${r.method} ${r.url.path}')
        .toList();
    expect(writes, contains('POST /api/tasks'));
    expect(writes, contains('PUT /api/tasks/55'));
    expect(writes, contains('PUT /api/tasks/55/assignees'));
    expect(writes, isNot(contains('DELETE /api/tasks/55')));
  });

  test('createRequest_keepsSelectedMinutesInBusinessTime', () async {
    final FieldApiTestHarness harness = FieldApiTestHarness((
      http.Request request,
    ) async {
      if (request.url.path == '/api/tasks' && request.method == 'POST') {
        final Map<String, dynamic> body =
            jsonDecode(request.body) as Map<String, dynamic>;
        // 业务墙钟 09:15 / 10:45（+05:30）→ UTC 03:45 / 05:15，分钟不丢。
        expect(body['startTime'], '2026-10-01T03:45:00.000Z');
        expect(body['endTime'], '2026-10-01T05:15:00.000Z');
        final Map<String, Object?> task = taskJson(
          id: 60,
          creatorId: 42,
          status: 'IN_PROGRESS',
          assignees: <int>[8],
        );
        task['startTime'] = '2026-10-01T03:45:00.000Z';
        task['endTime'] = '2026-10-01T05:15:00.000Z';
        return jsonResponse(<String, Object?>{'task': task, 'notice': null});
      }
      if (request.url.path == '/api/users/42') {
        return jsonResponse(userJson(42, '本人', '创始人'));
      }
      if (request.url.path == '/api/users/8') {
        return jsonResponse(userJson(8, '关联人', '员工'));
      }
      return errorResponse(404, code: 'NOT_FOUND', message: 'unexpected');
    });
    final api = await harness.build();
    addTearDown(harness.dispose);
    final TaskDetailApiRepository repository = TaskDetailApiRepository(
      api,
      time: BusinessTime.parseOffset('+05:30'),
    );

    final TaskDetailView created = await repository.createTask(
      TaskDetailDraft(
        name: '保留分钟',
        detail: '业务时区偏移',
        startAt: DateTime.utc(2026, 10, 1, 9, 15),
        deadline: DateTime.utc(2026, 10, 1, 10, 45),
        assignees: const <TaskPerson>[TaskPerson(id: '8', name: '关联人')],
      ),
    );

    expect(created.id, '60');
    expect(
      harness.requests
          .where((http.Request request) => request.method != 'GET')
          .map(
            (http.Request request) => '${request.method} ${request.url.path}',
          ),
      <String>['POST /api/tasks'],
    );
  });

  test('apiTaskDetail_editRoundTrip_preservesStoredMinutes', () async {
    final FieldApiTestHarness harness = FieldApiTestHarness((
      http.Request request,
    ) async {
      if (request.url.path == '/api/tasks/55' && request.method == 'GET') {
        return jsonResponse(
          taskJson(
            creatorId: 42,
            status: 'IN_PROGRESS',
            // +08:00 墙钟 09:15 / 10:29。
            startTime: '2026-10-01T01:15:00.000Z',
            endTime: '2026-10-01T02:29:00.000Z',
          ),
        );
      }
      if (request.url.path == '/api/tasks/55' && request.method == 'PUT') {
        final Map<String, dynamic> body =
            jsonDecode(request.body) as Map<String, dynamic>;
        // 只把开始日期改到 10 月 2 日；读取到的 09:15 / 10:29 必须原样回写。
        expect(body['startTime'], '2026-10-02T01:15:00.000Z');
        expect(body['endTime'], '2026-10-01T02:29:00.000Z');
        return jsonResponse(<String, Object?>{
          'task': taskJson(
            creatorId: 42,
            status: 'IN_PROGRESS',
            startTime: '2026-10-02T01:15:00.000Z',
            endTime: '2026-10-01T02:29:00.000Z',
          ),
          'notice': null,
        });
      }
      if (request.url.path == '/api/users/42') {
        return jsonResponse(userJson(42, '本人', '创始人'));
      }
      if (request.url.path == '/api/users/8') {
        return jsonResponse(userJson(8, '关联人', '员工'));
      }
      return errorResponse(404, code: 'NOT_FOUND', message: 'unexpected');
    });
    final api = await harness.build();
    addTearDown(harness.dispose);
    final TaskDetailApiRepository repository = TaskDetailApiRepository(
      api,
      time: BusinessTime.parseOffset('+08:00'),
    );

    final TaskDetailView view = await repository.loadTask('55');
    expect(view.startAt, DateTime.utc(2026, 10, 1, 9, 15));
    expect(view.deadline, DateTime.utc(2026, 10, 1, 10, 29));

    final TaskDetailDraft draft = TaskDetailDraft.fromView(view);
    expect(draft.startAt, DateTime.utc(2026, 10, 1, 9, 15));
    expect(draft.deadline, DateTime.utc(2026, 10, 1, 10, 29));

    // 表单日期控件只改日期；时分来自读取结果，不能在这里被补成 00:00。
    final DateTime editedStart = DateTime.utc(
      2026,
      10,
      2,
      draft.startAt.hour,
      draft.startAt.minute,
    );
    final TaskDetailView updated = await repository.editTask(
      '55',
      draft.copyWith(startAt: editedStart),
    );

    expect(updated.startAt, DateTime.utc(2026, 10, 2, 9, 15));
    expect(updated.deadline, DateTime.utc(2026, 10, 1, 10, 29));
  });

  test('apiTaskDetail_resubmitRoundTrip_preservesStoredMinutes', () async {
    final FieldApiTestHarness harness = FieldApiTestHarness((
      http.Request request,
    ) async {
      if (request.url.path == '/api/tasks/55' && request.method == 'GET') {
        return jsonResponse(
          taskJson(
            creatorId: 42,
            status: 'REJECTED',
            // +08:00 墙钟 09:15 / 10:29。
            startTime: '2026-10-01T01:15:00.000Z',
            endTime: '2026-10-01T02:29:00.000Z',
          ),
        );
      }
      if (request.url.path == '/api/tasks/55/resubmit') {
        final Map<String, dynamic> body =
            jsonDecode(request.body) as Map<String, dynamic>;
        expect(body['startTime'], '2026-10-02T01:15:00.000Z');
        expect(body['endTime'], '2026-10-01T02:29:00.000Z');
        expect(body.containsKey('initialTagIds'), isFalse);
        for (final key in [
          'departmentId',
          'responsibleUserId',
          'creatorId',
          'deptId',
          'teamId',
        ]) {
          expect(body.containsKey(key), isFalse, reason: '重提不能修改归属或负责人');
        }
        return jsonResponse(<String, Object?>{
          'task': taskJson(
            creatorId: 42,
            status: 'PENDING_REVIEW',
            startTime: '2026-10-02T01:15:00.000Z',
            endTime: '2026-10-01T02:29:00.000Z',
          ),
          'notice': null,
        });
      }
      if (request.url.path == '/api/users/42') {
        return jsonResponse(userJson(42, '本人', '创始人'));
      }
      if (request.url.path == '/api/users/8') {
        return jsonResponse(userJson(8, '关联人', '员工'));
      }
      return errorResponse(404, code: 'NOT_FOUND', message: 'unexpected');
    });
    final api = await harness.build();
    addTearDown(harness.dispose);
    final TaskDetailApiRepository repository = TaskDetailApiRepository(
      api,
      time: BusinessTime.parseOffset('+08:00'),
    );

    final TaskDetailView view = await repository.loadTask('55');
    expect(view.startAt, DateTime.utc(2026, 10, 1, 9, 15));
    expect(view.deadline, DateTime.utc(2026, 10, 1, 10, 29));

    final TaskDetailDraft draft = TaskDetailDraft.fromView(view);
    final DateTime editedStart = DateTime.utc(
      2026,
      10,
      2,
      draft.startAt.hour,
      draft.startAt.minute,
    );
    final TaskDetailView updated = await repository.resubmitTask(
      '55',
      draft.copyWith(startAt: editedStart),
    );

    expect(updated.startAt, DateTime.utc(2026, 10, 2, 9, 15));
    expect(updated.deadline, DateTime.utc(2026, 10, 1, 10, 29));
  });

  test('任务校验失败把服务端全部字段错误映射到表单字段', () async {
    final FieldApiTestHarness harness = FieldApiTestHarness(
      (http.Request request) async => errorResponse(
        400,
        code: 'VALIDATION_FAILED',
        message: '提交内容有误',
        fields: <String, String>{
          'name': '名称不能为空',
          'endTime': '结束时间不能早于开始时间',
          'initialTagIds': '初始标签不存在或已停用',
        },
      ),
    );
    final api = await harness.build();
    addTearDown(harness.dispose);
    final TaskDetailApiRepository repository = TaskDetailApiRepository(api);

    await expectLater(
      repository.createTask(
        TaskDetailDraft(
          name: 'x',
          detail: '',
          startAt: DateTime(2026, 10, 1),
          deadline: DateTime(2026, 10, 2),
          assignees: const <TaskPerson>[],
        ),
      ),
      throwsA(
        isA<TaskDetailFailure>()
            .having(
              (TaskDetailFailure f) => f.fieldErrors[TaskDraftField.name],
              'name error',
              '名称不能为空',
            )
            .having(
              (TaskDetailFailure f) => f.fieldErrors[TaskDraftField.deadline],
              'deadline error',
              '结束时间不能早于开始时间',
            )
            .having(
              (TaskDetailFailure f) =>
                  f.fieldErrors[TaskDraftField.initialTags],
              'initial tags error',
              '初始标签不存在或已停用',
            ),
      ),
    );
  });

  test('编辑内容已保存、关联人更新失败时标记 partialSaved 并给出明确文字', () async {
    final FieldApiTestHarness harness = FieldApiTestHarness((
      http.Request request,
    ) async {
      if (request.url.path == '/api/tasks/55' && request.method == 'PUT') {
        return jsonResponse(<String, Object?>{
          'task': taskJson(
            creatorId: 42,
            status: 'IN_PROGRESS',
            assignees: <int>[8],
          ),
          'notice': null,
        });
      }
      if (request.url.path == '/api/tasks/55/assignees') {
        return errorResponse(500, code: 'INTERNAL_ERROR', message: '关联人写入失败');
      }
      return errorResponse(404, code: 'NOT_FOUND', message: 'unexpected');
    });
    final api = await harness.build();
    addTearDown(harness.dispose);
    final TaskDetailApiRepository repository = TaskDetailApiRepository(api);

    await expectLater(
      repository.editTask(
        '55',
        TaskDetailDraft(
          name: '新名称',
          detail: '',
          startAt: DateTime(2026, 10, 1),
          deadline: DateTime(2026, 10, 2),
          assignees: const <TaskPerson>[TaskPerson(id: '9', name: '新关联人')],
        ),
      ),
      throwsA(
        isA<TaskDetailFailure>()
            .having(
              (TaskDetailFailure f) => f.partialSaved,
              'partialSaved',
              isTrue,
            )
            .having(
              (TaskDetailFailure f) => f.userMessage,
              'message',
              contains('任务内容已保存，关联人员更新未完成'),
            )
            .having(
              (TaskDetailFailure f) => f.kind,
              'kind',
              TaskDetailFailureKind.serverError,
            ),
      ),
    );
    expect(harness.requests.map((r) => '${r.method} ${r.url.path}'), <String>[
      'PUT /api/tasks/55',
      'PUT /api/tasks/55/assignees',
    ]);
  });

  test('内容保存后仅详情人员补全失败时仍标记 partialSaved', () async {
    final FieldApiTestHarness harness = FieldApiTestHarness((
      http.Request request,
    ) async {
      if (request.url.path == '/api/tasks/55' && request.method == 'PUT') {
        return jsonResponse(<String, Object?>{
          'task': taskJson(
            creatorId: 42,
            status: 'IN_PROGRESS',
            assignees: <int>[8],
          ),
          'notice': null,
        });
      }
      if (request.url.path == '/api/departments') {
        return jsonResponse({
          'items': [
            {'deptId': 1, 'leaderId': 42},
          ],
          'last': true,
        });
      }
      if (request.url.path == '/api/user-departments') {
        return jsonResponse([
          {'deptId': 1, 'userId': 7},
        ]);
      }
      if (request.url.path == '/api/users/42') {
        return jsonResponse(userJson(42, '本人', '部门老总'));
      }
      if (request.url.path == '/api/users/8') {
        return errorResponse(500, code: 'INTERNAL_ERROR', message: '人员读取失败');
      }
      return errorResponse(404, code: 'NOT_FOUND', message: 'unexpected');
    });
    final api = await harness.build();
    addTearDown(harness.dispose);
    final TaskDetailApiRepository repository = TaskDetailApiRepository(api);

    await expectLater(
      repository.editTask(
        '55',
        TaskDetailDraft(
          name: '新名称',
          detail: '',
          startAt: DateTime(2026, 10, 1),
          deadline: DateTime(2026, 10, 2),
          assignees: const <TaskPerson>[TaskPerson(id: '8', name: '关联人')],
        ),
      ),
      throwsA(
        isA<TaskDetailFailure>()
            .having(
              (TaskDetailFailure f) => f.partialSaved,
              'partialSaved',
              isTrue,
            )
            .having(
              (TaskDetailFailure f) => f.userMessage,
              'message',
              contains('详情人员信息刷新未完成'),
            ),
      ),
    );
  });

  test('编辑第一步被拒绝时不得标记 partialSaved', () async {
    final FieldApiTestHarness harness = FieldApiTestHarness(
      (http.Request request) async =>
          errorResponse(403, code: 'FORBIDDEN', message: '无权编辑'),
    );
    final api = await harness.build();
    addTearDown(harness.dispose);
    final TaskDetailApiRepository repository = TaskDetailApiRepository(api);

    await expectLater(
      repository.editTask(
        '55',
        TaskDetailDraft(
          name: '新名称',
          detail: '',
          startAt: DateTime(2026, 10, 1),
          deadline: DateTime(2026, 10, 2),
          assignees: const <TaskPerson>[TaskPerson(id: '9', name: '新关联人')],
        ),
      ),
      throwsA(
        isA<TaskDetailFailure>()
            .having(
              (TaskDetailFailure f) => f.partialSaved,
              'partialSaved',
              isFalse,
            )
            .having(
              (TaskDetailFailure f) => f.kind,
              'kind',
              TaskDetailFailureKind.forbidden,
            ),
      ),
    );
    expect(harness.requests.length, 1);
  });

  test('重提内容已提交、关联人更新失败时同样标记 partialSaved', () async {
    final FieldApiTestHarness harness = FieldApiTestHarness((
      http.Request request,
    ) async {
      if (request.url.path == '/api/tasks/55/resubmit') {
        return jsonResponse(<String, Object?>{
          'task': taskJson(
            creatorId: 42,
            status: 'PENDING_REVIEW',
            assignees: <int>[8],
          ),
          'notice': null,
        });
      }
      if (request.url.path == '/api/tasks/55/assignees') {
        return errorResponse(500, code: 'INTERNAL_ERROR', message: '关联人写入失败');
      }
      return errorResponse(404, code: 'NOT_FOUND', message: 'unexpected');
    });
    final api = await harness.build();
    addTearDown(harness.dispose);
    final TaskDetailApiRepository repository = TaskDetailApiRepository(api);

    await expectLater(
      repository.resubmitTask(
        '55',
        TaskDetailDraft(
          name: '重提内容',
          detail: '',
          startAt: DateTime(2026, 10, 1),
          deadline: DateTime(2026, 10, 2),
          assignees: const <TaskPerson>[TaskPerson(id: '9', name: '新关联人')],
        ),
      ),
      throwsA(
        isA<TaskDetailFailure>()
            .having(
              (TaskDetailFailure f) => f.partialSaved,
              'partialSaved',
              isTrue,
            )
            .having(
              (TaskDetailFailure f) => f.userMessage,
              'message',
              contains('任务内容已保存，关联人员更新未完成'),
            ),
      ),
    );
    expect(harness.requests.map((r) => '${r.method} ${r.url.path}'), <String>[
      'POST /api/tasks/55/resubmit',
      'PUT /api/tasks/55/assignees',
    ]);
  });

  test('编辑内容 2xx 但响应无法解析：标明写入已发生且不再发写请求', () async {
    final FieldApiTestHarness harness = FieldApiTestHarness((
      http.Request request,
    ) async {
      if (request.url.path == '/api/tasks/55' && request.method == 'PUT') {
        // 网关已接受写入，但响应体缺少 task：解析失败不等于没有写入。
        return jsonResponse(<String, Object?>{});
      }
      return errorResponse(404, code: 'NOT_FOUND', message: 'unexpected');
    });
    final api = await harness.build();
    addTearDown(harness.dispose);
    final TaskDetailApiRepository repository = TaskDetailApiRepository(api);

    await expectLater(
      repository.editTask(
        '55',
        TaskDetailDraft(
          name: '已写入但无法读取结果',
          detail: '',
          startAt: DateTime(2026, 10, 1),
          deadline: DateTime(2026, 10, 2),
          assignees: const <TaskPerson>[TaskPerson(id: '9', name: '新关联人')],
        ),
      ),
      throwsA(
        isA<TaskDetailFailure>()
            .having(
              (TaskDetailFailure f) => f.partialSaved,
              'partialSaved',
              isTrue,
            )
            .having(
              (TaskDetailFailure f) => f.userMessage,
              'message',
              contains('任务内容已保存'),
            )
            .having(
              (TaskDetailFailure f) => f.userMessage,
              'not unchanged',
              isNot(contains('没有变更')),
            ),
      ),
    );
    expect(harness.requests.map((r) => '${r.method} ${r.url.path}'), <String>[
      'PUT /api/tasks/55',
    ]);
  });

  test('重新提交 2xx 但响应无法解析：标明写入已发生且不再发关联人请求', () async {
    final FieldApiTestHarness harness = FieldApiTestHarness((
      http.Request request,
    ) async {
      if (request.url.path == '/api/tasks/55/resubmit') {
        return jsonResponse(<String, Object?>{});
      }
      return errorResponse(404, code: 'NOT_FOUND', message: 'unexpected');
    });
    final api = await harness.build();
    addTearDown(harness.dispose);
    final TaskDetailApiRepository repository = TaskDetailApiRepository(api);

    await expectLater(
      repository.resubmitTask(
        '55',
        TaskDetailDraft(
          name: '重提但无法读取结果',
          detail: '',
          startAt: DateTime(2026, 10, 1),
          deadline: DateTime(2026, 10, 2),
          assignees: const <TaskPerson>[TaskPerson(id: '9', name: '新关联人')],
        ),
      ),
      throwsA(
        isA<TaskDetailFailure>()
            .having(
              (TaskDetailFailure f) => f.partialSaved,
              'partialSaved',
              isTrue,
            )
            .having(
              (TaskDetailFailure f) => f.userMessage,
              'message',
              contains('已重新提交'),
            ),
      ),
    );
    expect(harness.requests.map((r) => '${r.method} ${r.url.path}'), <String>[
      'POST /api/tasks/55/resubmit',
    ]);
  });

  test('仅替换关联人 2xx 后详情刷新失败：标明关联人已保存', () async {
    final FieldApiTestHarness harness = FieldApiTestHarness((
      http.Request request,
    ) async {
      if (request.url.path == '/api/tasks/55/assignees') {
        return jsonResponse(
          taskJson(creatorId: 42, status: 'IN_PROGRESS', assignees: <int>[9]),
        );
      }
      if (request.url.path == '/api/departments') {
        return jsonResponse({
          'items': [
            {'deptId': 1, 'leaderId': 42},
          ],
          'last': true,
        });
      }
      if (request.url.path == '/api/user-departments') {
        return jsonResponse([
          {'deptId': 1, 'userId': 7},
        ]);
      }
      if (request.url.path == '/api/users/42') {
        return jsonResponse(userJson(42, '本人', '部门老总'));
      }
      if (request.url.path == '/api/users/9') {
        return errorResponse(500, code: 'INTERNAL_ERROR', message: '人员读取失败');
      }
      return errorResponse(404, code: 'NOT_FOUND', message: 'unexpected');
    });
    final api = await harness.build();
    addTearDown(harness.dispose);
    final TaskDetailApiRepository repository = TaskDetailApiRepository(api);

    await expectLater(
      repository.replaceAssignees('55', const <TaskPerson>[
        TaskPerson(id: '9', name: '新关联人'),
      ]),
      throwsA(
        isA<TaskDetailFailure>()
            .having(
              (TaskDetailFailure f) => f.partialSaved,
              'partialSaved',
              isTrue,
            )
            .having(
              (TaskDetailFailure f) => f.userMessage,
              'message',
              contains('关联人已保存'),
            )
            .having(
              (TaskDetailFailure f) => f.userMessage,
              'not unchanged',
              isNot(contains('没有变更')),
            ),
      ),
    );
    expect(
      harness.requests
          .where((r) => r.method != 'GET')
          .map((r) => '${r.method} ${r.url.path}'),
      <String>['PUT /api/tasks/55/assignees'],
    );
  });

  test('任务详情 404 与权限失败映射为不同领域失败', () async {
    var notFound = true;
    final FieldApiTestHarness harness = FieldApiTestHarness((
      http.Request request,
    ) async {
      if (notFound) {
        return errorResponse(404, code: 'NOT_FOUND', message: '任务不存在');
      }
      return errorResponse(403, code: 'FORBIDDEN', message: '无权查看');
    });
    final api = await harness.build();
    addTearDown(harness.dispose);
    final TaskDetailApiRepository repository = TaskDetailApiRepository(api);

    await expectLater(
      repository.loadTask('55'),
      throwsA(
        isA<TaskDetailFailure>().having(
          (TaskDetailFailure f) => f.kind,
          'kind',
          TaskDetailFailureKind.notFound,
        ),
      ),
    );
    notFound = false;
    await expectLater(
      repository.loadTask('55'),
      throwsA(
        isA<TaskDetailFailure>().having(
          (TaskDetailFailure f) => f.kind,
          'kind',
          TaskDetailFailureKind.forbidden,
        ),
      ),
    );
  });

  test('非法任务 ID 给出可行动文案，不暴露内部标识术语', () async {
    final FieldApiTestHarness harness = FieldApiTestHarness(
      (http.Request request) async => jsonResponse(<String, Object?>{}),
    );
    final api = await harness.build();
    addTearDown(harness.dispose);
    final TaskDetailApiRepository repository = TaskDetailApiRepository(api);

    await expectLater(
      repository.loadTask('bad'),
      throwsA(
        isA<TaskDetailFailure>()
            .having(
              (TaskDetailFailure f) => f.kind,
              'kind',
              TaskDetailFailureKind.notFound,
            )
            .having(
              (TaskDetailFailure f) => f.userMessage,
              'message',
              '任务不存在，请返回后重试。',
            ),
      ),
    );

    expect(harness.requests, isEmpty);
  });
}
