import 'package:pandora_actions/admin/features/organization/organization_people_lookup_repository.dart';
import 'package:pandora_actions/core/people_lookup/people_lookup_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:pandora_actions/admin/features/api/admin_api_context.dart';
import 'package:pandora_actions/admin/features/organization/api/backend_organization_repository.dart';
import 'package:pandora_actions/admin/features/organization/organization_drafts.dart';
import 'package:pandora_actions/admin/features/organization/organization_models.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';

import '../support/test_admin_api.dart';

void main() {
  late MockBackend backend;
  late BackendOrganizationRepository repository;

  setUp(() {
    backend = MockBackend();
    repository = BackendOrganizationRepository(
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

  http.Response overviewResponse(http.Request request) {
    final path = request.url.path;
    if (path == '/api/users') {
      final enabled = request.url.queryParameters['status'] == 'ENABLED';
      final items = enabled
          ? <Map<String, dynamic>>[
              <String, dynamic>{
                'userId': 1,
                'username': 'admin',
                'realName': '管理员甲',
                'position': '管理员',
                'status': 'ENABLED',
              },
              <String, dynamic>{
                'userId': 2,
                'username': 'head',
                'realName': '部门负责人',
                'position': '部门老总',
                'status': 'ENABLED',
                'departmentId': 10,
              },
              <String, dynamic>{
                'userId': 3,
                'username': 'member',
                'realName': '团队成员',
                'position': '员工',
                'status': 'ENABLED',
                'departmentId': 10,
                'teamId': 20,
              },
            ]
          : <Map<String, dynamic>>[
              <String, dynamic>{
                'userId': 4,
                'username': 'gone',
                'realName': '离职成员',
                'position': '员工',
                'status': 'DISABLED',
              },
            ];
      return ok(<String, dynamic>{
        'items': items,
        'page': 0,
        'size': 100,
        'total': items.length,
        'last': true,
      });
    }
    if (path == '/api/departments') {
      return ok(<String, dynamic>{
        'items': <Map<String, dynamic>>[
          <String, dynamic>{'deptId': 10, 'deptName': '研发部', 'leaderId': 2},
        ],
        'page': 0,
        'size': 100,
        'total': 1,
        'last': true,
      });
    }
    if (path == '/api/teams') {
      return ok(<String, dynamic>{
        'items': <Map<String, dynamic>>[
          <String, dynamic>{
            'teamId': 20,
            'teamName': '平台组',
            'deptId': 10,
            'leaderId': 3,
          },
        ],
        'page': 0,
        'size': 100,
        'total': 1,
        'last': true,
      });
    }
    return apiFail('NOT_FOUND', 'unexpected $path');
  }

  test('读取完整组织树：部门/团队/负责人/成员与在职候选目录', () async {
    backend.handler = (http.Request request) async => overviewResponse(request);

    final overview = await repository.loadOverview();

    expect(overview.viewer.userId, '1');
    expect(overview.viewer.position, OrgPosition.admin);
    expect(overview.snapshot.departments, hasLength(1));
    final department = overview.snapshot.departments.single;
    expect(department.name, '研发部');
    expect(department.leader?.id, '2');
    expect(department.leader?.position, OrgPosition.departmentHead);
    expect(department.teams.single.id, '20');
    expect(department.teams.single.leader?.name, '团队成员');
    expect(department.teams.single.leader?.position, OrgPosition.employee);
    expect(department.teams.single.members.single.id, '3');
    expect(department.teams.single.members.single.name, '团队成员');
    expect(department.members.map((person) => person.id), <String>['2', '3']);
    expect(department.leader?.departmentIds, <String>{'10'});
    expect(department.teams.single.members.single.departmentIds, <String>{
      '10',
    });
    expect(overview.snapshot.directory.map((person) => person.id), <String>[
      '1',
      '2',
      '3',
    ]);
    expect(department.leader?.username, 'head');
    expect(department.teams.single.members.single.username, 'member');
    expect(overview.snapshot.directory.map((person) => person.username), [
      'admin',
      'head',
      'member',
    ]);
    final accountRows =
        await OrganizationPeopleLookupRepository(overview.snapshot).load(
          const PeopleLookupLocation.root(),
          keyword: 'MEMBER',
          scope: PeopleLookupScope.directory,
        );
    expect(accountRows.single.person!.id, '3');
    expect(accountRows.single.person!.username, 'member');
    expect(overview.snapshot.isPartial, isFalse);
  });

  test('非法遗留负责人仍如实读出职位，交由控制器层级过滤', () async {
    backend.handler = (http.Request request) async {
      final path = request.url.path;
      if (path == '/api/users') {
        return ok(<String, dynamic>{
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
              'username': 'head',
              'realName': '部门负责人',
              'position': '部门老总',
              'status': 'ENABLED',
              'departmentId': 10,
            },
            <String, dynamic>{
              'userId': 3,
              'username': 'member',
              'realName': '团队成员',
              'position': '员工',
              'status': 'ENABLED',
              'departmentId': 10,
              'teamId': 20,
            },
          ],
          'page': 0,
          'size': 100,
          'total': 3,
          'last': true,
        });
      }
      if (path == '/api/departments') {
        return ok(<String, dynamic>{
          'items': <Map<String, dynamic>>[
            <String, dynamic>{'deptId': 10, 'deptName': '研发部', 'leaderId': 1},
          ],
          'page': 0,
          'size': 100,
          'total': 1,
          'last': true,
        });
      }
      if (path == '/api/teams') {
        return ok(<String, dynamic>{
          'items': <Map<String, dynamic>>[
            <String, dynamic>{
              'teamId': 20,
              'teamName': '平台组',
              'deptId': 10,
              'leaderId': 2,
            },
          ],
          'page': 0,
          'size': 100,
          'total': 1,
          'last': true,
        });
      }
      return apiFail('NOT_FOUND', 'unexpected $path');
    };

    final overview = await repository.loadOverview();
    final department = overview.snapshot.departments.single;

    expect(department.leader?.id, '1');
    expect(department.leader?.position, OrgPosition.admin);
    expect(department.teams.single.leader?.id, '2');
    expect(
      department.teams.single.leader?.position,
      OrgPosition.departmentHead,
    );
    expect(
      overview.snapshot.directory.map((person) => person.id),
      containsAll(<String>['1', '2', '3']),
    );
  });

  test('部门与团队的全部维护动作使用生成客户端真实请求', () async {
    backend.handler = (http.Request request) async {
      final path = request.url.path;
      if (path.endsWith('/leader')) return ok(null);
      if (path == '/api/departments' && request.method == 'POST') {
        return ok(<String, dynamic>{'deptId': 11, 'deptName': '新部门'});
      }
      if (path == '/api/departments/10' && request.method == 'PUT') {
        return ok(<String, dynamic>{'deptId': 10, 'deptName': '研发部改名'});
      }
      if (path == '/api/teams' && request.method == 'POST') {
        return ok(<String, dynamic>{
          'teamId': 21,
          'teamName': '新团队',
          'deptId': 10,
        });
      }
      if (path == '/api/teams/20' && request.method == 'PUT') {
        return ok(<String, dynamic>{
          'teamId': 20,
          'teamName': '平台组改名',
          'deptId': 10,
        });
      }
      if (path == '/api/users/3/team') {
        return ok(<String, dynamic>{
          'userId': 3,
          'departmentId': 10,
          'teamId': 20,
          'position': '员工',
        });
      }
      if (request.method == 'DELETE') return ok(null);
      return apiFail(
        'NOT_FOUND',
        'unexpected ${request.method} ${request.url}',
      );
    };

    await repository.createDepartment(
      const NewDepartmentDraft(name: '新部门', leaderUserId: '2'),
    );
    await repository.updateDepartment(
      const DepartmentUpdateDraft(
        departmentId: '10',
        name: '研发部改名',
        leaderUserId: '2',
      ),
    );
    await repository.deleteDepartment(
      const DepartmentDeletion(departmentId: '10'),
    );
    await repository.createTeam(
      const NewTeamDraft(departmentId: '10', name: '新团队', leaderUserId: '3'),
    );
    await repository.assignTeamLeader(
      const LeaderAssignment(teamId: '20', leaderUserId: '3'),
    );
    await repository.addTeamMember(
      const MemberAddition(teamId: '20', userId: '3'),
    );
    await repository.removeTeamMember(
      const MemberRemoval(teamId: '20', userId: '3'),
    );
    await repository.updateTeam(
      const TeamUpdateDraft(teamId: '20', name: '平台组改名', leaderUserId: '3'),
    );
    await repository.deleteTeam(const TeamDeletion(teamId: '20'));

    final requests = backend.requests;
    expect(requests[0].method, 'POST');
    expect(requests[0].url.path, '/api/departments');
    expect(requestJson(requests[0]), <String, dynamic>{'deptName': '新部门'});
    expect(requests[1].method, 'PUT');
    expect(requests[1].url.path, '/api/departments/11/leader');
    expect(requestJson(requests[1]), <String, dynamic>{'userId': 2});

    expect(requests[2].method, 'PUT');
    expect(requests[2].url.path, '/api/departments/10');
    expect(requestJson(requests[2]), <String, dynamic>{'deptName': '研发部改名'});
    expect(requests[3].method, 'PUT');
    expect(requests[3].url.path, '/api/departments/10/leader');
    expect(requestJson(requests[3]), <String, dynamic>{'userId': 2});

    expect(requests[4].method, 'DELETE');
    expect(requests[4].url.path, '/api/departments/10');

    expect(requests[5].method, 'POST');
    expect(requests[5].url.path, '/api/teams');
    expect(requestJson(requests[5]), <String, dynamic>{
      'deptId': 10,
      'teamName': '新团队',
    });
    expect(requests[6].method, 'PUT');
    expect(requests[6].url.path, '/api/teams/21/leader');
    expect(requestJson(requests[6]), <String, dynamic>{'userId': 3});

    expect(requests[7].method, 'PUT');
    expect(requests[7].url.path, '/api/teams/20/leader');
    expect(requestJson(requests[7]), <String, dynamic>{'userId': 3});

    final addMember = requests[8];
    expect(addMember.method, 'PUT');
    expect(addMember.url.path, '/api/users/3/team');
    expect(requestJson(addMember), <String, dynamic>{'teamId': 20});

    final removeMember = requests[9];
    expect(removeMember.method, 'DELETE');
    expect(removeMember.url.path, '/api/users/3/team');

    expect(requests[10].method, 'PUT');
    expect(requests[10].url.path, '/api/teams/20');
    expect(requestJson(requests[10]), <String, dynamic>{'teamName': '平台组改名'});
    expect(requests[11].method, 'PUT');
    expect(requests[11].url.path, '/api/teams/20/leader');
    expect(requestJson(requests[11]), <String, dynamic>{'userId': 3});

    expect(requests[12].method, 'DELETE');
    expect(requests[12].url.path, '/api/teams/20');
  });

  test('创建团队允许负责人留空并沿用现有请求', () async {
    backend.handler = (http.Request request) async {
      if (request.method == 'POST' && request.url.path == '/api/teams') {
        return ok(<String, dynamic>{
          'teamId': 21,
          'teamName': '新团队',
          'deptId': 10,
        });
      }
      return apiFail(
        'NOT_FOUND',
        'unexpected ${request.method} ${request.url}',
      );
    };

    await repository.createTeam(
      const NewTeamDraft(departmentId: '10', name: '新团队', leaderUserId: ''),
    );

    final create = backend.requests.single;
    expect(create.method, 'POST');
    expect(create.url.path, '/api/teams');
    final body = requestJson(create);
    expect(body['deptId'], 10);
    expect(body['teamName'], '新团队');
    expect(body.containsKey('leaderId'), isFalse);
  });

  test('服务端 403 原样成为 AppFailure.forbidden', () async {
    backend.handler = (http.Request request) async =>
        apiFail('FORBIDDEN', '没有该操作权限', status: 403);

    await expectLater(
      repository.createTeam(
        const NewTeamDraft(departmentId: '10', name: '团队', leaderUserId: '3'),
      ),
      throwsA(
        isA<AppFailure>().having(
          (failure) => failure.kind,
          'kind',
          FailureKind.forbidden,
        ),
      ),
    );
  });

  test('部门成员维护使用单值用户归属命令', () async {
    backend.handler = (http.Request request) async {
      if (request.method == 'PUT' &&
          request.url.path == '/api/users/3/department') {
        return ok(<String, dynamic>{
          'userId': 3,
          'departmentId': 10,
          'position': '员工',
        });
      }
      if (request.method == 'DELETE' &&
          request.url.path == '/api/users/3/department') {
        return ok(<String, dynamic>{
          'userId': 3,
          'departmentId': null,
          'position': '员工',
        });
      }
      return apiFail(
        'NOT_FOUND',
        'unexpected ${request.method} ${request.url}',
      );
    };

    await repository.addDepartmentMember(
      const DepartmentMemberAddition(departmentId: '10', userId: '3'),
    );
    await repository.removeDepartmentMember(
      const DepartmentMemberRemoval(departmentId: '10', userId: '3'),
    );

    final add = backend.requests[0];
    expect(add.method, 'PUT');
    expect(add.url.path, '/api/users/3/department');
    expect(requestJson(add), <String, dynamic>{'departmentId': 10});

    final remove = backend.requests[1];
    expect(remove.method, 'DELETE');
    expect(remove.url.path, '/api/users/3/department');
  });

  test('部门成员 400 保留校验类别与字段，不伪装成功', () async {
    backend.handler = (http.Request request) async => apiFail(
      'VALIDATION_FAILED',
      '请求参数校验失败',
      fields: <String, dynamic>{'deptId': '移除该归属会破坏团队归属一致性'},
    );

    await expectLater(
      repository.removeDepartmentMember(
        const DepartmentMemberRemoval(departmentId: '10', userId: '3'),
      ),
      throwsA(
        isA<AppFailure>()
            .having((failure) => failure.kind, 'kind', FailureKind.validation)
            .having((failure) => failure.fieldName, 'fieldName', 'deptId')
            .having((failure) => failure.code, 'code', 'VALIDATION_FAILED'),
      ),
    );
  });

  test('部门成员 403 原样成为 AppFailure.forbidden', () async {
    backend.handler = (http.Request request) async =>
        apiFail('FORBIDDEN', '没有该操作权限', status: 403);

    await expectLater(
      repository.addDepartmentMember(
        const DepartmentMemberAddition(departmentId: '10', userId: '3'),
      ),
      throwsA(
        isA<AppFailure>().having(
          (failure) => failure.kind,
          'kind',
          FailureKind.forbidden,
        ),
      ),
    );
  });
}
