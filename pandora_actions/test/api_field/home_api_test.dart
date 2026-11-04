import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:pandora_actions/core/time/business_time.dart';
import 'package:pandora_actions/field/features/home/api/home_api_repository.dart';
import 'package:pandora_actions/field/features/home/home_models.dart';
import 'package:pandora_actions/field/features/home/home_repository.dart';

import 'support.dart';

void main() {
  test('公司目标与公司重要事项使用真实路径和 Bearer 头读取', () async {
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
              <String, Object?>{
                'id': 12,
                'content': '已归档目标',
                'creatorId': 7,
                'editedAt': '2026-10-02T02:00:00.000Z',
                'state': 'ARCHIVED',
              },
            ],
          });
        case '/api/tasks/assigned/upcoming-home':
          return jsonResponse(<Object?>[
            <String, Object?>{
              'id': 51,
              'name': '今天到期的进行中任务',
              'status': 'IN_PROGRESS',
              'source': 'COMPANY',
              'creatorId': 7,
              'startTime': '2026-09-30T16:00:00.000Z',
              'endTime': '2026-10-17T10:00:00.000Z',
              'tags': <Object?>[
                <String, Object?>{
                  'tagId': 1,
                  'content': '研发',
                  'colorTagHex': '#FFDAA1',
                },
              ],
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
      }
      return errorResponse(404, code: 'NOT_FOUND', message: 'unexpected');
    });
    final api = await harness.build();
    addTearDown(harness.dispose);
    final HomeApiRepository repository = HomeApiRepository(
      api,
      time: const BusinessTime(Duration(hours: 8)),
    );

    final List<HomeGoalSummary> goals = await repository.loadCompanyGoals();
    expect(goals.map((HomeGoalSummary goal) => goal.id), <String>['11', '12']);
    expect(goals.first.text, '成为更好的团队');
    expect(goals.first.state, HomeGoalState.ongoing);
    expect(goals.last.state, HomeGoalState.archived);

    final List<HomeTaskSummary> tasks = await repository.loadCompanyTopTasks();
    expect(tasks.map((HomeTaskSummary task) => task.id), <String>['51', '52']);
    expect(tasks.first.status.label, '进行中');
    expect(tasks.first.dueAt, DateTime.utc(2026, 10, 17));
    expect(tasks.first.tagColorHex, '#FFDAA1');

    expect(harness.requests.length, 2);
    expect(
      harness.requests.every(
        (http.Request request) =>
            request.headers['Authorization'] == 'Bearer test-token',
      ),
      isTrue,
    );
    expect(
      harness.requests.map((http.Request request) => request.url.path).toList(),
      <String>['/api/goals/home', '/api/tasks/assigned/upcoming-home'],
      reason: '客户端固定只请求这两个端点，不扫描任务全量',
    );
    for (final http.Request request in harness.requests) {
      expect(
        request.url.queryParameters,
        isEmpty,
        reason: '这两个固定端点不附分页、大小或筛选查询参数',
      );
      expect(
        request.url.queryParametersAll,
        isEmpty,
        reason: '完整 queryParametersAll 为空，避免重复参数绕过分页检查',
      );
      for (final String forbidden in <String>[
        'page',
        'size',
        'limit',
        'offset',
      ]) {
        expect(
          request.url.queryParameters.containsKey(forbidden),
          isFalse,
          reason: '不附 $forbidden 分页参数',
        );
      }
    }
    expect(harness.requests[0].url.path, '/api/goals/home');
    expect(harness.requests[1].url.path, '/api/tasks/assigned/upcoming-home');
    expect(harness.requests[1].method, 'GET');
    expect(
      harness.requests.any(
        (http.Request request) =>
            request.url.path == '/api/tasks/assigned/personal-top',
      ),
      isFalse,
    );
    expect(
      harness.requests.any(
        (http.Request request) => request.url.path == '/api/journals',
      ),
      isFalse,
    );
  });

  test('权限失败映射为权限错误，不返回空结果', () async {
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
          (FieldHomeFailure failure) => failure.kind,
          'kind',
          HomeFailureKind.denied,
        ),
      ),
    );
    await expectLater(
      repository.loadCompanyTopTasks(),
      throwsA(
        isA<FieldHomeFailure>().having(
          (FieldHomeFailure failure) => failure.kind,
          'kind',
          HomeFailureKind.denied,
        ),
      ),
    );
  });
}
