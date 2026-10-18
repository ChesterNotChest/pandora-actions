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
        name: '目标拆解任务',
        detail: '把目标拆成可执行步骤',
        startAt: DateTime(2026, 10, 1, 9),
        endAt: DateTime(2026, 10, 5, 18),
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

  test('逻辑删除走生成客户端 DELETE；公司十大任务配置缺端点时显式失败', () async {
    backend.handler = (http.Request request) async => ok(null);
    await repository.deleteTask('5');
    expect(backend.requests.single.method, 'DELETE');
    expect(backend.requests.single.url.path, '/api/tasks/5');

    await expectLater(
      repository.readCompanyTopTasks(),
      throwsA(
        isA<TaskFailure>().having(
          (failure) => failure.code,
          'code',
          TaskFailureCode.unavailable,
        ),
      ),
    );
    await expectLater(
      repository.saveCompanyTopTasks(const CompanyTopTaskConfig()),
      throwsA(
        isA<TaskFailure>().having(
          (failure) => failure.code,
          'code',
          TaskFailureCode.unavailable,
        ),
      ),
    );
  });

  test('任务关键字搜索缺服务端参数时显式失败，不读全量冒充分页', () async {
    await expectLater(
      repository.listTasks(
        const TaskListQuery(keyword: '目标拆解'),
        offset: 0,
        limit: 20,
      ),
      throwsA(
        isA<TaskFailure>().having(
          (failure) => failure.code,
          'code',
          TaskFailureCode.unavailable,
        ),
      ),
    );
    await expectLater(
      repository.listCompanyTaskCandidates(
        const TaskCandidateQuery(keyword: '目标拆解'),
        offset: 0,
        limit: 20,
      ),
      throwsA(isA<TaskFailure>()),
    );
    expect(backend.requests, isEmpty);
  });
}
