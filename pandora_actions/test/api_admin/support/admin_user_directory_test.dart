import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:pandora_actions/admin/features/api/admin_api_context.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';

import 'test_admin_api.dart';

void main() {
  late MockBackend backend;
  String? cacheKey = 'user-a';

  setUp(() {
    backend = MockBackend();
    cacheKey = 'user-a';
  });

  http.Response usersResponse(String name) => ok(<String, dynamic>{
    'items': <Map<String, dynamic>>[
      <String, dynamic>{
        'userId': 1,
        'username': name,
        'realName': name,
        'position': '管理员',
        'status': 'ENABLED',
      },
    ],
    'page': 0,
    'size': 100,
    'total': 1,
    'last': true,
  });

  test('目录读取失败可重试，不被失败缓存卡死', () async {
    var calls = 0;
    backend.handler = (http.Request request) async {
      calls += 1;
      if (calls == 1) {
        return apiFail('INTERNAL_ERROR', '目录暂不可用', status: 500);
      }
      return usersResponse('新名字');
    };
    final directory = AdminUserDirectory(backend.api, cacheKey: () => cacheKey);

    await expectLater(directory.loadAll(), throwsA(isA<AppFailure>()));
    final users = await directory.loadAll();

    expect(users.single.name, '新名字');
    expect(calls, 4); // 失败与重试都会并行请求在职、离职两组。
  });

  test('会话用户变化后丢弃旧目录缓存；refresh 强制读取新事实', () async {
    var calls = 0;
    backend.handler = (http.Request request) async {
      calls += 1;
      return usersResponse(cacheKey == 'user-a' ? '甲的目录' : '乙的目录');
    };
    final directory = AdminUserDirectory(backend.api, cacheKey: () => cacheKey);

    expect((await directory.loadAll()).single.name, '甲的目录');
    expect((await directory.loadAll()).single.name, '甲的目录');
    expect(calls, 2); // 在职 + 离职两组各一次，之后命中缓存。

    cacheKey = 'user-b';
    expect((await directory.loadAll()).single.name, '乙的目录');
    expect(calls, 4);

    expect((await directory.loadAll(refresh: true)).single.name, '乙的目录');
    expect(calls, 6);
  });
}
