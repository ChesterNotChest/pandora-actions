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
  String status = 'PENDING_REVIEW',
  List<int> assignees = const <int>[8],
  String startTime = '2026-10-01T01:00:00.000Z',
  String endTime = '2026-10-08T10:00:00.000Z',
}) => <String, Object?>{
  'id': id,
  'name': '待审核任务',
  'detail': '任务详情',
  'status': status,
  'source': creatorId == 42 ? 'PERSONAL' : 'COMPANY',
  'creatorId': creatorId,
  'startTime': startTime,
  'endTime': endTime,
  'completedTime': status == 'CLOSED' ? '2026-10-09T02:00:00.000Z' : null,
  'createdTime': '2026-09-30T02:00:00.000Z',
  'assigneeIds': assignees,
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
  for (final position in ['部门老总', '团队长', '创始人']) {
    test('审核资格遵循当前组织范围且刷新不缓存：$position', () async {
      bool inside = true;
      final harness = FieldApiTestHarness((request) async {
        switch (request.url.path) {
          case '/api/tasks/55':
            return jsonResponse(taskJson(assignees: []));
          case '/api/users/7':
            return jsonResponse(userJson(7, '创建者', '员工'));
          case '/api/users/42':
            return jsonResponse(userJson(42, '本人', position));
          case '/api/departments':
            return jsonResponse({
              'items': [
                {'deptId': 1, 'leaderId': 42},
              ],
              'last': true,
            });
          case '/api/user-departments':
            return jsonResponse([
              {'deptId': inside ? 1 : 2, 'userId': 7},
            ]);
          case '/api/teams':
            return jsonResponse({
              'items': [
                {'teamId': 1, 'leaderId': 42},
              ],
              'last': true,
            });
          case '/api/teams/1/members':
            return jsonResponse({
              'items': inside
                  ? [
                      {'userId': 7},
                    ]
                  : [],
              'last': true,
            });
          default:
            fail('unexpected request: ${request.url}');
        }
      });
      final api = await harness.build();
      addTearDown(harness.dispose);
      final repo = TaskDetailApiRepository(api);
      expect(
        (await repo.loadTask('55')).availableActions,
        contains(TaskDetailAction.accept),
      );
      inside = false;
      final refreshed = await repo.loadTask('55');
      expect(
        refreshed.availableActions.contains(TaskDetailAction.accept),
        position == '创始人',
      );
    });
  }

  for (final position in ['部门老总', '团队长']) {
    test('组织范围预判失败不阻断详情且不显示审核：$position', () async {
      final failingPath = position == '部门老总'
          ? '/api/departments'
          : '/api/teams';
      final harness = FieldApiTestHarness((request) async {
        if (request.url.path == '/api/departments' ||
            request.url.path == '/api/teams') {
          expect(request.url.path, failingPath);
          return errorResponse(
            500,
            code: 'INTERNAL_ERROR',
            message: '组织范围读取失败',
          );
        }
        switch (request.url.path) {
          case '/api/tasks/55':
            return jsonResponse(taskJson(assignees: []));
          case '/api/users/7':
            return jsonResponse(userJson(7, '创建者', '员工'));
          case '/api/users/42':
            return jsonResponse(userJson(42, '本人', position));
          default:
            fail('unexpected request: ${request.url}');
        }
      });
      final api = await harness.build();
      addTearDown(harness.dispose);
      final view = await TaskDetailApiRepository(api).loadTask('55');
      expect(view.name, '待审核任务');
      expect(view.creator.name, '创建者');
      expect(view.viewerRole, TaskViewerRole.other);
      expect(view.availableActions, isEmpty);
    });
  }

  for (final accept in [true, false]) {
    test('关闭申请通过生成 DTO 解码并审核：$accept', () async {
      final harness = FieldApiTestHarness((request) async {
        if (request.url.path == '/api/tasks/55') {
          return jsonResponse(taskJson(status: 'TO_BE_CLOSED', assignees: []));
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
          return jsonResponse(userJson(42, '上级', '部门老总'));
        }
        return errorResponse(404, code: 'NOT_FOUND', message: 'unexpected');
      });
      final api = await harness.build();
      addTearDown(harness.dispose);
      final repository = TaskDetailApiRepository(api);
      final pending = await repository.loadTask('55');
      expect(pending.status.label, '待关闭');
      expect(pending.completedAt, isNull);
      expect(pending.availableActions, {
        TaskDetailAction.accept,
        TaskDetailAction.reject,
      });
      final result = accept
          ? await repository.acceptTask('55')
          : await repository.rejectTask('55');
      expect(result.status.label, accept ? '已关闭' : '进行中');
      expect(result.completedAt != null, accept);
    });
  }

  test('任务详情从生成 DTO 解码用户姓名、职位资格并调用审核', () async {
    final FieldApiTestHarness harness = FieldApiTestHarness((
      http.Request request,
    ) async {
      if (request.url.path == '/api/tasks/55' && request.method == 'GET') {
        return jsonResponse(taskJson());
      }
      if (request.url.path == '/api/users/7') {
        return jsonResponse(userJson(7, '创建者', '员工'));
      }
      if (request.url.path == '/api/users/8') {
        return jsonResponse(userJson(8, '关联人', '员工'));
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
      if (request.url.path == '/api/users') {
        return jsonResponse(<String, Object?>{
          'items': <Object?>[
            <String, Object?>{
              'userId': 7,
              'username': 'u7',
              'realName': '创建者',
              'position': '员工',
              'status': 'ENABLED',
            },
            <String, Object?>{
              'userId': 42,
              'username': 'me',
              'realName': '本人',
              'position': '部门老总',
              'status': 'ENABLED',
            },
          ],
          'page': 0,
          'size': 100,
          'total': 2,
          'last': true,
        });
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
      return errorResponse(404, code: 'NOT_FOUND', message: 'unexpected');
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
    expect(view.viewerRole, isNot(TaskViewerRole.creator));

    final TaskDetailView accepted = await repository.acceptTask('55');
    expect(accepted.status.label, '进行中');
    expect(
      harness.requests.every(
        (r) => r.headers['Authorization'] == 'Bearer test-token',
      ),
      isTrue,
    );
  });

  test('任务创建、编辑关联人、删除全部走生成 DTO 请求体', () async {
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
    expect(loaded.viewerRole, TaskViewerRole.creator);
    expect(harness.requests.where((r) => r.url.path == '/api/users'), isEmpty);
    expect(loaded.availableActions, contains(TaskDetailAction.edit));
    expect(loaded.availableActions, contains(TaskDetailAction.delete));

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

    await repository.deleteTask('55');
    final List<String> writes = harness.requests
        .where((http.Request r) => r.method != 'GET')
        .map((http.Request r) => '${r.method} ${r.url.path}')
        .toList();
    expect(writes, contains('POST /api/tasks'));
    expect(writes, contains('PUT /api/tasks/55'));
    expect(writes, contains('PUT /api/tasks/55/assignees'));
    expect(writes, contains('DELETE /api/tasks/55'));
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
