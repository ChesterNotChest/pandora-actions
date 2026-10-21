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

  test('页内偏移按服务端已返回条数跳过，不重复也不丢条目', () async {
    final List<Map<String, dynamic>> pageItems = <Map<String, dynamic>>[
      for (int i = 21; i <= 40; i++) goal(i, '目标 $i'),
    ];
    backend.handler = (http.Request request) async {
      if (request.url.path == '/api/users') return usersResponse(request);
      if (request.url.path == '/api/goals') {
        expect(request.url.queryParameters, <String, String>{
          'state': 'IN_PROGRESS',
          'page': '1',
          'size': '20',
        });
        return ok(<String, dynamic>{
          'items': pageItems,
          'page': 1,
          'size': 20,
          'total': 60,
          'last': false,
        });
      }
      return apiFail('NOT_FOUND', 'unexpected ${request.url}');
    };

    final page = await repository.listOngoingGoals(offset: 25, limit: 20);

    expect(page.items.map((g) => g.id), <String>[
      for (int i = 26; i <= 40; i++) '$i',
    ]);
    expect(page.hasMore, isTrue);
    expect(page.total, 60);
  });

  test('创建者目录读取失败不把目标列表或写入改判为失败', () async {
    backend.handler = (http.Request request) async {
      if (request.url.path == '/api/users') {
        return apiFail('INTERNAL_ERROR', '目录暂不可用', status: 500);
      }
      if (request.method == 'GET' && request.url.path == '/api/goals') {
        return ok(<String, dynamic>{
          'items': <Map<String, dynamic>>[goal(1, '目标一')],
          'page': 0,
          'size': 20,
          'total': 1,
          'last': true,
        });
      }
      if (request.method == 'POST' && request.url.path == '/api/goals') {
        expect(requestJson(request), <String, dynamic>{'content': '新目标'});
        return ok(goal(2, '新目标'));
      }
      return apiFail('NOT_FOUND', 'unexpected ${request.url}');
    };

    final page = await repository.listOngoingGoals();
    expect(page.items.single.id, '1');
    expect(page.items.single.creatorName, '1');

    final created = await repository.createGoal('新目标');
    expect(created.id, '2');
    expect(created.creatorName, '1');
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

  test('保存冲突后重新读取配置取得新 revision，再用新版本保存成功', () async {
    var revision = 2;
    var goals = <Map<String, dynamic>>[goal(1, '目标一')];
    var conflictOnce = true;
    final List<int> putRevisions = <int>[];

    backend.handler = (http.Request request) async {
      if (request.url.path == '/api/users') return usersResponse(request);
      if (request.method == 'GET' && request.url.path == '/api/goals/home') {
        return ok(<String, dynamic>{'revision': revision, 'goals': goals});
      }
      if (request.method == 'PUT' && request.url.path == '/api/goals/home') {
        final body = requestJson(request);
        final sentRevision = body['revision'] as int;
        putRevisions.add(sentRevision);
        if (conflictOnce) {
          conflictOnce = false;
          // 另一位管理员已推进版本并把目标二加入配置。
          revision = 3;
          goals = <Map<String, dynamic>>[goal(2, '目标二'), goal(1, '目标一')];
          return apiFail('STATE_CONFLICT', '配置已在别处更新', status: 409);
        }
        expect(sentRevision, revision);
        revision += 1;
        goals = <Map<String, dynamic>>[goal(2, '目标二'), goal(1, '目标一')];
        return ok(<String, dynamic>{'revision': revision, 'goals': goals});
      }
      return apiFail('NOT_FOUND', 'unexpected ${request.url}');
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

    // 与页面恢复动作一致：重新读取权威配置后再保存。
    final refreshed = await repository.loadDisplayConfig();
    expect(refreshed.map((g) => g.id), <String>['2', '1']);
    final saved = await repository.saveDisplayConfig(<String>['2', '1']);

    expect(saved.map((g) => g.id), <String>['2', '1']);
    expect(putRevisions, <int>[2, 3]);
  });

  test('写入成功但创建者目录读取失败：四种写入都不误报失败', () async {
    var revision = 5;
    var homeGoals = <Map<String, dynamic>>[goal(1, '目标一'), goal(2, '目标二')];
    backend.handler = (http.Request request) async {
      if (request.url.path == '/api/users') {
        return apiFail('INTERNAL_ERROR', '目录暂不可用', status: 500);
      }
      if (request.method == 'GET' && request.url.path == '/api/goals/home') {
        return ok(<String, dynamic>{'revision': revision, 'goals': homeGoals});
      }
      if (request.method == 'POST' && request.url.path == '/api/goals') {
        return ok(goal(3, '新目标'));
      }
      if (request.method == 'PUT' && request.url.path == '/api/goals/3') {
        return ok(goal(3, '改后目标'));
      }
      if (request.method == 'PUT' && request.url.path == '/api/goals/home') {
        final body = requestJson(request);
        expect(body['revision'], revision);
        revision += 1;
        homeGoals = <Map<String, dynamic>>[goal(2, '目标二')];
        return ok(<String, dynamic>{'revision': revision, 'goals': homeGoals});
      }
      if (request.method == 'POST' &&
          request.url.path == '/api/goals/1/archive') {
        expect(request.url.queryParameters['revision'], '$revision');
        return ok(goal(1, '目标一', state: 'ARCHIVED'));
      }
      return apiFail('NOT_FOUND', 'unexpected ${request.url}');
    };

    expect((await repository.createGoal('新目标')).id, '3');
    expect(
      (await repository.updateGoalText(goalId: '3', text: '改后目标')).text,
      '改后目标',
    );
    final saved = await repository.saveDisplayConfig(<String>['2']);
    expect(saved.map((g) => g.id), <String>['2']);
    final archived = await repository.archiveGoal(goalId: '1');
    expect(archived.archivedGoal.status, GoalStatus.archived);
    expect(archived.displayConfig.map((g) => g.id), <String>['2']);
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
