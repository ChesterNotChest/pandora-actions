import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/shared/people_lookup/people_lookup_api_repository.dart';
import 'package:pandora_actions/core/people_lookup/people_lookup_repository.dart';

import '../api_field/support.dart';

void main() {
  test(
    'Business access empty success, forbidden, revocation and errors',
    () async {
      int journalStatus = 200;
      int taskStatus = 200;
      final harness = FieldApiTestHarness((request) async {
        switch (request.url.path) {
          case '/api/departments':
            return jsonResponse({'items': [], 'last': true});
          case '/api/users':
            return jsonResponse({
              'items': [
                {
                  'userId': 7,
                  'realName': 'Business access revalidation and failures',
                  'username': 'scope',
                  'position': 'EMPLOYEE',
                },
              ],
              'last': true,
            });
          case '/api/journals':
          case '/api/tasks':
            final status = request.url.path == '/api/tasks'
                ? taskStatus
                : journalStatus;
            if (status != 200) {
              return errorResponse(
                status,
                code: status == 403
                    ? 'FORBIDDEN'
                    : status == 401
                    ? 'UNAUTHENTICATED'
                    : 'INTERNAL_ERROR',
                message: 'Business access revalidation and failures',
              );
            }
            return jsonResponse({'items': [], 'last': true});
          default:
            fail('unexpected request: ${request.url}');
        }
      });
      final api = await harness.build();
      addTearDown(harness.dispose);
      final repo = PeopleLookupApiRepository(
        api.invoke,
        currentUserId: () => api.currentUserId,
      );
      const location = PeopleLookupLocation(
        level: PeopleLookupLevel.other,
        id: 'other',
        label: 'Business access revalidation and failures',
      );
      Future<bool> allowed() async => (await repo.load(
        location,
        keyword: '',
        scope: PeopleLookupScope.directory,
      )).single.person!.canViewBusiness;
      expect(
        await allowed(),
        isTrue,
        reason: 'Business access revalidation and failures',
      );
      journalStatus = 403;
      expect(
        await allowed(),
        isFalse,
        reason: 'Business access revalidation and failures',
      );
      journalStatus = 200;
      taskStatus = 403;
      expect(await allowed(), isFalse);
      taskStatus = 200;
      expect(await allowed(), isTrue);
      journalStatus = 500;
      await expectLater(allowed(), throwsA(anything));
      journalStatus = 401;
      await expectLater(allowed(), throwsA(anything));
      journalStatus = 400;
      await expectLater(
        allowed(),
        throwsA(anything),
        reason: '请求契约错误是读取失败，不是无权限灰显',
      );
    },
  );

  test('日志业务探测发送后端必填的起止日期', () async {
    final harness = FieldApiTestHarness((request) async {
      switch (request.url.path) {
        case '/api/departments':
          return jsonResponse({'items': [], 'last': true});
        case '/api/users':
          return jsonResponse({
            'items': [
              {
                'userId': 7,
                'realName': '日期契约',
                'username': 'probe',
                'position': 'EMPLOYEE',
              },
            ],
            'last': true,
          });
        case '/api/tasks':
          return jsonResponse({'items': [], 'last': true});
        case '/api/journals':
          final start = request.url.queryParameters['start'];
          final end = request.url.queryParameters['end'];
          expect(start, isNotNull, reason: '日志接口要求 start');
          expect(end, isNotNull, reason: '日志接口要求 end');
          expect(start, matches(RegExp(r'^\d{4}-\d{2}-\d{2}$')));
          expect(end, matches(RegExp(r'^\d{4}-\d{2}-\d{2}$')));
          expect(
            DateTime.parse(start!).isAfter(DateTime.parse(end!)),
            isFalse,
            reason: '起点不能晚于终点',
          );
          expect(request.url.queryParameters['creatorId'], '7');
          expect(request.url.queryParameters['page'], '0');
          expect(request.url.queryParameters['size'], '1');
          return jsonResponse({'items': [], 'last': true});
        default:
          fail('unexpected request: ${request.url}');
      }
    });
    final api = await harness.build();
    addTearDown(harness.dispose);
    final repo = PeopleLookupApiRepository(
      api.invoke,
      currentUserId: () => api.currentUserId,
    );
    const location = PeopleLookupLocation(
      level: PeopleLookupLevel.other,
      id: 'other',
      label: '日期契约',
    );
    final rows = await repo.load(
      location,
      keyword: '',
      scope: PeopleLookupScope.directory,
    );
    expect(rows.single.person!.canViewBusiness, isTrue);
  });

  test('其他人员只包含管理员创始人及无有效部门人员，部门关系失败不冒充无部门', () async {
    bool failDept2 = false;
    final harness = FieldApiTestHarness((request) async {
      switch (request.url.path) {
        case '/api/tasks':
        case '/api/journals':
          return jsonResponse({'items': [], 'last': true});
        case '/api/departments':
          return jsonResponse({
            'items': [
              {'deptId': 1, 'deptName': '研发部', 'restrictedBusiness': false},
              {'deptId': 2, 'deptName': '市场部', 'restrictedBusiness': true},
            ],
            'last': true,
          });
        case '/api/users':
          final deptId = request.url.queryParameters['departmentId'];
          if (deptId != null) {
            if (failDept2 && deptId == '2') {
              return errorResponse(
                500,
                code: 'INTERNAL_ERROR',
                message: '部门关系读取失败',
              );
            }
            return jsonResponse({
              'items': <Map<String, int>>[
                if (deptId == '1') ...<Map<String, int>>[
                  {'userId': 1},
                  {'userId': 4},
                ],
                if (deptId == '2') {'userId': 5},
              ],
              'last': true,
            });
          }
          return jsonResponse({
            'items': [
              {
                'userId': 1,
                'realName': '管理员',
                'username': 'admin',
                'position': 'ADMIN',
              },
              {
                'userId': 2,
                'realName': '创始人',
                'username': 'founder',
                'position': 'FOUNDER',
              },
              {
                'userId': 3,
                'realName': '无部门人员',
                'username': 'nodept',
                'position': 'EMPLOYEE',
              },
              {
                'userId': 4,
                'realName': '研发成员',
                'username': 'dev',
                'position': 'EMPLOYEE',
              },
              {
                'userId': 5,
                'realName': '市场成员',
                'username': 'market',
                'position': 'EMPLOYEE',
              },
            ],
            'last': true,
          });
        default:
          fail('unexpected request: ${request.url}');
      }
    });
    final api = await harness.build();
    addTearDown(harness.dispose);
    final repo = PeopleLookupApiRepository(
      api.invoke,
      currentUserId: () => api.currentUserId,
    );
    final rootRows = await repo.load(
      const PeopleLookupLocation.root(),
      keyword: '',
      scope: PeopleLookupScope.directory,
    );
    expect(rootRows[0].restrictedBusiness, isFalse);
    expect(rootRows[0].label, '研发部');
    expect(rootRows[1].restrictedBusiness, isTrue);
    expect(rootRows[1].label, '市场部');
    const PeopleLookupLocation other = PeopleLookupLocation(
      level: PeopleLookupLevel.other,
      id: 'other',
      label: '其他人员',
    );

    final rows = await repo.load(
      other,
      keyword: '',
      scope: PeopleLookupScope.directory,
    );
    expect(rows.map((row) => row.person!.id), <String>[
      '1',
      '2',
      '3',
    ], reason: '管理员/创始人即使已归属部门仍应在其他人员；无部门人员也应在；普通部门成员不应混入');

    failDept2 = true;
    repo.invalidate();
    await expectLater(
      repo.load(other, keyword: '', scope: PeopleLookupScope.directory),
      throwsA(anything),
      reason: '部门关系读取失败必须报错，不能返回被误判为“无部门”的集合',
    );
    failDept2 = false;
    final retry = await repo.load(
      other,
      keyword: '',
      scope: PeopleLookupScope.directory,
    );
    expect(retry.map((row) => row.person!.id), <String>['1', '2', '3']);
  });
  test('真实请求逐级加载部门团队成员，按业务候选范围过滤并按id去重', () async {
    final harness = FieldApiTestHarness((request) async {
      switch (request.url.path) {
        case '/api/tasks':
        case '/api/journals':
          return jsonResponse({'items': [], 'last': true});
        case '/api/departments':
          final page = request.url.queryParameters['page'];
          return jsonResponse({
            'items': [
              {
                'deptId': page == '0' ? 1 : 2,
                'restrictedBusiness': false,
                'deptName': page == '0' ? '研发部' : '市场部',
              },
            ],
            'last': page != '0',
          });
        case '/api/teams':
          return jsonResponse({
            'items': [
              {'teamId': 10, 'teamName': '研发组', 'deptId': 1},
              {'teamId': 20, 'teamName': '市场组', 'deptId': 2},
            ],
            'last': true,
          });
        case '/api/users':
          final teamId = request.url.queryParameters['teamId'];
          if (teamId != null) {
            expect(teamId, '10');
            return jsonResponse({
              'items': [
                {'userId': 1},
                {'userId': 2},
              ],
              'last': true,
            });
          }
          expect(request.url.queryParameters['status'], 'ENABLED');
          return jsonResponse({
            'items': [
              {
                'userId': 1,
                'realName': '张三',
                'username': 'zhangsan',
                'position': 'EMPLOYEE',
              },
              {
                'userId': 1,
                'realName': '张三',
                'username': 'zhangsan',
                'position': 'EMPLOYEE',
              },
              {
                'userId': 2,
                'realName': '李四',
                'username': 'lisi',
                'position': 'EMPLOYEE',
              },
            ],
            'last': true,
          });
        default:
          fail('unexpected request: ${request.url}');
      }
    });
    final api = await harness.build();
    addTearDown(harness.dispose);
    final repo = PeopleLookupApiRepository(
      api.invoke,
      currentUserId: () => api.currentUserId,
    );
    final root = await repo.load(
      const PeopleLookupLocation.root(),
      keyword: '',
      scope: PeopleLookupScope.directory,
    );
    expect(root.map((r) => r.label), ['研发部', '市场部', '其他人员']);
    expect(
      harness.requests.every((r) => r.url.path == '/api/departments'),
      isTrue,
    );
    final department = await repo.load(
      root.first.destination!,
      keyword: '',
      scope: PeopleLookupScope.directory,
    );
    expect(department.map((r) => r.label), ['部门全部人员', '研发组']);
    final people = await repo.load(
      department.last.destination!,
      keyword: 'ZHANG',
      scope: const PeopleLookupScope(key: 'limited', allowedPersonIds: {'1'}),
    );
    expect(people.map((r) => r.person!.id), ['1']);
    final requests = harness.requests.length;
    await repo.load(
      department.last.destination!,
      keyword: '张',
      scope: PeopleLookupScope.directory,
    );
    expect(harness.requests.length, requests + 2);
    repo.invalidate();
    await repo.load(
      const PeopleLookupLocation.root(),
      keyword: '',
      scope: PeopleLookupScope.directory,
    );
    expect(harness.requests.length, requests + 4);
  });
  test('组织归档和人员离职后刷新不复用旧目录', () async {
    var active = true;
    final harness = FieldApiTestHarness((request) async {
      switch (request.url.path) {
        case '/api/departments':
          return jsonResponse({
            'items': [
              if (active)
                {'deptId': 1, 'deptName': '有效部门', 'restrictedBusiness': false},
            ],
            'last': true,
          });
        case '/api/teams':
          return jsonResponse({
            'items': [
              if (active) {'teamId': 10, 'teamName': '有效团队', 'deptId': 1},
            ],
            'last': true,
          });
        case '/api/users':
          if (!request.url.queryParameters.containsKey('departmentId') &&
              !request.url.queryParameters.containsKey('teamId')) {
            expect(request.url.queryParameters['status'], 'ENABLED');
          } else {
            expect(
              request.url.queryParameters['teamId'] ??
                  request.url.queryParameters['departmentId'],
              anyOf('1', '10'),
            );
          }
          return jsonResponse({
            'items': [
              if (active)
                {
                  'userId': 7,
                  'realName': '在职成员',
                  'username': 'member',
                  'position': 'EMPLOYEE',
                },
            ],
            'last': true,
          });
        case '/api/tasks':
        case '/api/journals':
          return jsonResponse({'items': [], 'last': true});
        default:
          fail('不得调用旧关系或归档接口: ${request.url}');
      }
    });
    final api = await harness.build();
    addTearDown(harness.dispose);
    final repo = PeopleLookupApiRepository(
      api.invoke,
      currentUserId: () => api.currentUserId,
    );
    const root = PeopleLookupLocation.root();
    final initial = await repo.load(
      root,
      keyword: '',
      scope: PeopleLookupScope.directory,
    );
    final department = await repo.load(
      initial.first.destination!,
      keyword: '',
      scope: PeopleLookupScope.directory,
    );
    final people = await repo.load(
      department.last.destination!,
      keyword: '',
      scope: PeopleLookupScope.directory,
    );
    expect(initial.map((row) => row.label), ['有效部门', '其他人员']);
    expect(department.map((row) => row.label), ['部门全部人员', '有效团队']);
    expect(people.single.person!.name, '在职成员');

    // 服务端当前普通集合已排除归档组织与离职人员。
    active = false;
    repo.invalidate();
    final refreshed = await repo.load(
      root,
      keyword: '',
      scope: PeopleLookupScope.directory,
    );
    expect(refreshed.map((row) => row.label), ['其他人员']);
    final others = await repo.load(
      refreshed.single.destination!,
      keyword: '',
      scope: PeopleLookupScope.directory,
    );
    expect(others, isEmpty);
    expect(
      harness.requests.any(
        (request) => request.url.path.contains('user-departments'),
      ),
      isFalse,
    );
    expect(
      harness.requests.any((request) => request.url.path.contains('/members')),
      isFalse,
    );
  });

  test('分页缺少last或请求失败显式报错，并允许重新读取', () async {
    var malformed = true;
    final harness = FieldApiTestHarness(
      (request) async =>
          jsonResponse({'items': [], if (!malformed) 'last': true}),
    );
    final api = await harness.build();
    addTearDown(harness.dispose);
    final repo = PeopleLookupApiRepository(
      api.invoke,
      currentUserId: () => api.currentUserId,
    );
    await expectLater(
      repo.load(
        const PeopleLookupLocation.root(),
        keyword: '',
        scope: PeopleLookupScope.directory,
      ),
      throwsA(anything),
    );
    malformed = false;
    final rows = await repo.load(
      const PeopleLookupLocation.root(),
      keyword: '',
      scope: PeopleLookupScope.directory,
    );
    expect(rows.single.label, '其他人员');
  });
  test('无会话不发送目录请求', () async {
    var calls = 0;
    final repo = PeopleLookupApiRepository((_) async {
      calls++;
      return null;
    }, currentUserId: () => null);
    await expectLater(
      repo.load(
        const PeopleLookupLocation.root(),
        keyword: '',
        scope: PeopleLookupScope.directory,
      ),
      throwsA(anything),
    );
    expect(calls, 0);
  });

  Future<void> expectMalformedFor(Map<String, dynamic> Function() row) async {
    final FieldApiTestHarness harness = FieldApiTestHarness((request) async {
      switch (request.url.path) {
        case '/api/departments':
          return jsonResponse({
            'items': [row()],
            'last': true,
          });
        case '/api/users':
          return jsonResponse({'items': [], 'last': true});
      }
      fail('unexpected ${request.url}');
    });
    final api = await harness.build();
    addTearDown(harness.dispose);
    final repo = PeopleLookupApiRepository(
      api.invoke,
      currentUserId: () => api.currentUserId,
    );
    await expectLater(
      repo.load(
        const PeopleLookupLocation.root(),
        keyword: '',
        scope: PeopleLookupScope.directory,
      ),
      throwsA(isA<AppFailure>()),
    );
  }

  test('集合缺少 restrictedBusiness 为 malformed', () async {
    await expectMalformedFor(() => {'deptId': 1, 'deptName': '研发部'});
  });

  test('集合 restrictedBusiness 为 null 为 malformed', () async {
    await expectMalformedFor(
      () => {'deptId': 1, 'deptName': '研发部', 'restrictedBusiness': null},
    );
  });

  test('集合 restrictedBusiness 非 bool 为 malformed', () async {
    await expectMalformedFor(
      () => {'deptId': 1, 'deptName': '研发部', 'restrictedBusiness': 'true'},
    );
  });
}
