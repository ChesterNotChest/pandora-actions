import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:pandora_actions/core/ui/task_status.dart';
import 'package:pandora_actions/field/features/personal_top_tasks/api/personal_top_tasks_api_repository.dart';
import 'package:pandora_actions/field/features/personal_top_tasks/personal_top_tasks_models.dart';
import 'package:pandora_actions/field/features/personal_top_tasks/personal_top_tasks_repository.dart';

import 'support.dart';

void main() {
  test('个人十大按 displayOrder 读、按 1 起始写、候选 0 基分页', () async {
    final FieldApiTestHarness harness = FieldApiTestHarness((
      http.Request request,
    ) async {
      if (request.url.path == '/api/tasks/assigned/personal-top') {
        if (request.method == 'GET') {
          return jsonResponse(<Object?>[
            <String, Object?>{
              'displayOrder': 2,
              'task': <String, Object?>{
                'id': 2,
                'name': '第二项',
                'status': 'CLOSED',
                'startTime': '2026-09-30T16:00:00.000Z',
                'endTime': '2026-10-01T16:00:00.000Z',
              },
            },
            <String, Object?>{
              'displayOrder': 1,
              'task': <String, Object?>{
                'id': 1,
                'name': '第一项',
                'status': 'IN_PROGRESS',
                'startTime': '2026-09-30T16:00:00.000Z',
                'endTime': '2026-10-02T16:00:00.000Z',
              },
            },
          ]);
        }
        final Map<String, dynamic> body =
            jsonDecode(request.body) as Map<String, dynamic>;
        final List<dynamic> entries = body['entries'] as List<dynamic>;
        expect(entries.length, 2);
        expect((entries[0] as Map<String, dynamic>)['taskId'], 1);
        expect((entries[0] as Map<String, dynamic>)['displayOrder'], 1);
        expect((entries[1] as Map<String, dynamic>)['taskId'], 2);
        expect((entries[1] as Map<String, dynamic>)['displayOrder'], 2);
        return jsonResponse(<Object?>[
          <String, Object?>{
            'displayOrder': 1,
            'task': <String, Object?>{
              'id': 1,
              'name': '第一项',
              'status': 'IN_PROGRESS',
            },
          },
          <String, Object?>{
            'displayOrder': 2,
            'task': <String, Object?>{
              'id': 2,
              'name': '第二项',
              'status': 'CLOSED',
            },
          },
        ]);
      }
      if (request.url.path == '/api/tasks/assigned/candidates') {
        expect(request.url.queryParameters['page'], '1');
        expect(request.url.queryParameters['size'], '20');
        return jsonResponse(<String, Object?>{
          'items': <Object?>[
            <String, Object?>{'id': 3, 'name': '候选第三项', 'status': 'REJECTED'},
          ],
          'page': 1,
          'size': 20,
          'total': 21,
          'last': false,
        });
      }
      return errorResponse(404, code: 'NOT_FOUND', message: 'unexpected');
    });
    final api = await harness.build();
    addTearDown(harness.dispose);
    final PersonalTopTasksApiRepository repository =
        PersonalTopTasksApiRepository(api);

    final PersonalTopTasksSnapshot snapshot = await repository.readMyTopTasks();
    expect(snapshot.entries.map((e) => e.taskId), <String>['1', '2']);
    expect(snapshot.entries.first.title, '第一项');

    final PersonalTopTasksSnapshot saved = await repository.saveMyTopTasks(
      <String>['1', '2'],
    );
    expect(saved.entries.map((e) => e.taskId), <String>['1', '2']);

    final PersonalTopTasksCandidatePage candidates = await repository
        .readCandidates(offset: 20, limit: 20);
    expect(candidates.items.single.taskId, '3');
    expect(candidates.items.single.status, TaskStatus.rejected);
    expect(candidates.items.single.displayStatusLabel, '已驳回');
    expect(candidates.hasMore, isTrue);

    expect(
      harness.requests.every(
        (r) => r.headers['Authorization'] == 'Bearer test-token',
      ),
      isTrue,
    );
  });

  test('个人十大写入失败映射为领域失败且不返回空名单', () async {
    final FieldApiTestHarness harness = FieldApiTestHarness(
      (http.Request request) async =>
          errorResponse(409, code: 'STATE_CONFLICT', message: '名单已被其他操作改动'),
    );
    final api = await harness.build();
    addTearDown(harness.dispose);
    final PersonalTopTasksApiRepository repository =
        PersonalTopTasksApiRepository(api);

    await expectLater(
      repository.saveMyTopTasks(<String>['1']),
      throwsA(
        isA<PersonalTopTasksFailure>().having(
          (PersonalTopTasksFailure f) => f.kind,
          'kind',
          PersonalTopTasksFailureKind.conflict,
        ),
      ),
    );
  });
}
