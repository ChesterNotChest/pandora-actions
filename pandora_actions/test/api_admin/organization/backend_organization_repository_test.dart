import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/api/admin_api_context.dart';
import 'package:pandora_actions/admin/features/organization/api/backend_organization_repository.dart';
import 'package:pandora_actions/admin/features/organization/organization_drafts.dart';
import 'package:pandora_actions/admin/features/organization/organization_models.dart';
import 'package:pandora_actions/admin/features/organization/organization_placement.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';

import '../support/test_admin_api.dart';

void main() {
  late MockBackend backend;
  late BackendOrganizationRepository repository;
  setUp(() {
    backend = MockBackend();
    addTearDown(() => backend.api.close());
    repository = BackendOrganizationRepository(
      AdminApiContext(
        api: backend.api,
        actor: const AdminActor(userId: '1', positionName: '管理员'),
      ),
    );
  });
  Map<String, dynamic> page(List<Object?> items, {bool last = true}) => {
    'items': items,
    'last': last,
  };
  Map<String, dynamic> task({int departmentId = 10}) => {
    'id': 90,
    'name': '历史任务',
    'status': 'IN_PROGRESS',
    'departmentId': departmentId,
    'creatorId': 3,
    'responsibleUserId': 4,
    'detail': '历史正文',
  };

  test('人员、部门和团队首屏并行读取', () async {
    final release = Completer<void>();
    backend.handler = (request) async {
      await release.future;
      return ok(page([]));
    };
    final loading = repository.loadOverview();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(
      backend.requests.map((r) => r.url.path),
      containsAll(['/api/users', '/api/departments', '/api/teams']),
    );
    expect(backend.requests.where((r) => r.url.path == '/api/users').length, 2);
    release.complete();
    await loading;
  });

  test('loadsSingleAffiliationAndCallsCommands', () async {
    backend.handler = (request) async {
      switch (request.url.path) {
        case '/api/users':
          return ok(
            page(
              request.url.queryParameters['status'] == 'ENABLED'
                  ? [
                      {
                        'userId': 1,
                        'realName': '管理员',
                        'position': '管理员',
                        'status': 'ENABLED',
                        'departmentId': null,
                        'teamId': null,
                      },
                      {
                        'userId': 3,
                        'realName': '成员',
                        'position': '员工',
                        'status': 'ENABLED',
                        'departmentId': 10,
                        'teamId': 20,
                      },
                    ]
                  : [
                      {
                        'userId': 4,
                        'realName': '离职者',
                        'position': '员工',
                        'status': 'DISABLED',
                        'departmentId': 10,
                        'teamId': 20,
                      },
                    ],
            ),
          );
        case '/api/departments':
          return ok(
            page([
              {
                'deptId': 10,
                'deptName': '研发部',
                'leaderId': 4,
                'restrictedBusiness': false,
              },
            ]),
          );
        case '/api/teams':
          return ok(
            page([
              {'teamId': 20, 'deptId': 10, 'teamName': '平台组', 'leaderId': null},
            ]),
          );
      }
      return ok(null);
    };
    final result = await repository.loadOverview();
    final department = result.snapshot.departments.single;
    expect(department.members.map((p) => p.id), ['3']);
    expect(department.leader, isNull, reason: '离职者不再占有效负责人槽');
    expect(department.teams.single.members.single.id, '3');
    final gone = result.snapshot.personOf('4')!;
    expect(gone.departmentId, '10');
    expect(gone.isEnabled, isFalse);
    expect(gone.membershipIn('10'), isFalse);
    final before = backend.requests.length;
    await repository.placePerson(
      '3',
      const OrgPlacement.departmentMember('10'),
    );
    await repository.placePerson('3', const OrgPlacement.teamMember('20'));
    await repository.placePerson(
      '3',
      const OrgPlacement.departmentLeader('10'),
    );
    await repository.placePerson('3', const OrgPlacement.teamLeader('20'));
    await repository.placePerson('3', const OrgPlacement.pool());
    await repository.clearLeader(const OrgSelection.team('20'));
    final requests = backend.requests.skip(before).toList();
    expect(requests.map((r) => '${r.method} ${r.url.path}'), [
      'PUT /api/users/3/department',
      'PUT /api/users/3/team',
      'PUT /api/departments/10/leader',
      'PUT /api/teams/20/leader',
      'DELETE /api/users/3/department',
      'DELETE /api/teams/20/leader',
    ]);
    expect(requestJson(requests[0]), {'departmentId': 10});
    expect(requestJson(requests[1]), {'teamId': 20});
    expect(requestJson(requests[2]), {'userId': 3});
    for (final r in backend.requests) {
      expect(
        r.headers['Authorization'] ?? r.headers['authorization'],
        'Bearer test-token',
      );
      expect(r.url.path.contains('user-departments'), isFalse);
      expect(r.url.path.endsWith('/members'), isFalse);
    }
  });

  test('leaderToMemberStackSingleCommand', () async {
    backend.handler = (_) async => ok(null);
    await repository.placePerson(
      '3',
      const OrgPlacement.departmentMember('10'),
    );
    expect(backend.requests, hasLength(1));
    expect(requestJson(backend.requests.single), {'departmentId': 10});
    await repository.placePerson('3', const OrgPlacement.teamRemoval('20'));
    expect(backend.requests.last.method, 'DELETE');
    expect(backend.requests.last.url.path, '/api/users/3/team');
    backend.handler = (_) async => apiFail('FORBIDDEN', '不允许', status: 403);
    await expectLater(
      repository.placePerson('3', const OrgPlacement.teamMember('20')),
      throwsA(
        isA<AppFailure>().having((f) => f.kind, 'kind', FailureKind.forbidden),
      ),
    );
    expect(backend.requests, hasLength(3), reason: '拒绝后无删除补偿或旧接口回退');
  });

  test('组织名称写入无负责人字段且字段错误不降级', () async {
    backend.handler = (_) async => ok(null);
    await repository.createDepartment(const NewDepartmentDraft(name: '新部门'));
    await repository.updateDepartment(
      const DepartmentUpdateDraft(departmentId: '10', name: '改名'),
    );
    await repository.createTeam(
      const NewTeamDraft(departmentId: '10', name: '新组'),
    );
    await repository.updateTeam(
      const TeamUpdateDraft(teamId: '20', name: '改组名'),
    );
    for (final r in backend.requests) {
      expect(requestJson(r).containsKey('leaderId'), isFalse);
    }
    expect(requestJson(backend.requests[2]), {'deptId': 10, 'teamName': '新组'});
    await expectLater(
      repository.createDepartment(
        const NewDepartmentDraft(name: '旧载荷', leaderUserId: '3'),
      ),
      throwsA(
        isA<AppFailure>().having((f) => f.fieldName, 'field', 'leaderId'),
      ),
    );
    expect(backend.requests, hasLength(4), reason: '不能静默忽略混合任命载荷');
    backend.handler = (_) async =>
        apiFail('VALIDATION_FAILED', '字段错误', fields: {'teamId': '不存在'});
    await expectLater(
      repository.placePerson('3', const OrgPlacement.teamMember('20')),
      throwsA(isA<AppFailure>().having((f) => f.fieldName, 'field', 'teamId')),
    );
    expect(backend.requests, hasLength(5));
  });

  test('归档专用查询分页历史隔离且只允许真实管理员会话', () async {
    backend.handler = (request) async {
      expect(request.method, 'GET');
      expect(request.url.path.startsWith('/api/admin/'), isTrue);
      switch (request.url.path) {
        case '/api/admin/departments/archive':
          return ok(
            page([
              {'deptId': 10, 'deptName': '旧部门'},
            ]),
          );
        case '/api/admin/teams/archive':
          return ok(
            page([
              {'teamId': 20, 'deptId': 10, 'teamName': '旧团队'},
            ]),
          );
        case '/api/admin/tasks/archive':
          expect(request.url.queryParameters['departmentId'], '10');
          return ok(page([task()]));
        case '/api/admin/tasks/archive/90':
          return ok(task());
        case '/api/admin/task-history/archive/90/versions':
          final first = request.url.queryParameters['page'] == '0';
          return ok(
            page([
              {
                'id': first ? 501 : 502,
                'taskId': 90,
                'version': first ? 1 : 2,
                'recordedAt': '2026-01-01T00:00:00Z',
                'actorId': 1,
                'actorName': '管理员',
                'action': first ? 'CREATE' : 'UPDATE',
                'sourceVersionId': null,
                'summary': first ? '创建' : '审核',
              },
            ], last: !first),
          );
      }
      return apiFail('NOT_FOUND', '不存在', status: 404);
    };
    final departments = await repository.loadArchivedDepartments();
    expect(departments.single.teams, ['旧团队']);
    expect(departments.single.tasks.single.status, 'IN_PROGRESS');
    expect((await repository.loadArchivedTask('90')).content, '历史正文');
    expect(await repository.loadArchivedTaskHistory('90'), [
      '2026-01-01T00:00:00Z · 创建',
      '2026-01-01T00:00:00Z · 审核',
    ]);
    final before = backend.requests.length;
    for (final role in ['创始人', '员工', null]) {
      final denied = BackendOrganizationRepository(
        AdminApiContext(
          api: backend.api,
          actor: AdminActor(userId: '5', positionName: role),
        ),
      );
      await expectLater(
        denied.loadArchivedDepartments(),
        throwsA(
          isA<AppFailure>().having(
            (f) => f.kind,
            'kind',
            FailureKind.forbidden,
          ),
        ),
      );
      await expectLater(
        denied.loadArchivedTask('90'),
        throwsA(isA<AppFailure>()),
      );
      await expectLater(
        denied.loadArchivedTaskHistory('90'),
        throwsA(isA<AppFailure>()),
      );
    }
    expect(backend.requests, hasLength(before));
    backend.handler = (_) async => apiFail('FORBIDDEN', '不允许', status: 403);
    await expectLater(
      repository.loadArchivedTaskHistory('90'),
      throwsA(isA<AppFailure>()),
    );
    expect(
      backend.requests.last.url.path,
      '/api/admin/task-history/archive/90/versions',
    );
  });

  test('归档版本读取失败后按同一真实接口重试恢复且不接受旧字段', () async {
    backend.handler = (_) async =>
        apiFail('INTERNAL_ERROR', '历史读取失败', status: 500);
    await expectLater(
      repository.loadArchivedTaskHistory('90'),
      throwsA(isA<AppFailure>()),
    );
    backend.handler = (_) async => ok(
      page([
        {
          'id': 501,
          'taskId': 90,
          'version': 1,
          'recordedAt': '2026-01-01T00:00:00Z',
          'actorId': 1,
          'actorName': '管理员',
          'action': 'CREATE',
          'sourceVersionId': null,
          'summary': '创建任务',
        },
      ]),
    );
    expect(await repository.loadArchivedTaskHistory('90'), [
      '2026-01-01T00:00:00Z · 创建任务',
    ]);
    backend.handler = (_) async => ok(
      page([
        {'description': '错误的旧合同', 'createdTime': '2026-01-01T00:00:00Z'},
      ]),
    );
    await expectLater(
      repository.loadArchivedTaskHistory('90'),
      throwsA(isA<AppFailure>()),
    );
    expect(backend.requests, hasLength(3));
    for (final request in backend.requests) {
      expect(request.method, 'GET');
      expect(request.url.path, '/api/admin/task-history/archive/90/versions');
      expect(request.url.queryParameters['page'], '0');
    }
  });

  test('缺少单值归属或归档部门不一致时拒绝错误数据', () async {
    backend.handler = (_) async => ok(
      page([
        {'userId': 1, 'realName': '旧数据', 'status': 'ENABLED'},
      ]),
    );
    await expectLater(repository.loadOverview(), throwsA(isA<AppFailure>()));
    backend.handler = (_) async => ok(task(departmentId: 11));
    expect((await repository.loadArchivedTask('90')).departmentId, '11');
    backend.handler = (_) async => ok({'items': []});
    await expectLater(
      repository.loadArchivedDepartments(),
      throwsA(
        isA<AppFailure>().having(
          (f) => f.kind,
          'kind',
          FailureKind.malformedResponse,
        ),
      ),
    );
  });

  test('restrictedBusiness=true 不改变管理端组织投影', () async {
    backend.handler = (request) async {
      switch (request.url.path) {
        case '/api/users':
          return ok(
            page([
              {
                'userId': 1,
                'realName': '成员',
                'position': '员工',
                'status': 'ENABLED',
                'departmentId': 10,
                'teamId': null,
              },
            ]),
          );
        case '/api/departments':
          return ok(
            page([
              {
                'deptId': 10,
                'deptName': '研发部',
                'leaderId': 1,
                'restrictedBusiness': true,
              },
            ]),
          );
        case '/api/teams':
          return ok(page(const []));
      }
      return ok(null);
    };

    final overview = await repository.loadOverview();

    expect(overview.snapshot.departments.single.id, '10');
    expect(overview.snapshot.departments.single.name, '研发部');
  });
}
