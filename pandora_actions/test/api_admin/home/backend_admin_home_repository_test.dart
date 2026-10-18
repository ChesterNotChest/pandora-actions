import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:pandora_actions/admin/features/api/admin_api_context.dart';
import 'package:pandora_actions/admin/features/home/api/backend_admin_home_repository.dart';
import 'package:pandora_actions/admin/features/home/admin_home_models.dart';
import 'package:pandora_actions/admin/features/home/admin_home_repository.dart';

import '../support/test_admin_api.dart';

void main() {
  late MockBackend backend;
  late BackendAdminHomeRepository repository;

  setUp(() {
    backend = MockBackend();
    repository = BackendAdminHomeRepository(AdminApiContext(api: backend.api));
  });

  test('五项指标读取真实端点、Bearer 头与参数', () async {
    backend.handler = (http.Request request) async {
      switch ('${request.method} ${request.url.path}') {
        case 'GET /api/users/active-count':
          return ok(<String, dynamic>{'activeCount': 7});
        case 'GET /api/departments/count':
          return ok(<String, dynamic>{'count': 3});
        case 'GET /api/teams/count':
          return ok(<String, dynamic>{'count': 4});
        case 'GET /api/goals/count':
          return ok(5);
        case 'GET /api/journals/green-wall':
          return ok(<Map<String, dynamic>>[
            <String, dynamic>{'date': '2026-10-01', 'count': 2},
            <String, dynamic>{'date': '2026-10-03', 'count': 1},
          ]);
        default:
          return apiFail('NOT_FOUND', 'unexpected ${request.url}');
      }
    };

    expect(await repository.readActiveHeadcount(), 7);
    expect(await repository.readDepartmentCount(), 3);
    expect(await repository.readTeamCount(), 4);
    expect(await repository.readGoalCount(), 5);

    final wall = await repository.readJournalDailyCounts(
      from: DateTime.utc(2026, 10, 1),
      to: DateTime.utc(2026, 10, 3),
    );
    expect(wall.from, DateTime.utc(2026, 10, 1));
    expect(wall.to, DateTime.utc(2026, 10, 3));
    expect(wall.days, <JournalDayCount>[
      JournalDayCount(businessDate: DateTime.utc(2026, 10, 1), count: 2),
      JournalDayCount(businessDate: DateTime.utc(2026, 10, 3), count: 1),
    ]);

    for (final request in backend.requests) {
      expect(request.headers['Authorization'], 'Bearer test-token');
    }
    final wallRequest = backend.requests.last;
    expect(wallRequest.url.queryParameters, <String, String>{
      'start': '2026-10-01',
      'end': '2026-10-03',
    });
  });

  test('绿墙聚合日期越界时不伪造读数', () async {
    backend.handler = (http.Request request) async => ok(<Map<String, dynamic>>[
      <String, dynamic>{'date': '2026-09-30', 'count': 1},
    ]);

    await expectLater(
      repository.readJournalDailyCounts(
        from: DateTime.utc(2026, 10, 1),
        to: DateTime.utc(2026, 10, 3),
      ),
      throwsA(isA<JournalWallReadException>()),
    );
  });

  test('权限拒绝映射为 MetricDenied，服务端失败映射为 BackendUnavailable', () async {
    backend.handler = (http.Request request) async =>
        apiFail('FORBIDDEN', '当前账号没有该权限', status: 403);
    await expectLater(
      repository.readActiveHeadcount(),
      throwsA(isA<MetricDenied>()),
    );

    backend.handler = (http.Request request) async =>
        apiFail('INTERNAL_ERROR', '服务内部错误', status: 500);
    await expectLater(
      repository.readDepartmentCount(),
      throwsA(isA<BackendUnavailable>()),
    );
  });

  test('缺少计数字段时显式失败，不返回 0', () async {
    backend.handler = (http.Request request) async => ok(<String, dynamic>{});
    await expectLater(
      repository.readTeamCount(),
      throwsA(isA<BackendUnavailable>()),
    );
  });
}
