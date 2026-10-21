import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:pandora_actions/admin/features/api/admin_api_context.dart';
import 'package:pandora_actions/admin/features/task/api/backend_task_repository.dart';
import 'package:pandora_actions/admin/features/task/task_models.dart';
import 'package:pandora_actions/core/time/business_time.dart';

import '../support/test_admin_api.dart';

void main() {
  test('+05:30 管理端创建/读取任务都使用配置业务时区与 UTC Z 毫秒', () async {
    final MockBackend backend = MockBackend();
    addTearDown(backend.api.close);
    final BackendAdminTaskRepository repository = BackendAdminTaskRepository(
      AdminApiContext(
        api: backend.api,
        actor: const AdminActor(
          userId: '1',
          displayName: '管理员甲',
          positionName: '管理员',
        ),
        businessTime: BusinessTime.parseOffset('+05:30'),
      ),
    );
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
      if (request.url.path == '/api/tasks' && request.method == 'POST') {
        final Map<String, dynamic> body = requestJson(request);
        expect(body['startTime'], '2026-09-30T18:30:00.000Z');
        expect(body['endTime'], '2026-10-01T18:30:00.000Z');
        return ok(<String, dynamic>{'task': _taskJson(), 'notice': '已创建'});
      }
      return apiFail('NOT_FOUND', 'unexpected ${request.url}');
    };

    final TaskMutationResult result = await repository.createTask(
      TaskDraft(
        name: '跨日任务',
        detail: '边界',
        startAt: DateTime.utc(2026, 10, 1),
        endAt: DateTime.utc(2026, 10, 2),
      ),
    );

    expect(result.task.startAt, DateTime.utc(2026, 10, 1));
    expect(result.task.endAt, DateTime.utc(2026, 10, 2));
    expect(result.task.createdAt, DateTime.utc(2026, 9, 30, 20));
  });
}

Map<String, dynamic> _taskJson() => <String, dynamic>{
  'id': 5,
  'name': '跨日任务',
  'detail': '边界',
  'status': 'PENDING_REVIEW',
  'source': 'COMPANY',
  'creatorId': 1,
  'startTime': '2026-09-30T18:30:00.000Z',
  'endTime': '2026-10-01T18:30:00.000Z',
  'completedTime': null,
  'createdTime': '2026-09-30T14:30:00.000Z',
  'assigneeIds': <int>[],
};
