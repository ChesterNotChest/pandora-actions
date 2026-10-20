import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:pandora_actions/admin/features/api/admin_api_context.dart';
import 'package:pandora_actions/admin/features/task/api/backend_task_repository.dart';
import 'package:pandora_actions/admin/features/task/task_failures.dart';
import 'package:pandora_actions/admin/features/task/task_models.dart';
import 'package:pandora_actions/core/ui/task_status.dart';

import '../support/test_admin_api.dart';

void main() {
  late MockBackend backend;
  late BackendAdminTaskRepository repository;

  setUp(() {
    backend = MockBackend();
    repository = BackendAdminTaskRepository(
      AdminApiContext(
        api: backend.api,
        actor: const AdminActor(
          userId: '1',
          displayName: '管理员甲',
          positionName: '管理员',
        ),
      ),
    );
  });

  http.Response usersResponse(http.Request request) => ok(<String, dynamic>{
    'items': <Map<String, dynamic>>[
      <String, dynamic>{
        'userId': 1,
        'username': 'admin',
        'realName': '管理员甲',
        'position': '管理员',
        'status': 'ENABLED',
      },
      <String, dynamic>{
        'userId': 2,
        'username': 'member',
        'realName': '成员乙',
        'position': '员工',
        'status': 'ENABLED',
      },
      <String, dynamic>{
        'userId': 3,
        'username': 'other',
        'realName': '成员丙',
        'position': '员工',
        'status': 'ENABLED',
      },
    ],
    'page': 0,
    'size': 100,
    'total': 3,
    'last': true,
  });

  Map<String, dynamic> detail({
    int id = 5,
    String status = 'PENDING_REVIEW',
    List<int> assignees = const <int>[2],
  }) => <String, dynamic>{
    'id': id,
    'name': '目标拆解任务',
    'detail': '把目标拆成可执行步骤',
    'status': status,
    'source': 'COMPANY',
    'creatorId': 1,
    'startTime': '2026-10-01T01:00:00.000Z',
    'endTime': '2026-10-05T10:00:00.000Z',
    'completedTime': null,
    'createdTime': '2026-09-30T00:00:00.000Z',
    'assigneeIds': assignees,
  };

  Map<String, dynamic> summary({
    int id = 5,
    String status = 'PENDING_REVIEW',
  }) => <String, dynamic>{
    'id': id,
    'name': '目标拆解任务',
    'status': status,
    'source': 'COMPANY',
    'creatorId': 1,
    'startTime': '2026-10-01T01:00:00.000Z',
    'endTime': '2026-10-05T10:00:00.000Z',
  };

  test('列表读取摘要后逐条读取详情，映射创建者/关联人/状态', () async {
    backend.handler = (http.Request request) async {
      if (request.url.path == '/api/users') return usersResponse(request);
      if (request.url.path == '/api/tasks' && request.method == 'GET') {
        return ok(<String, dynamic>{
          'items': <Map<String, dynamic>>[summary()],
          'page': 0,
          'size': 20,
          'total': 1,
          'last': true,
        });
      }
      if (request.url.path == '/api/tasks/5' && request.method == 'GET') {
        return ok(detail());
      }
      return apiFail('NOT_FOUND', 'unexpected ${request.url}');
    };

    final page = await repository.listTasks(
      const TaskListQuery(status: TaskStatusFilter.pendingReview),
      offset: 0,
      limit: 20,
    );

    expect(page.items.single.status, TaskStatus.pendingReview);
    expect(page.items.single.creatorName, '管理员甲');
    expect(page.items.single.creatorPosition, TaskPosition.admin);
    expect(page.items.single.relatedUsers.single.name, '成员乙');
    expect(page.items.single.createdAt, DateTime.utc(2026, 9, 30, 8));
    expect(page.hasMore, isFalse);
    final listRequest = backend.requests.firstWhere(
      (request) => request.url.path == '/api/tasks',
    );
    expect(listRequest.url.queryParameters, <String, String>{
      'status': 'PENDING_REVIEW',
      'page': '0',
      'size': '20',
    });
  });

  test('新建任务提交名称/详情/起止时间/关联人', () async {
    backend.handler = (http.Request request) async {
      if (request.url.path == '/api/users') return usersResponse(request);
      if (request.url.path == '/api/tasks' && request.method == 'POST') {
        return ok(<String, dynamic>{
          'task': detail(id: 7, status: 'IN_PROGRESS', assignees: <int>[2]),
          'notice': '创建后进入进行中',
        });
      }
      return apiFail('NOT_FOUND', 'unexpected ${request.url}');
    };

    final result = await repository.createTask(
      TaskDraft(
        name: '新任务',
        detail: '说明',
        startAt: DateTime.utc(2026, 10, 1, 9),
        endAt: DateTime.utc(2026, 10, 2, 18),
        relatedUserIds: const <String>['2'],
      ),
    );

    expect(result.task.id, '7');
    expect(result.task.status, TaskStatus.ongoing);
    expect(result.notice, '创建后进入进行中');
    final createRequest = backend.requests.firstWhere(
      (request) => request.method == 'POST',
    );
    final body = requestJson(createRequest);
    expect(createRequest.url.path, '/api/tasks');
    expect(body['name'], '新任务');
    expect(body['detail'], '说明');
    expect(body['assigneeUserIds'], <int>[2]);
    expect(body['startTime'], '2026-10-01T01:00:00.000Z');
    expect(body['endTime'], '2026-10-02T10:00:00.000Z');
  });

  test('一般编辑先生成内容更新，关联人变化再提交替换并返回最终详情', () async {
    var assigneeCalls = 0;
    backend.handler = (http.Request request) async {
      if (request.url.path == '/api/users') return usersResponse(request);
      if (request.url.path == '/api/tasks/5' && request.method == 'GET') {
        return ok(detail(assignees: <int>[2]));
      }
      if (request.url.path == '/api/tasks/5' && request.method == 'PUT') {
        return ok(<String, dynamic>{
          'task': detail(status: 'IN_PROGRESS', assignees: <int>[2]),
          'notice': null,
        });
      }
      if (request.url.path == '/api/tasks/5/assignees' &&
          request.method == 'PUT') {
        assigneeCalls++;
        final body = requestJson(request);
        expect(body['userIds'], <int>[2, 3]);
        return ok(detail(status: 'PENDING_REVIEW', assignees: <int>[2, 3]));
      }
      return apiFail('NOT_FOUND', 'unexpected ${request.url}');
    };

    final result = await repository.updateTask(
      '5',
      TaskDraft(
        name: '修订后的任务',
        detail: '把目标拆成可执行步骤',
        startAt: DateTime.utc(2026, 10, 1, 9),
        endAt: DateTime.utc(2026, 10, 5, 18),
        relatedUserIds: const <String>['2', '3'],
      ),
    );

    expect(assigneeCalls, 1);
    expect(result.task.relatedUsers.map((u) => u.userId), <String>['2', '3']);
    expect(result.task.status, TaskStatus.pendingReview);
    final editBody = requestJson(
      backend.requests.firstWhere(
        (request) =>
            request.method == 'PUT' && request.url.path == '/api/tasks/5',
      ),
    );
    expect(editBody.containsKey('status'), isFalse);
  });

  /// 内容与当前详情完全相同，只用于验证「仅关联人变化」不会重写内容。
  TaskDraft assigneeOnlyDraft({
    List<String> relatedUserIds = const <String>['2', '3'],
  }) => TaskDraft(
    name: '目标拆解任务',
    detail: '把目标拆成可执行步骤',
    startAt: DateTime.utc(2026, 10, 1, 9),
    endAt: DateTime.utc(2026, 10, 5, 18),
    relatedUserIds: relatedUserIds,
  );

  test('仅修改关联人：只调用关联人端点，不重写任务内容', () async {
    backend.handler = (http.Request request) async {
      if (request.url.path == '/api/users') return usersResponse(request);
      if (request.url.path == '/api/tasks/5' && request.method == 'GET') {
        return ok(detail(assignees: <int>[2]));
      }
      if (request.url.path == '/api/tasks/5/assignees' &&
          request.method == 'PUT') {
        expect(requestJson(request)['userIds'], <int>[2, 3]);
        return ok(detail(status: 'PENDING_REVIEW', assignees: <int>[2, 3]));
      }
      return apiFail('NOT_FOUND', 'unexpected ${request.url}');
    };

    final result = await repository.updateTask('5', assigneeOnlyDraft());

    expect(result.task.status, TaskStatus.pendingReview);
    expect(result.task.relatedUsers.map((u) => u.userId), <String>['2', '3']);
    expect(
      backend.requests
          .where((request) => request.method != 'GET')
          .map((request) => '${request.method} ${request.url.path}'),
      <String>['PUT /api/tasks/5/assignees'],
    );
    expect(
      backend.requests.where(
        (request) =>
            request.method == 'PUT' && request.url.path == '/api/tasks/5',
      ),
      isEmpty,
    );
  });

  test('仅修改关联人失败：不标记内容已保存', () async {
    backend.handler = (http.Request request) async {
      if (request.url.path == '/api/tasks/5' && request.method == 'GET') {
        return ok(detail(assignees: <int>[2]));
      }
      if (request.url.path == '/api/tasks/5/assignees') {
        return apiFail('INTERNAL_ERROR', '关联人保存失败', status: 500);
      }
      return apiFail('NOT_FOUND', 'unexpected ${request.url}');
    };

    await expectLater(
      repository.updateTask('5', assigneeOnlyDraft()),
      throwsA(
        isA<TaskFailure>()
            .having((failure) => failure.partialSaved, 'partialSaved', isFalse)
            .having(
              (failure) => failure.writeConfirmed,
              'writeConfirmed',
              isFalse,
            )
            .having(
              (failure) => failure.displayMessage,
              'displayMessage',
              contains('数据没有变更'),
            ),
      ),
    );

    expect(
      backend.requests.map(
        (request) => '${request.method} ${request.url.path}',
      ),
      <String>['GET /api/tasks/5', 'PUT /api/tasks/5/assignees'],
    );
  });

  test('仅修改关联人 2xx 后人员目录刷新失败：标明写入已发生', () async {
    backend.handler = (http.Request request) async {
      if (request.url.path == '/api/tasks/5' && request.method == 'GET') {
        return ok(detail(assignees: <int>[2]));
      }
      if (request.url.path == '/api/tasks/5/assignees') {
        return ok(detail(assignees: <int>[2, 3]));
      }
      if (request.url.path == '/api/users') {
        return apiFail('INTERNAL_ERROR', '人员目录读取失败', status: 500);
      }
      return apiFail('NOT_FOUND', 'unexpected ${request.url}');
    };

    await expectLater(
      repository.updateTask('5', assigneeOnlyDraft()),
      throwsA(
        isA<TaskFailure>()
            .having((failure) => failure.partialSaved, 'partialSaved', isFalse)
            .having(
              (failure) => failure.writeConfirmed,
              'writeConfirmed',
              isTrue,
            )
            .having(
              (failure) => failure.displayMessage,
              'displayMessage',
              contains('任务已保存'),
            )
            .having(
              (failure) => failure.displayMessage,
              'not unchanged',
              isNot(contains('数据没有变更')),
            ),
      ),
    );

    expect(
      backend.requests.map(
        (request) => '${request.method} ${request.url.path}',
      ),
      <String>[
        'GET /api/tasks/5',
        'PUT /api/tasks/5/assignees',
        'GET /api/users',
      ],
    );
  });

  TaskDraft editDraft({
    List<String> relatedUserIds = const <String>['2', '3'],
  }) => TaskDraft(
    name: '修订后的任务',
    detail: '把目标拆成可执行步骤',
    startAt: DateTime.utc(2026, 10, 1, 9),
    endAt: DateTime.utc(2026, 10, 5, 18),
    relatedUserIds: relatedUserIds,
  );

  test('仅替换关联人端点：不发内容 PUT、不读取任务详情', () async {
    backend.handler = (http.Request request) async {
      if (request.url.path == '/api/users') return usersResponse(request);
      if (request.url.path == '/api/tasks/5/assignees' &&
          request.method == 'PUT') {
        expect(requestJson(request)['userIds'], <int>[2, 3]);
        return ok(detail(status: 'PENDING_REVIEW', assignees: <int>[2, 3]));
      }
      return apiFail('NOT_FOUND', 'unexpected ${request.url}');
    };

    final result = await repository.replaceAssignees('5', <String>['2', '3']);

    expect(result.task.status, TaskStatus.pendingReview);
    expect(result.task.relatedUsers.map((u) => u.userId), <String>['2', '3']);
    expect(
      backend.requests
          .where((request) => request.method != 'GET')
          .map((request) => '${request.method} ${request.url.path}'),
      <String>['PUT /api/tasks/5/assignees'],
    );
    expect(
      backend.requests.where(
        (request) =>
            request.method == 'GET' && request.url.path == '/api/tasks/5',
      ),
      isEmpty,
    );
  });

  test('仅替换关联人 2xx 后人员目录刷新失败：标明写入已发生', () async {
    backend.handler = (http.Request request) async {
      if (request.url.path == '/api/tasks/5/assignees') {
        return ok(detail(assignees: <int>[2, 3]));
      }
      if (request.url.path == '/api/users') {
        return apiFail('INTERNAL_ERROR', '人员目录读取失败', status: 500);
      }
      return apiFail('NOT_FOUND', 'unexpected ${request.url}');
    };

    await expectLater(
      repository.replaceAssignees('5', <String>['2', '3']),
      throwsA(
        isA<TaskFailure>()
            .having(
              (failure) => failure.writeConfirmed,
              'writeConfirmed',
              isTrue,
            )
            .having((failure) => failure.partialSaved, 'partialSaved', isFalse)
            .having(
              (failure) => failure.displayMessage,
              'displayMessage',
              contains('任务已保存'),
            ),
      ),
    );
    expect(
      backend.requests
          .where((request) => request.method != 'GET')
          .map((request) => '${request.method} ${request.url.path}'),
      <String>['PUT /api/tasks/5/assignees'],
    );
  });

  test('内容更新成功后关联人 PUT 500：标记部分提交且不重发', () async {
    var assigneeCalls = 0;
    backend.handler = (http.Request request) async {
      if (request.url.path == '/api/tasks/5' && request.method == 'GET') {
        return ok(detail(assignees: <int>[2]));
      }
      if (request.url.path == '/api/tasks/5' && request.method == 'PUT') {
        return ok(<String, dynamic>{
          'task': detail(status: 'IN_PROGRESS', assignees: <int>[2]),
          'notice': null,
        });
      }
      if (request.url.path == '/api/tasks/5/assignees' &&
          request.method == 'PUT') {
        assigneeCalls++;
        return apiFail('INTERNAL_ERROR', '关联人保存失败', status: 500);
      }
      return apiFail('NOT_FOUND', 'unexpected ${request.url}');
    };

    await expectLater(
      repository.updateTask('5', editDraft()),
      throwsA(
        isA<TaskFailure>()
            .having((failure) => failure.partialSaved, 'partialSaved', isTrue)
            .having(
              (failure) => failure.writeConfirmed,
              'writeConfirmed',
              isFalse,
            )
            .having(
              (failure) => failure.code,
              'code',
              TaskFailureCode.internalError,
            )
            .having(
              (failure) => failure.displayMessage,
              'displayMessage',
              TaskFailure.partialSavedMessage,
            )
            .having(
              (failure) => failure.displayMessage,
              'not unchanged',
              isNot(contains('数据没有变更')),
            ),
      ),
    );

    expect(assigneeCalls, 1);
    expect(
      backend.requests.map(
        (request) => '${request.method} ${request.url.path}',
      ),
      <String>[
        'GET /api/tasks/5',
        'PUT /api/tasks/5',
        'PUT /api/tasks/5/assignees',
      ],
    );
  });

  test('驳回重提成功后关联人 PUT 403：保留 forbidden/fields 但仍标记部分提交', () async {
    backend.handler = (http.Request request) async {
      if (request.url.path == '/api/tasks/5' && request.method == 'GET') {
        return ok(detail(status: 'REJECTED', assignees: <int>[2]));
      }
      if (request.url.path == '/api/tasks/5/resubmit') {
        return ok(<String, dynamic>{
          'task': detail(status: 'PENDING_REVIEW', assignees: <int>[2]),
          'notice': '重新提交后保持待审核',
        });
      }
      if (request.url.path == '/api/tasks/5/assignees') {
        return apiFail('FORBIDDEN', '关联人更新被拒绝', status: 403);
      }
      return apiFail('NOT_FOUND', 'unexpected ${request.url}');
    };

    await expectLater(
      repository.resubmitTask('5', editDraft()),
      throwsA(
        isA<TaskFailure>()
            .having((failure) => failure.partialSaved, 'partialSaved', isTrue)
            .having(
              (failure) => failure.code,
              'code',
              TaskFailureCode.forbidden,
            )
            .having(
              (failure) => failure.displayMessage,
              'displayMessage',
              TaskFailure.partialSavedMessage,
            ),
      ),
    );

    expect(
      backend.requests.map(
        (request) => '${request.method} ${request.url.path}',
      ),
      <String>[
        'GET /api/tasks/5',
        'POST /api/tasks/5/resubmit',
        'PUT /api/tasks/5/assignees',
      ],
    );
  });

  test('关联人 PUT 400：部分提交保留 validation 字段错误', () async {
    backend.handler = (http.Request request) async {
      if (request.url.path == '/api/tasks/5' && request.method == 'GET') {
        return ok(detail(assignees: <int>[2]));
      }
      if (request.url.path == '/api/tasks/5' && request.method == 'PUT') {
        return ok(<String, dynamic>{
          'task': detail(status: 'IN_PROGRESS', assignees: <int>[2]),
          'notice': null,
        });
      }
      if (request.url.path == '/api/tasks/5/assignees') {
        return apiFail(
          'VALIDATION_FAILED',
          '关联人格式错误',
          fields: <String, dynamic>{'userIds': '关联人格式错误'},
        );
      }
      return apiFail('NOT_FOUND', 'unexpected ${request.url}');
    };

    await expectLater(
      repository.updateTask('5', editDraft()),
      throwsA(
        isA<TaskFailure>()
            .having((failure) => failure.partialSaved, 'partialSaved', isTrue)
            .having(
              (failure) => failure.code,
              'code',
              TaskFailureCode.validation,
            )
            .having(
              (failure) => failure.fieldErrors['relatedUsers'],
              'field error',
              contains('关联人格式错误'),
            )
            .having(
              (failure) => failure.displayMessage,
              'displayMessage',
              TaskFailure.partialSavedMessage,
            ),
      ),
    );
  });

  test('首段内容 PUT 失败：不标记部分提交，仍说明数据没有变更', () async {
    var assigneeCalls = 0;
    backend.handler = (http.Request request) async {
      if (request.url.path == '/api/tasks/5' && request.method == 'GET') {
        return ok(detail(assignees: <int>[2]));
      }
      if (request.url.path == '/api/tasks/5' && request.method == 'PUT') {
        return apiFail('INTERNAL_ERROR', '内容保存失败', status: 500);
      }
      if (request.url.path == '/api/tasks/5/assignees') {
        assigneeCalls++;
        return ok(detail(assignees: <int>[2, 3]));
      }
      return apiFail('NOT_FOUND', 'unexpected ${request.url}');
    };

    await expectLater(
      repository.updateTask('5', editDraft()),
      throwsA(
        isA<TaskFailure>()
            .having((failure) => failure.partialSaved, 'partialSaved', isFalse)
            .having(
              (failure) => failure.writeConfirmed,
              'writeConfirmed',
              isFalse,
            )
            .having(
              (failure) => failure.displayMessage,
              'displayMessage',
              contains('数据没有变更'),
            ),
      ),
    );

    expect(assigneeCalls, 0);
    expect(
      backend.requests.map(
        (request) => '${request.method} ${request.url.path}',
      ),
      <String>['GET /api/tasks/5', 'PUT /api/tasks/5'],
    );
  });

  test('新建已成功但姓名目录读取失败：报告已保存/刷新失败，不说未变更', () async {
    backend.handler = (http.Request request) async {
      if (request.url.path == '/api/tasks' && request.method == 'POST') {
        return ok(<String, dynamic>{
          'task': detail(id: 7, status: 'IN_PROGRESS', assignees: <int>[2]),
          'notice': null,
        });
      }
      if (request.url.path == '/api/users') {
        return apiFail('INTERNAL_ERROR', '人员目录读取失败', status: 500);
      }
      return apiFail('NOT_FOUND', 'unexpected ${request.url}');
    };

    await expectLater(
      repository.createTask(editDraft()),
      throwsA(
        isA<TaskFailure>()
            .having((failure) => failure.partialSaved, 'partialSaved', isFalse)
            .having(
              (failure) => failure.writeConfirmed,
              'writeConfirmed',
              isTrue,
            )
            .having(
              (failure) => failure.displayMessage,
              'displayMessage',
              contains('任务已保存'),
            )
            .having(
              (failure) => failure.displayMessage,
              'not unchanged',
              isNot(contains('数据没有变更')),
            ),
      ),
    );

    expect(backend.requests.first.url.path, '/api/tasks');
    expect(backend.requests.last.url.path, '/api/users');
  });

  test('编辑已成功但姓名目录读取失败：仍报告已保存/刷新失败', () async {
    backend.handler = (http.Request request) async {
      if (request.url.path == '/api/tasks/5' && request.method == 'GET') {
        return ok(detail(assignees: <int>[2]));
      }
      if (request.url.path == '/api/tasks/5' && request.method == 'PUT') {
        return ok(<String, dynamic>{
          'task': detail(status: 'PENDING_REVIEW', assignees: <int>[2]),
          'notice': null,
        });
      }
      if (request.url.path == '/api/users') {
        return apiFail('INTERNAL_ERROR', '人员目录读取失败', status: 500);
      }
      return apiFail('NOT_FOUND', 'unexpected ${request.url}');
    };

    await expectLater(
      repository.updateTask(
        '5',
        editDraft(relatedUserIds: const <String>['2']),
      ),
      throwsA(
        isA<TaskFailure>()
            .having((failure) => failure.partialSaved, 'partialSaved', isFalse)
            .having(
              (failure) => failure.writeConfirmed,
              'writeConfirmed',
              isTrue,
            )
            .having(
              (failure) => failure.displayMessage,
              'displayMessage',
              contains('任务已保存'),
            )
            .having(
              (failure) => failure.displayMessage,
              'not unchanged',
              isNot(contains('数据没有变更')),
            ),
      ),
    );

    expect(
      backend.requests.map(
        (request) => '${request.method} ${request.url.path}',
      ),
      <String>['GET /api/tasks/5', 'PUT /api/tasks/5', 'GET /api/users'],
    );
  });

  test('关联人 PUT 401：保留未认证类别并触发共享会话失效回调', () async {
    var unauthorized = 0;
    final localBackend = MockBackend(onUnauthorized: () => unauthorized += 1);
    final localRepository = BackendAdminTaskRepository(
      AdminApiContext(
        api: localBackend.api,
        actor: const AdminActor(userId: '1', positionName: '管理员'),
      ),
    );
    localBackend.handler = (http.Request request) async {
      if (request.url.path == '/api/tasks/5' && request.method == 'GET') {
        return ok(detail(assignees: <int>[2]));
      }
      if (request.url.path == '/api/tasks/5' && request.method == 'PUT') {
        return ok(<String, dynamic>{
          'task': detail(status: 'IN_PROGRESS', assignees: <int>[2]),
          'notice': null,
        });
      }
      if (request.url.path == '/api/tasks/5/assignees') {
        return apiFail('UNAUTHENTICATED', '登录状态失效', status: 401);
      }
      return apiFail('NOT_FOUND', 'unexpected ${request.url}');
    };

    await expectLater(
      localRepository.updateTask('5', editDraft()),
      throwsA(
        isA<TaskFailure>()
            .having((failure) => failure.partialSaved, 'partialSaved', isTrue)
            .having(
              (failure) => failure.code,
              'code',
              TaskFailureCode.unauthenticated,
            )
            .having(
              (failure) => failure.displayMessage,
              'displayMessage',
              TaskFailure.partialSavedMessage,
            ),
      ),
    );
    expect(unauthorized, 1);
  });

  test('关联人 PUT 403 adminAdmission=DENIED：部分提交保留准入类别', () async {
    backend.handler = (http.Request request) async {
      if (request.url.path == '/api/tasks/5' && request.method == 'GET') {
        return ok(detail(assignees: <int>[2]));
      }
      if (request.url.path == '/api/tasks/5' && request.method == 'PUT') {
        return ok(<String, dynamic>{
          'task': detail(status: 'IN_PROGRESS', assignees: <int>[2]),
          'notice': null,
        });
      }
      if (request.url.path == '/api/tasks/5/assignees') {
        return apiFail(
          'FORBIDDEN',
          '管理端准入已失效，请重新登录',
          status: 403,
          fields: <String, dynamic>{'adminAdmission': 'DENIED'},
        );
      }
      return apiFail('NOT_FOUND', 'unexpected ${request.url}');
    };

    await expectLater(
      repository.updateTask('5', editDraft()),
      throwsA(
        isA<TaskFailure>()
            .having((failure) => failure.partialSaved, 'partialSaved', isTrue)
            .having(
              (failure) => failure.code,
              'code',
              TaskFailureCode.admissionDenied,
            )
            .having(
              (failure) => failure.displayMessage,
              'displayMessage',
              TaskFailure.partialSavedMessage,
            ),
      ),
    );
  });

  test('审核、终止使用独立端点并返回服务端状态', () async {
    backend.handler = (http.Request request) async {
      if (request.url.path == '/api/users') return usersResponse(request);
      if (request.url.path == '/api/tasks/5/review') {
        expect(requestJson(request), <String, dynamic>{'decision': 'ACCEPT'});
        return ok(detail(status: 'IN_PROGRESS'));
      }
      if (request.url.path == '/api/tasks/5/terminate') {
        return ok(detail(status: 'CLOSED'));
      }
      return apiFail('NOT_FOUND', 'unexpected ${request.url}');
    };

    final reviewed = await repository.reviewTask(
      '5',
      TaskReviewDecision.accept,
    );
    expect(reviewed.task.status, TaskStatus.ongoing);

    final terminated = await repository.terminateTask('5');
    expect(terminated.task.status, TaskStatus.closed);
  });

  test('逻辑删除走生成客户端 DELETE', () async {
    backend.handler = (http.Request request) async => ok(null);
    await repository.deleteTask('5');
    expect(backend.requests.single.method, 'DELETE');
    expect(backend.requests.single.url.path, '/api/tasks/5');
  });

  test('任务关键字按去空白后的服务端参数查询，不在客户端全量过滤', () async {
    backend.handler = (http.Request request) async {
      if (request.url.path == '/api/tasks' && request.method == 'GET') {
        return ok(<String, dynamic>{
          'items': <Map<String, dynamic>>[],
          'page': 0,
          'size': 20,
          'total': 0,
          'last': true,
        });
      }
      if (request.url.path == '/api/users') return usersResponse(request);
      return apiFail('NOT_FOUND', 'unexpected ${request.url}');
    };

    await repository.listTasks(
      const TaskListQuery(
        status: TaskStatusFilter.pendingReview,
        keyword: '  目标拆解  ',
      ),
      offset: 0,
      limit: 20,
    );
    await repository.listTasks(const TaskListQuery(), offset: 0, limit: 20);

    final List<http.Request> listRequests = backend.requests
        .where(
          (http.Request request) =>
              request.method == 'GET' && request.url.path == '/api/tasks',
        )
        .toList(growable: false);
    expect(listRequests.length, 2, reason: '每次查询只读取一个服务端分页，不拉全量');
    expect(listRequests.first.url.queryParameters, <String, String>{
      'keyword': '目标拆解',
      'status': 'PENDING_REVIEW',
      'page': '0',
      'size': '20',
    });
    expect(
      listRequests.last.url.queryParameters.containsKey('keyword'),
      isFalse,
      reason: '空关键字不附加查询条件',
    );
  });
}
