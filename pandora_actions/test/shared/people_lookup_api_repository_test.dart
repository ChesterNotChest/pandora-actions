import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/shared/people_lookup/people_lookup_api_repository.dart';
import 'package:pandora_actions/shared/people_lookup/people_lookup_repository.dart';

import '../api_field/support.dart';

void main() {
  test('真实请求逐级加载部门团队成员，按业务候选范围过滤并按id去重', () async {
    final harness = FieldApiTestHarness((request) async {
      switch (request.url.path) {
        case '/api/departments':
          final page = request.url.queryParameters['page'];
          return jsonResponse({
            'items': [
              {
                'deptId': page == '0' ? 1 : 2,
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
        case '/api/teams/10/members':
          return jsonResponse({
            'items': [
              {'userId': 1},
              {'userId': 2},
            ],
            'last': true,
          });
        case '/api/users':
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
    expect(harness.requests.length, requests);
    repo.invalidate();
    await repo.load(
      const PeopleLookupLocation.root(),
      keyword: '',
      scope: PeopleLookupScope.directory,
    );
    expect(harness.requests.length, requests + 2);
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
}
