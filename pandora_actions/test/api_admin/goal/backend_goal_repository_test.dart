import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:pandora_actions/admin/features/api/admin_api_context.dart';
import 'package:pandora_actions/admin/features/goal/api/backend_goal_repository.dart';
import 'package:pandora_actions/admin/features/goal/goal_models.dart';

import '../support/test_admin_api.dart';

void main() {
  late MockBackend backend;
  late BackendAdminGoalRepository repository;

  setUp(() {
    backend = MockBackend();
    repository = BackendAdminGoalRepository(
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
    ],
    'page': 0,
    'size': 100,
    'total': 1,
    'last': true,
  });

  Map<String, dynamic> goal(
    int id,
    String content, {
    String state = 'IN_PROGRESS',
  }) => <String, dynamic>{
    'id': id,
    'content': content,
    'creatorId': 1,
    'editedAt': '2026-10-01T10:00:00Z',
    'state': state,
  };

  test('目标池用 0 基分页与 last，创建者姓名由用户目录解析', () async {
    backend.handler = (http.Request request) async {
      if (request.url.path == '/api/users') return usersResponse(request);
      return ok(<String, dynamic>{
        'items': <Map<String, dynamic>>[goal(1, '目标一')],
        'page': 0,
        'size': 20,
        'total': 1,
        'last': true,
      });
    };

    final page = await repository.listOngoingGoals(offset: 0, limit: 20);

    expect(page.items.single.id, '1');
    expect(page.items.single.creatorName, '管理员甲');
    expect(page.items.single.status, GoalStatus.ongoing);
    expect(page.hasMore, isFalse);
    final listRequest = backend.requests.firstWhere(
      (request) => request.url.path == '/api/goals',
    );
    expect(listRequest.url.queryParameters, <String, String>{
      'state': 'IN_PROGRESS',
      'page': '0',
      'size': '20',
    });
  });

  test('公司十大目标读取与保存带 revision，保存返回权威顺序', () async {
    backend.handler = (http.Request request) async {
      if (request.url.path == '/api/users') return usersResponse(request);
      if (request.method == 'GET' && request.url.path == '/api/goals/home') {
        return ok(<String, dynamic>{
          'revision': 3,
          'goals': <Map<String, dynamic>>[goal(1, '目标一'), goal(2, '目标二')],
        });
      }
      if (request.method == 'PUT' && request.url.path == '/api/goals/home') {
        final body = requestJson(request);
        expect(body, <String, dynamic>{
          'revision': 3,
          'goalIds': <int>[2, 1],
        });
        return ok(<String, dynamic>{
          'revision': 4,
          'goals': <Map<String, dynamic>>[goal(2, '目标二'), goal(1, '目标一')],
        });
      }
      return apiFail('NOT_FOUND', 'unexpected ${request.url}');
    };

    final config = await repository.loadDisplayConfig();
    expect(config.map((g) => g.id), <String>['1', '2']);

    final saved = await repository.saveDisplayConfig(<String>['2', '1']);
    expect(saved.map((g) => g.id), <String>['2', '1']);
  });

  test('归档先读取主页版本，服务端事务移除配置项，不提交覆盖名单', () async {
    backend.handler = (http.Request request) async {
      if (request.url.path == '/api/users') return usersResponse(request);
      if (request.method == 'GET' && request.url.path == '/api/goals/home') {
        return ok(<String, dynamic>{
          'revision': 7,
          'goals': <Map<String, dynamic>>[goal(1, '目标一'), goal(2, '目标二')],
        });
      }
      if (request.method == 'POST' &&
          request.url.path == '/api/goals/1/archive') {
        expect(request.url.queryParameters['revision'], '7');
        return ok(goal(1, '目标一', state: 'ARCHIVED'));
      }
      return apiFail('NOT_FOUND', 'unexpected ${request.url}');
    };

    final outcome = await repository.archiveGoal(goalId: '1');

    expect(outcome.archivedGoal.status, GoalStatus.archived);
    expect(outcome.archivedGoal.id, '1');
    expect(outcome.displayConfig.map((g) => g.id), <String>['2']);
    expect(
      backend.requests.where(
        (request) =>
            request.method == 'POST' && request.url.path.contains('/archive'),
      ),
      hasLength(1),
    );
  });

  test('保存冲突映射 GoalFailure.conflict，不覆盖他人配置', () async {
    backend.handler = (http.Request request) async {
      if (request.url.path == '/api/users') return usersResponse(request);
      if (request.method == 'GET' && request.url.path == '/api/goals/home') {
        return ok(<String, dynamic>{
          'revision': 2,
          'goals': <Map<String, dynamic>>[],
        });
      }
      return apiFail('STATE_CONFLICT', '配置已在别处更新', status: 409);
    };

    await repository.loadDisplayConfig();
    await expectLater(
      repository.saveDisplayConfig(<String>['1']),
      throwsA(
        isA<GoalFailure>().having(
          (failure) => failure.kind,
          'kind',
          GoalFailureKind.conflict,
        ),
      ),
    );
  });

  test('职位事实按服务端职位名映射：管理员可编辑，部门老总只读', () async {
    final admin = await repository.loadAccess();
    expect(admin.role, AdminGoalRole.admin);
    expect(admin.canView, isTrue);
    expect(admin.canEdit, isTrue);

    final readOnly = BackendAdminGoalRepository(
      AdminApiContext(
        api: backend.api,
        actor: const AdminActor(
          userId: '2',
          displayName: '部门老总',
          positionName: '部门老总',
        ),
      ),
    );
    final access = await readOnly.loadAccess();
    expect(access.role, AdminGoalRole.departmentHead);
    expect(access.canView, isTrue);
    expect(access.canEdit, isFalse);
  });
}
