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
              },
              <String, dynamic>{
                'userId': 3,
                'username': 'member',
                'realName': '团队成员',
                'position': '员工',
                'status': 'ENABLED',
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
    if (path == '/api/teams/20/members') {
      return ok(<String, dynamic>{
        'items': <Map<String, dynamic>>[
          <String, dynamic>{'userId': 3, 'teamId': 20},
        ],
        'page': 0,
        'size': 100,
        'total': 1,
        'last': true,
      });
    }
    if (path == '/api/user-departments' && request.method == 'GET') {
      final deptId = request.url.queryParameters['deptId'];
      if (deptId != '10') return ok(<dynamic>[]);
      return ok(<Map<String, dynamic>>[
        <String, dynamic>{'userId': 2, 'deptId': 10},
        <String, dynamic>{'userId': 3, 'deptId': 10},
      ]);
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
            },
            <String, dynamic>{
              'userId': 3,
              'username': 'member',
              'realName': '团队成员',
              'position': '员工',
              'status': 'ENABLED',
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
      if (path == '/api/teams/20/members') {
        return ok(<String, dynamic>{
          'items': <Map<String, dynamic>>[
            <String, dynamic>{'userId': 3, 'teamId': 20},
          ],
          'page': 0,
          'size': 100,
          'total': 1,
          'last': true,
        });
      }
      if (path == '/api/user-departments' && request.method == 'GET') {
        return ok(<Map<String, dynamic>>[
          <String, dynamic>{'userId': 1, 'deptId': 10},
          <String, dynamic>{'userId': 2, 'deptId': 10},
          <String, dynamic>{'userId': 3, 'deptId': 10},
        ]);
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
      if (request.method == 'GET' && request.url.path == '/api/teams/20') {
        return ok(<String, dynamic>{
          'teamId': 20,
          'teamName': '平台组',
          'deptId': 10,
          'leaderId': 2,
          'status': 'ENABLED',
        });
      }
      if (request.method == 'DELETE') return ok(null);
      if (request.url.path == '/api/departments' && request.method == 'POST') {
        return ok(<String, dynamic>{
          'deptId': 11,
          'deptName': '新部门',
          'leaderId': 2,
        });
      }
      if (request.url.path == '/api/departments/10') {
        return ok(<String, dynamic>{
          'deptId': 10,
          'deptName': '研发部改名',
          'leaderId': 2,
        });
      }
      if (request.url.path == '/api/teams' && request.method == 'POST') {
        return ok(<String, dynamic>{
          'teamId': 21,
          'teamName': '新团队',
          'deptId': 10,
          'leaderId': 3,
        });
      }
      if (request.url.path == '/api/teams/20' && request.method == 'PUT') {
        return ok(<String, dynamic>{
          'teamId': 20,
          'teamName': '平台组',
          'deptId': 10,
          'leaderId': 3,
        });
      }
      return ok(<String, dynamic>{'userId': 3, 'teamId': 20});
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

    final createDept = backend.requests[0];
    expect(createDept.method, 'POST');
    expect(createDept.url.path, '/api/departments');
    expect(requestJson(createDept), <String, dynamic>{
      'deptName': '新部门',
      'leaderId': 2,
    });

    final updateDept = backend.requests[1];
    expect(updateDept.method, 'PUT');
    expect(updateDept.url.path, '/api/departments/10');
    expect(requestJson(updateDept), <String, dynamic>{
      'deptName': '研发部改名',
      'leaderId': 2,
    });

    expect(backend.requests[2].method, 'DELETE');
    expect(backend.requests[2].url.path, '/api/departments/10');

    final createTeam = backend.requests[3];
    expect(createTeam.method, 'POST');
    expect(createTeam.url.path, '/api/teams');
    expect(requestJson(createTeam), <String, dynamic>{
      'deptId': 10,
      'teamName': '新团队',
      'leaderId': 3,
    });

    // 任命负责人先读取团队详情以取得当前团队名，再提交完整更新。
    expect(backend.requests[4].method, 'GET');
    expect(backend.requests[4].url.path, '/api/teams/20');
    final assign = backend.requests[5];
    expect(assign.method, 'PUT');
    expect(assign.url.path, '/api/teams/20');
    expect(requestJson(assign), <String, dynamic>{
      'teamName': '平台组',
      'leaderId': 3,
    });

    final addMember = backend.requests[6];
    expect(addMember.method, 'POST');
    expect(addMember.url.path, '/api/teams/20/members');
    expect(requestJson(addMember), <String, dynamic>{'userId': 3});

    final removeMember = backend.requests[7];
    expect(removeMember.method, 'DELETE');
    expect(removeMember.url.path, '/api/teams/20/members/3');

    final updateTeam = backend.requests[8];
    expect(updateTeam.method, 'PUT');
    expect(updateTeam.url.path, '/api/teams/20');
    expect(requestJson(updateTeam), <String, dynamic>{
      'teamName': '平台组改名',
      'leaderId': 3,
    });

    final deleteTeam = backend.requests[9];
    expect(deleteTeam.method, 'DELETE');
    expect(deleteTeam.url.path, '/api/teams/20');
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
    expect(body['leaderId'], isNull);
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

  test('部门成员维护使用生成客户端：POST 对写入、DELETE 按对移除', () async {
    backend.handler = (http.Request request) async {
      if (request.method == 'POST' &&
          request.url.path == '/api/user-departments') {
        return ok(<String, dynamic>{'deptId': 10, 'userId': 3});
      }
      if (request.method == 'DELETE' &&
          request.url.path == '/api/user-departments') {
        return ok(null);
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
    expect(add.method, 'POST');
    expect(add.url.path, '/api/user-departments');
    expect(requestJson(add), <String, dynamic>{'deptId': 10, 'userId': 3});

    final remove = backend.requests[1];
    expect(remove.method, 'DELETE');
    expect(remove.url.path, '/api/user-departments');
    expect(remove.url.queryParameters, <String, String>{
      'userId': '3',
      'deptId': '10',
    });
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
