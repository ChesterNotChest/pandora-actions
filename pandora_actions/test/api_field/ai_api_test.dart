import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/ui/task_status.dart';
import 'package:pandora_actions/field/features/ai/ai_analysis_models.dart';
import 'package:pandora_actions/field/features/ai/ai_month.dart';
import 'package:pandora_actions/field/features/ai/ai_objective_stats.dart';
import 'package:pandora_actions/field/features/ai/api/ai_analysis_api_repository.dart';

import 'support.dart';

void main() {
  test('AI 报告/任务/日志客观数据均来自真实响应，任务只读本人关联候选', () async {
    final FieldApiTestHarness harness = FieldApiTestHarness((
      http.Request request,
    ) async {
      if (request.url.path == '/api/ai/reports') {
        expect(request.url.queryParameters['date'], '2026-10-18');
        expect(request.url.queryParameters.containsKey('holderId'), isFalse);
        return jsonResponse(<String, Object?>{
          'holderId': 42,
          'reportDate': '2026-10-17',
          'status': 'AVAILABLE',
          'report': <String, Object?>{
            'portrait': '- 画像要点',
            'recentAdvice': '- 近期建议',
            'careerAdvice': '- 职业建议',
          },
          'generatedAt': '2026-10-17T12:00:00.000Z',
          'canRetry': true,
          'lastAttempt': <String, Object?>{
            'outcome': 'FAILED',
            'reason': '模型超时',
            'at': '2026-10-18T01:00:00.000Z',
          },
        });
      }
      if (request.url.path == '/api/tasks/assigned/candidates') {
        // 只读本人有效关联候选；不按「当前用户可见任务」取全集，也不自报用户标识。
        expect(request.url.queryParameters['page'], '0');
        expect(request.url.queryParameters['size'], '100');
        expect(request.url.queryParameters.containsKey('creatorId'), isFalse);
        expect(request.url.queryParameters.containsKey('userId'), isFalse);
        expect(request.url.queryParameters.containsKey('month'), isFalse);
        return jsonResponse(<String, Object?>{
          'items': <Object?>[
            <String, Object?>{
              'id': 1,
              'name': '九月关闭任务',
              'status': 'CLOSED',
              'startTime': '2026-08-31T16:00:00.000Z',
              'endTime': '2026-09-02T16:00:00.000Z',
            },
            // 同一任务与本人的重复关联条目：客户端按任务 id 去重。
            <String, Object?>{
              'id': 1,
              'name': '九月关闭任务',
              'status': 'CLOSED',
              'startTime': '2026-08-31T16:00:00.000Z',
              'endTime': '2026-09-02T16:00:00.000Z',
            },
            <String, Object?>{
              'id': 2,
              'name': '九月进行中任务',
              'status': 'IN_PROGRESS',
              'startTime': '2026-08-31T16:00:00.000Z',
              'endTime': '2026-09-19T16:00:00.000Z',
            },
            <String, Object?>{
              'id': 3,
              'name': '九月待审核任务',
              'status': 'PENDING_REVIEW',
              'startTime': '2026-08-31T16:00:00.000Z',
              'endTime': '2026-09-20T16:00:00.000Z',
            },
          ],
          'page': 0,
          'size': 100,
          'total': 4,
          'last': true,
        });
      }
      if (request.url.path == '/api/journals') {
        expect(request.url.queryParameters['creatorId'], '42');
        expect(request.url.queryParameters['start'], '2026-10-01');
        expect(request.url.queryParameters['end'], '2026-10-18');
        return jsonResponse(<String, Object?>{
          'items': <Object?>[
            <String, Object?>{
              'id': 31,
              'content': '日志',
              'creatorId': 42,
              'date': '2026-10-18',
            },
          ],
          'page': 0,
          'size': 100,
          'total': 1,
          'last': true,
        });
      }
      return errorResponse(404, code: 'NOT_FOUND', message: 'unexpected');
    });
    final api = await harness.build();
    addTearDown(harness.dispose);
    final AiAnalysisApiRepository repository = AiAnalysisApiRepository(api);

    final snapshot = await repository.load(now: DateTime.utc(2026, 10, 18, 1));
    expect(snapshot.report?.reportDate, const AiDay(2026, 10, 17));
    expect(snapshot.report?.portrait, '- 画像要点');
    expect(snapshot.generationState, AiGenerationState.failed);
    expect(snapshot.canRetry, isTrue);
    expect(snapshot.generationFailure?.code, 'FAILED');
    expect(snapshot.generationFailure?.message, '模型超时');
    expect(snapshot.tasks.length, 3, reason: '重复关联条目按任务 id 去重');
    expect(snapshot.tasks.map((task) => task.id).toSet(), <String>{
      '1',
      '2',
      '3',
    });
    expect(snapshot.journals.single.date, const AiDay(2026, 10, 18));

    // 任务统计按所选月份（九月）在前端归属；日志仍按当前月（十月）。
    final AiObjectiveData objective = computeAiObjectiveData(
      tasks: snapshot.tasks,
      journals: snapshot.journals,
      now: DateTime.utc(2026, 10, 18, 1),
      taskMonth: const AiMonth(2026, 9),
    );
    expect(objective.task.month, const AiMonth(2026, 9));
    expect(objective.task.completionPercent, 50);
    expect(objective.task.closed, 1);
    expect(objective.task.ongoing, 1);
    expect(objective.task.countOf(TaskStatus.ongoing), 1);
    expect(objective.journal.month, const AiMonth(2026, 10));
    expect(objective.journal.recordedDaysInMonth, 1);

    // 不再读取全量可见任务；避免高层职位把可见他人任务计入本人统计。
    expect(
      harness.requests.where((request) => request.url.path == '/api/tasks'),
      isEmpty,
    );
    expect(
      harness.requests.where(
        (request) => request.url.path == '/api/tasks/assigned/candidates',
      ),
      hasLength(1),
    );
    expect(
      harness.requests.every(
        (r) => r.headers['Authorization'] == 'Bearer test-token',
      ),
      isTrue,
    );
  });

  test('跨午夜落库仍按 reportDate 归属：19 日报告不因 20 日落库改期', () async {
    final FieldApiTestHarness harness = FieldApiTestHarness((
      http.Request request,
    ) async {
      if (request.url.path == '/api/ai/reports') {
        return jsonResponse(<String, Object?>{
          'holderId': 42,
          'reportDate': '2026-10-19',
          // 报告归属 19 日，但成功落库已过午夜到 20 日凌晨。
          'generatedAt': '2026-10-19T16:30:00.000Z',
          'status': 'AVAILABLE',
          'report': <String, Object?>{
            'portrait': '- 跨午夜画像',
            'recentAdvice': '- 跨午夜建议',
            'careerAdvice': '- 跨午夜规划',
          },
          'lastAttempt': <String, Object?>{
            'outcome': 'IN_PROGRESS',
            'reason': null,
            'at': '2026-10-19T17:00:00.000Z',
          },
        });
      }
      if (request.url.path == '/api/tasks/assigned/candidates') {
        return jsonResponse(<String, Object?>{
          'items': <Object?>[],
          'page': 0,
          'size': 100,
          'total': 0,
          'last': true,
        });
      }
      if (request.url.path == '/api/journals') {
        return jsonResponse(<String, Object?>{
          'items': <Object?>[],
          'page': 0,
          'size': 100,
          'total': 0,
          'last': true,
        });
      }
      return errorResponse(404, code: 'NOT_FOUND', message: 'unexpected');
    });
    final api = await harness.build();
    addTearDown(harness.dispose);
    final AiAnalysisApiRepository repository = AiAnalysisApiRepository(api);

    final snapshot = await repository.load(now: DateTime.utc(2026, 10, 20, 1));

    expect(snapshot.generationState, AiGenerationState.inProgress);
    expect(snapshot.generationFailure, isNull);
    expect(snapshot.report?.reportDate, const AiDay(2026, 10, 19));
    expect(snapshot.report?.portrait, '- 跨午夜画像');
  });

  test('ABSENT 不构造报告，不把查询日期说成生成事实', () async {
    final FieldApiTestHarness harness = FieldApiTestHarness((
      http.Request request,
    ) async {
      if (request.url.path == '/api/ai/reports') {
        return jsonResponse(<String, Object?>{
          'holderId': 42,
          'reportDate': '2026-10-20',
          'generatedAt': null,
          'canRetry': false,
          'status': 'ABSENT',
          'report': null,
          'lastAttempt': null,
        });
      }
      if (request.url.path == '/api/tasks/assigned/candidates' ||
          request.url.path == '/api/journals') {
        return jsonResponse(<String, Object?>{
          'items': <Object?>[],
          'page': 0,
          'size': 100,
          'total': 0,
          'last': true,
        });
      }
      return errorResponse(404, code: 'NOT_FOUND', message: 'unexpected');
    });
    final api = await harness.build();
    addTearDown(harness.dispose);
    final AiAnalysisApiRepository repository = AiAnalysisApiRepository(api);

    final snapshot = await repository.load(now: DateTime.utc(2026, 10, 20, 1));

    expect(snapshot.report, isNull);
    expect(snapshot.generationState, AiGenerationState.absent);
    expect(snapshot.generationFailure, isNull);
    expect(snapshot.canRetry, isFalse);
  });

  test('重试使用真实 POST：无 body/holder/date，IN_PROGRESS 不冒充成功', () async {
    final FieldApiTestHarness harness = FieldApiTestHarness((
      http.Request request,
    ) async {
      expect(request.method, 'POST');
      expect(request.url.path, '/api/ai/reports/retry');
      expect(request.url.queryParameters, isEmpty);
      expect(request.body, isEmpty);
      expect(request.headers['Authorization'], 'Bearer test-token');
      return jsonResponse(<String, Object?>{
        'holderId': 42,
        'reportDate': '2026-10-18',
        'generatedAt': '2026-10-17T12:00:00.000Z',
        'canRetry': false,
        'status': 'AVAILABLE',
        'report': <String, Object?>{
          'portrait': '- 旧画像',
          'recentAdvice': '- 旧建议',
          'careerAdvice': '- 旧规划',
        },
        'lastAttempt': <String, Object?>{
          'outcome': 'IN_PROGRESS',
          'reason': null,
          'at': '2026-10-18T01:00:00.000Z',
        },
      });
    });
    final api = await harness.build();
    addTearDown(harness.dispose);
    final AiAnalysisApiRepository repository = AiAnalysisApiRepository(api);

    final AiRetryResult result = await repository.retry(
      now: DateTime.utc(2026, 10, 18, 1),
    );

    expect(result.generationState, AiGenerationState.inProgress);
    expect(result.generationFailure, isNull);
    expect(result.canRetry, isFalse);
    expect(result.report?.portrait, '- 旧画像');
    expect(harness.requests, hasLength(1), reason: '不额外发起生成/轮询请求');
  });

  test('重试 409 保留 conflict 类别，供 controller 刷新资格', () async {
    final FieldApiTestHarness harness = FieldApiTestHarness(
      (http.Request request) async =>
          errorResponse(409, code: 'STATE_CONFLICT', message: '当前没有可重试的失败生成'),
    );
    final api = await harness.build();
    addTearDown(harness.dispose);
    final AiAnalysisApiRepository repository = AiAnalysisApiRepository(api);

    await expectLater(
      repository.retry(now: DateTime.utc(2026, 10, 18, 1)),
      throwsA(
        isA<AppFailure>().having(
          (AppFailure failure) => failure.kind,
          'kind',
          FailureKind.conflict,
        ),
      ),
    );
    expect(harness.requests, hasLength(1));
  });
}
