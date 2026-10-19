import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:pandora_actions/field/features/home/api/home_api_repository.dart';
import 'package:pandora_actions/field/features/home/home_models.dart';
import 'package:pandora_actions/field/features/home/home_repository.dart';

import 'support.dart';

void main() {
  test('home 四个板块用真实路径与鉴权读取，公司任务使用独立配置', () async {
    final FieldApiTestHarness harness = FieldApiTestHarness((
      http.Request request,
    ) async {
      switch (request.url.path) {
        case '/api/goals/home':
          return jsonResponse(<String, Object?>{
            'revision': 3,
            'goals': <Object?>[
              <String, Object?>{
                'id': 11,
                'content': '成为更好的团队',
                'creatorId': 7,
                'editedAt': '2026-10-01T10:00:00',
                'state': 'IN_PROGRESS',
              },
            ],
          });
        case '/api/tasks/company-top':
          return jsonResponse({
            'revision': 2,
            'entries': [
              {
                'displayed': true,
                'task': {
                  'id': 70,
                  'name': '公司重点任务',
                  'status': 'IN_PROGRESS',
                  'source': 'COMPANY',
                  'creatorId': 7,
                  'startTime': '2026-10-01T00:00:00',
                  'endTime': '2026-10-08T18:00:00',
                },
              },
              {
                'displayed': false,
                'task': {
                  'id': 71,
                  'name': '隐藏任务',
                  'status': 'PENDING_REVIEW',
                  'source': 'COMPANY',
                  'creatorId': 7,
                  'startTime': '2026-10-01T00:00:00',
                  'endTime': '2026-10-08T18:00:00',
                },
              },
            ],
          });
        case '/api/tasks/assigned/home':
          return jsonResponse(<Object?>[
            <String, Object?>{
              'id': 21,
              'name': '整理季度计划',
              'status': 'IN_PROGRESS',
              'source': 'COMPANY',
              'creatorId': 7,
              'startTime': '2026-10-01T00:00:00',
              'endTime': '2026-10-08T18:00:00',
            },
          ]);
        case '/api/journals/recent':
          return jsonResponse(<String, Object?>{
            'items': <Object?>[
              <String, Object?>{
                'id': 31,
                'content': '今天的原文',
                'creatorId': 42,
                'date': '2026-10-17',
              },
            ],
            'page': 0,
            'size': 10,
            'total': 1,
            'last': true,
          });
      }
      return errorResponse(404, code: 'NOT_FOUND', message: 'unexpected');
    });
    final api = await harness.build();
    addTearDown(harness.dispose);
    final HomeApiRepository repository = HomeApiRepository(api);

    final List<HomeGoalSummary> goals = await repository.loadCompanyGoals();
    expect(goals.single.id, '11');
    expect(goals.single.text, '成为更好的团队');
    expect(goals.single.state, HomeGoalState.ongoing);

    final List<HomeTaskSummary> tasks = await repository.loadMyRelatedTasks();
    expect(tasks.single.id, '21');
    expect(tasks.single.status.label, '进行中');
    expect(tasks.single.dueAt, DateTime(2026, 10, 8));

    final List<HomeJournalSummary> journals = await repository
        .loadRecentJournals();
    expect(journals.single.id, '31');
    expect(journals.single.text, '今天的原文');
    expect(journals.single.businessDate, DateTime(2026, 10, 17));

    final companyTasks = await repository.loadCompanyTopTasks();
    expect(companyTasks.map((entry) => entry.task.id), ['70', '71']);
    expect(companyTasks.map((entry) => entry.showInHome), [true, false]);

    expect(harness.requests.length, 4);
    for (final http.Request request in harness.requests) {
      expect(request.headers['Authorization'], 'Bearer test-token');
    }
    final http.Request recent = harness.requests.firstWhere(
      (http.Request r) => r.url.path == '/api/journals/recent',
    );
    expect(recent.url.queryParameters['creatorId'], '42');
    expect(recent.url.queryParameters['page'], '0');
    expect(recent.url.queryParameters['size'], '10');
  });

  test('home 403 映射为权限失败且不返回空结果', () async {
    final FieldApiTestHarness harness = FieldApiTestHarness(
      (http.Request request) async =>
          errorResponse(403, code: 'FORBIDDEN', message: '无权读取该板块'),
    );
    final api = await harness.build();
    addTearDown(harness.dispose);
    final HomeApiRepository repository = HomeApiRepository(api);

    await expectLater(
      repository.loadCompanyGoals(),
      throwsA(
        isA<FieldHomeFailure>().having(
          (FieldHomeFailure f) => f.kind,
          'kind',
          HomeFailureKind.denied,
        ),
      ),
    );
  });
}
