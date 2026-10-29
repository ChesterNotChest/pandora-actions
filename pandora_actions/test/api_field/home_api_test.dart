import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:pandora_actions/field/features/home/api/home_api_repository.dart';
import 'package:pandora_actions/field/features/home/home_models.dart';
import 'package:pandora_actions/field/features/home/home_repository.dart';

import 'support.dart';

void main() {
  test('home 四格用真实路径/头读取：右上即将到期、左下保存名单、右下今天', () async {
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
                'editedAt': '2026-10-01T02:00:00.000Z',
                'state': 'IN_PROGRESS',
              },
            ],
          });
        case '/api/tasks/assigned/upcoming-home':
          return jsonResponse(<Object?>[
            <String, Object?>{
              'id': 51,
              'name': '今天到期的关闭任务',
              'status': 'CLOSED',
              'source': 'COMPANY',
              'creatorId': 7,
              'startTime': '2026-09-30T16:00:00.000Z',
              'endTime': '2026-10-17T10:00:00.000Z',
            },
            <String, Object?>{
              'id': 52,
              'name': '明天到期的进行中任务',
              'status': 'IN_PROGRESS',
              'source': 'COMPANY',
              'creatorId': 7,
              'startTime': '2026-09-30T16:00:00.000Z',
              'endTime': '2026-10-18T10:00:00.000Z',
            },
          ]);
        case '/api/tasks/assigned/personal-top':
          return jsonResponse(<Object?>[
            <String, Object?>{
              'displayOrder': 1,
              'task': <String, Object?>{
                'id': 21,
                'name': '整理季度计划',
                'status': 'IN_PROGRESS',
                'source': 'COMPANY',
                'creatorId': 7,
                'startTime': '2026-09-30T16:00:00.000Z',
                'endTime': '2026-10-08T10:00:00.000Z',
              },
            },
            <String, Object?>{
              'displayOrder': 2,
              'task': <String, Object?>{
                'id': 22,
                'name': '已关闭但仍在保存名单中的任务',
                'status': 'CLOSED',
                'source': 'COMPANY',
                'creatorId': 7,
                'startTime': '2026-09-30T16:00:00.000Z',
                'endTime': '2026-10-09T10:00:00.000Z',
              },
            },
          ]);
        case '/api/journals':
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
            'size': 1,
            'total': 1,
            'last': true,
          });
      }
      return errorResponse(404, code: 'NOT_FOUND', message: 'unexpected');
    });
    final api = await harness.build();
    addTearDown(harness.dispose);
    final HomeApiRepository repository = HomeApiRepository(
      api,
      clock: _FixedClock(DateTime.utc(2026, 10, 17, 2)),
    );

    final List<HomeGoalSummary> goals = await repository.loadCompanyGoals();
    expect(goals.single.id, '11');
    expect(goals.single.text, '成为更好的团队');
    expect(goals.single.state, HomeGoalState.ongoing);

    final List<HomeTaskSummary> upcoming = await repository
        .loadCompanyTopTasks();
    expect(upcoming.map((HomeTaskSummary t) => t.id), <String>['51', '52']);
    expect(upcoming.first.status.label, '已关闭');
    expect(upcoming.first.dueAt, DateTime.utc(2026, 10, 17));

    final List<HomeTaskSummary> related = await repository.loadMyRelatedTasks();
    expect(related.map((HomeTaskSummary t) => t.id), <String>[
      '21',
      '22',
    ], reason: '保持 personal-top 服务端展示顺序，不按任务字段重排');
    expect(related.first.status.label, '进行中');
    expect(related.first.dueAt, DateTime.utc(2026, 10, 8));
    expect(related.last.status.label, '已关闭');

    final List<HomeJournalSummary> journals = await repository
        .loadRecentJournals();
    expect(journals.single.id, '31');
    expect(journals.single.text, '今天的原文');
    expect(journals.single.businessDate, DateTime.utc(2026, 10, 17));

    expect(harness.requests.length, 4);
    for (final http.Request request in harness.requests) {
      expect(request.headers['Authorization'], 'Bearer test-token');
    }
    final http.Request journal = harness.requests.firstWhere(
      (http.Request r) => r.url.path == '/api/journals',
    );
    expect(journal.url.queryParameters['creatorId'], '42');
    expect(journal.url.queryParameters['start'], '2026-10-17');
    expect(journal.url.queryParameters['end'], '2026-10-17');
    expect(journal.url.queryParameters['page'], '0');
    expect(journal.url.queryParameters['size'], '1');
    final http.Request upcomingRequest = harness.requests.firstWhere(
      (http.Request r) => r.url.path == '/api/tasks/assigned/upcoming-home',
    );
    expect(upcomingRequest.method, 'GET');
    final http.Request personalTopRequest = harness.requests.firstWhere(
      (http.Request r) => r.url.path == '/api/tasks/assigned/personal-top',
    );
    expect(personalTopRequest.method, 'GET');
    expect(
      harness.requests.any(
        (http.Request r) => r.url.path == '/api/tasks/assigned/home',
      ),
      isFalse,
      reason: '左下读取保存的手选名单，不再读取系统自动前十条',
    );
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

class _FixedClock extends FieldHomeClock {
  const _FixedClock(this._now);

  final DateTime _now;

  @override
  DateTime now() => _now;
}
