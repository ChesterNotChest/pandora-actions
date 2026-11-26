import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/time/business_time.dart';
import 'package:pandora_actions/field/features/calendar/api/calendar_api_repository.dart';
import 'package:pandora_actions/field/features/calendar/calendar_models.dart';
import 'package:pandora_actions/field/features/task_detail/api/task_detail_api_repository.dart';
import 'package:pandora_actions/field/features/task_detail/task_detail_models.dart';

import 'support.dart';

void main() {
  final BusinessTime time = BusinessTime.parseOffset('+05:30');

  Map<String, Object?> taskJson() => <String, Object?>{
    'id': 55,
    'name': '跨日任务',
    'detail': '边界时刻',
    'status': 'IN_PROGRESS',
    'creatorId': 42,
    'responsibleUserId': 42,
    'departmentId': 10,
    'startTime': '2026-09-30T18:29:59.999Z',
    'endTime': '2026-09-30T18:30:00.000Z',
    'completedTime': null,
    'createdTime': '2026-09-30T18:30:00.000Z',
    'assigneeIds': <int>[],
  };

  test('+05:30 日历查询把业务日边界换算成 UTC Z 毫秒', () async {
    final FieldApiTestHarness harness = FieldApiTestHarness((request) async {
      expect(request.url.path, '/api/tasks');
      expect(
        request.url.queryParameters['rangeStart'],
        '2026-09-30T18:30:00.000Z',
      );
      expect(
        request.url.queryParameters['rangeEnd'],
        '2026-10-02T18:29:59.999Z',
      );
      return jsonResponse(<String, Object?>{
        'items': <Object?>[taskJson()],
        'page': 0,
        'size': 20,
        'total': 1,
        'last': true,
      });
    });
    final api = await harness.build();
    addTearDown(harness.dispose);
    final CalendarApiRepository repository = CalendarApiRepository(
      api,
      time: time,
    );

    final CalendarTaskPage page = await repository.readTasks(
      CalendarQuery(
        start: DateTime.utc(2026, 10, 1),
        end: DateTime.utc(2026, 10, 2),
        limit: 20,
      ),
    );

    // +05:30 下为 2026-09-30 23:59:59.999 业务墙钟，不能只断言到日期。
    expect(page.tasks.single.start, DateTime.utc(2026, 9, 30, 23, 59, 59, 999));
    expect(page.tasks.single.end, DateTime.utc(2026, 10, 1));
  });

  test('+05:30 任务详情把响应时刻读成完整业务墙钟', () async {
    final FieldApiTestHarness harness = FieldApiTestHarness((request) async {
      if (request.url.path == '/api/tasks/55') {
        return jsonResponse(taskJson());
      }
      if (request.url.path == '/api/users/42') {
        return jsonResponse(<String, Object?>{
          'userId': 42,
          'username': 'me',
          'realName': '本人',
          'position': '部门老总',
          'status': 'ENABLED',
        });
      }
      return errorResponse(404, code: 'NOT_FOUND', message: 'unexpected');
    });
    final api = await harness.build();
    addTearDown(harness.dispose);
    final TaskDetailApiRepository repository = TaskDetailApiRepository(
      api,
      time: time,
    );

    final TaskDetailView view = await repository.loadTask('55');
    // 同一 +05:30 边界：23:59:59.999，不能被截成 00:00。
    expect(view.startAt, DateTime.utc(2026, 9, 30, 23, 59, 59, 999));
    expect(view.deadline, DateTime.utc(2026, 10, 1));
  });

  test('+05:30 写入把业务墙钟换算为 UTC Z 毫秒', () async {
    final FieldApiTestHarness harness = FieldApiTestHarness((request) async {
      if (request.url.path == '/api/tasks' && request.method == 'POST') {
        final Map<String, dynamic> body = jsonDecodeMap(request.body);
        expect(body['startTime'], '2026-09-30T18:30:00.000Z');
        expect(body['endTime'], '2026-10-01T18:30:00.000Z');
        return jsonResponse(<String, Object?>{'task': taskJson()});
      }
      if (request.url.path == '/api/users/42') {
        return jsonResponse(<String, Object?>{
          'userId': 42,
          'username': 'me',
          'realName': '本人',
          'position': '部门老总',
          'status': 'ENABLED',
        });
      }
      return errorResponse(404, code: 'NOT_FOUND', message: 'unexpected');
    });
    final api = await harness.build();
    addTearDown(harness.dispose);
    final TaskDetailApiRepository repository = TaskDetailApiRepository(
      api,
      time: time,
    );

    await repository.createTask(
      TaskDetailDraft(
        name: '边界任务',
        detail: '写入',
        startAt: DateTime.utc(2026, 10, 1),
        deadline: DateTime.utc(2026, 10, 2),
        assignees: const <TaskPerson>[],
      ),
    );
  });
}

Map<String, dynamic> jsonDecodeMap(String raw) {
  final Object? decoded = jsonDecode(raw);
  if (decoded is Map<String, dynamic>) return decoded;
  if (decoded is Map) {
    return decoded.map<String, dynamic>(
      (Object? key, Object? value) => MapEntry('$key', value),
    );
  }
  throw StateError('请求体不是 JSON 对象：$decoded');
}
