import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:pandora_actions/admin/features/api/admin_api_context.dart';
import 'package:pandora_actions/admin/features/goal_archive/api/backend_goal_archive_repository.dart';
import 'package:pandora_actions/admin/features/goal_archive/goal_archive_models.dart';
import 'package:pandora_actions/admin/features/goal_archive/goal_archive_repository.dart';

import '../support/test_admin_api.dart';

void main() {
  late MockBackend backend;
  late BackendGoalArchiveRepository repository;

  setUp(() {
    backend = MockBackend();
    repository = BackendGoalArchiveRepository(
      AdminApiContext(api: backend.api),
    );
  });

  test('只查询 ARCHIVED，按 last 判末页，空集合是成功', () async {
    backend.handler = (http.Request request) async {
      if (request.url.path == '/api/users') {
        return ok(<String, dynamic>{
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
      }
      return ok(<String, dynamic>{
        'items': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 5,
            'content': '已归档目标',
            'creatorId': 1,
            'editedAt': '2026-10-02T08:00:00Z',
            'state': 'ARCHIVED',
          },
        ],
        'page': 0,
        'size': 20,
        'total': 1,
        'last': true,
      });
    };

    final result = await repository.readArchivedGoals(
      const GoalArchiveQuery(offset: 0, limit: 20),
    );

    expect(result, isA<GoalArchiveReadSuccess>());
    final success = result as GoalArchiveReadSuccess;
    expect(success.items.single.goalId, '5');
    expect(success.items.single.creator.name, '管理员甲');
    expect(success.items.single.isArchived, isTrue);
    expect(success.hasMore, isFalse);
    final goalsRequest = backend.requests.firstWhere(
      (request) => request.url.path == '/api/goals',
    );
    expect(goalsRequest.url.queryParameters, <String, String>{
      'state': 'ARCHIVED',
      'page': '0',
      'size': '20',
    });
  });

  test('查看权限拒绝与准入拒绝不冒充空集合', () async {
    backend.handler = (http.Request request) async =>
        apiFail('FORBIDDEN', '没有查看目标的权限', status: 403);

    final result = await repository.readArchivedGoals(
      const GoalArchiveQuery(offset: 0, limit: 20),
    );
    expect(result, isA<GoalArchiveReadFailure>());
    final failure = result as GoalArchiveReadFailure;
    expect(failure.kind, GoalArchiveFailureKind.goalViewDenied);
  });
}
