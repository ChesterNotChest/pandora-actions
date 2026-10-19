import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:pandora_actions/admin/features/api/admin_api_context.dart';
import 'package:pandora_actions/admin/features/task/api/backend_task_repository.dart';
import 'package:pandora_actions/admin/features/task/company_top_task_config.dart';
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
    'startTime': '2026-10-01T09:00:00',
    'endTime': '2026-10-05T18:00:00',
    'completedTime': null,
    'createdTime': '2026-09-30T08:00:00',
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
    'startTime': '2026-10-01T09:00:00',
    'endTime': '2026-10-05T18:00:00',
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
    expect(page.items.single.createdAt, DateTime.parse('2026-09-30T08:00:00'));
    expect(page.hasMore, isFalse);
    final listRequest = backend.requests.firstWhere(
      (request) => request.url.path == '/api/tasks',
    );
    expect(listRequest.url.queryParameters, <String, String>{
      'status': 'PENDING_REVIEW',
      'page': '0',
      'size': '20',
      'keyword': '',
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
        startAt: DateTime(2026, 10, 1, 9),
        endAt: DateTime(2026, 10, 2, 18),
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
    expect(body['startTime'], '2026-10-01T09:00:00.000');
    expect(body['endTime'], '2026-10-02T18:00:00.000');
  });

  TaskDraft editDraft({
    List<String> relatedUserIds = const <String>['2', '3'],
  }) => TaskDraft(
    name: '目标拆解任务',
    detail: '把目标拆成可执行步骤',
    startAt: DateTime(2026, 10, 1, 9),
    endAt: DateTime(2026, 10, 5, 18),
    relatedUserIds: relatedUserIds,
  );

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

  test('编辑与关联人原子提交，成功只有一次写入', () async {
    backend.handler = (request) async {
      if (request.url.path == '/api/users') return usersResponse(request);
      if (request.method == 'GET') return ok(detail());
      expect(request.url.path, '/api/tasks/5');
      expect(requestJson(request)['assigneeUserIds'], [2, 3]);
      return ok({
        'task': detail(assignees: [2, 3]),
        'notice': null,
      });
    };
    final result = await repository.updateTask('5', editDraft());
    expect(result.task.relatedUsers.map((u) => u.userId), ['2', '3']);
    expect(backend.requests.where((r) => r.method != 'GET').length, 1);
  });

  for (final code in ['FORBIDDEN', 'VALIDATION_FAILED', 'UNAUTHENTICATED']) {
    test('原子编辑拒绝 $code 不标记部分保存，并保留错误分类', () async {
      backend.handler = (request) async {
        if (request.method == 'GET') return ok(detail());
        return apiFail(
          code,
          '保存被拒绝',
          status: code == 'FORBIDDEN'
              ? 403
              : code == 'UNAUTHENTICATED'
              ? 401
              : 400,
          fields: {'assigneeUserIds': '关联人不合法'},
        );
      };
      await expectLater(
        repository.updateTask('5', editDraft()),
        throwsA(
          isA<TaskFailure>()
              .having((f) => f.partialSaved, 'partialSaved', false)
              .having((f) => f.writeConfirmed, 'writeConfirmed', false)
              .having(
                (f) => f.code,
                'code',
                code == 'FORBIDDEN'
                    ? TaskFailureCode.forbidden
                    : code == 'UNAUTHENTICATED'
                    ? TaskFailureCode.unauthenticated
                    : TaskFailureCode.validation,
              ),
        ),
      );
      expect(backend.requests.where((r) => r.method != 'GET').length, 1);
    });
  }

  test('原子编辑401触发共享会话失效回调', () async {
    var unauthorized = 0;
    final localBackend = MockBackend(onUnauthorized: () => unauthorized++);
    final localRepository = BackendAdminTaskRepository(
      AdminApiContext(
        api: localBackend.api,
        actor: const AdminActor(userId: '1', positionName: '管理员'),
      ),
    );
    localBackend.handler = (request) async => request.method == 'GET'
        ? ok(detail())
        : apiFail('UNAUTHENTICATED', '登录状态失效', status: 401);
    await expectLater(
      localRepository.updateTask('5', editDraft()),
      throwsA(
        isA<TaskFailure>().having(
          (f) => f.code,
          'code',
          TaskFailureCode.unauthenticated,
        ),
      ),
    );
    expect(unauthorized, 1);
  });

  test('原子编辑403保留管理端准入失败类别', () async {
    backend.handler = (request) async => request.method == 'GET'
        ? ok(detail())
        : apiFail(
            'FORBIDDEN',
            '准入失效',
            status: 403,
            fields: {'adminAdmission': 'DENIED'},
          );
    await expectLater(
      repository.updateTask('5', editDraft()),
      throwsA(
        isA<TaskFailure>()
            .having((f) => f.code, 'code', TaskFailureCode.admissionDenied)
            .having((f) => f.partialSaved, 'partialSaved', false),
      ),
    );
  });

  test('公司十大任务读取与保存使用revision和displayed，冲突保留409', () async {
    var conflict = false;
    backend.handler = (request) async {
      if (request.url.path == '/api/users') return usersResponse(request);
      expect(request.url.path, '/api/tasks/company-top');
      if (request.method == 'PUT') {
        expect(requestJson(request), {
          'revision': conflict ? 4 : 3,
          'entries': [
            {'taskId': 5, 'displayed': false},
          ],
        });
        if (conflict) return apiFail('STATE_CONFLICT', '配置已更新', status: 409);
      }
      return ok({
        'revision': request.method == 'PUT' ? 4 : 3,
        'entries': [
          {'task': summary(), 'displayed': request.method != 'PUT'},
        ],
      });
    };
    final initial = await repository.readCompanyTopTasks();
    expect(initial.config.entries.single.visible, true);
    final saved = await repository.saveCompanyTopTasks(
      const CompanyTopTaskConfig(
        entries: [CompanyTopTaskEntry(taskId: '5', visible: false)],
      ),
    );
    expect(saved.config.entries.single.visible, false);
    conflict = true;
    await expectLater(
      repository.saveCompanyTopTasks(saved.config),
      throwsA(
        isA<TaskFailure>().having(
          (f) => f.code,
          'code',
          TaskFailureCode.stateConflict,
        ),
      ),
    );
  });

  test('服务端关键字筛选与候选分页，逻辑删除使用DELETE', () async {
    backend.handler = (request) async {
      if (request.url.path == '/api/users') return usersResponse(request);
      if (request.method == 'DELETE') return ok(null);
      if (request.url.path == '/api/tasks/5') return ok(detail());
      expect(request.url.queryParameters['keyword'], '目标拆解');
      expect(request.url.queryParameters['page'], '1');
      expect(request.url.queryParameters['size'], '20');
      return ok({
        'items': [summary()],
        'page': 1,
        'size': 20,
        'total': 21,
        'last': true,
      });
    };
    final page = await repository.listTasks(
      const TaskListQuery(keyword: '目标拆解'),
      offset: 20,
      limit: 20,
    );
    expect(page.items.single.id, '5');
    expect(page.total, 21);
    await repository.listCompanyTaskCandidates(
      const TaskCandidateQuery(keyword: '目标拆解'),
      offset: 20,
      limit: 20,
    );
    expect(
      backend.requests.any(
        (r) => r.url.path == '/api/tasks/company-top/candidates',
      ),
      true,
    );
    await repository.deleteTask('5');
    expect(backend.requests.last.method, 'DELETE');
  });
}
