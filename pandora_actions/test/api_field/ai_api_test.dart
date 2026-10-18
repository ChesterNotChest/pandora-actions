import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:pandora_actions/core/ui/task_status.dart';
import 'package:pandora_actions/field/features/ai/ai_month.dart';
import 'package:pandora_actions/field/features/ai/ai_objective_stats.dart';
import 'package:pandora_actions/field/features/ai/api/ai_analysis_api_repository.dart';

import 'support.dart';

void main() {
  test('AI 报告状态/旧报告/最近失败与任务日志客观数据均来自真实响应', () async {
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
          'generatedAt': '2026-10-17T20:00:00',
          'lastAttempt': <String, Object?>{
            'outcome': 'FAILED',
            'reason': '模型超时',
            'at': '2026-10-18T09:00:00',
          },
        });
      }
      if (request.url.path == '/api/tasks') {
        expect(request.url.queryParameters['page'], '0');
        expect(request.url.queryParameters['size'], '100');
        return jsonResponse(<String, Object?>{
          'items': <Object?>[
            <String, Object?>{
              'id': 1,
              'name': '进行中任务',
              'status': 'IN_PROGRESS',
              'startTime': '2026-10-01T00:00:00',
              'endTime': '2026-10-30T00:00:00',
            },
            <String, Object?>{
              'id': 2,
              'name': '关闭任务',
              'status': 'CLOSED',
              'startTime': '2026-10-01T00:00:00',
              'endTime': '2026-10-05T00:00:00',
            },
          ],
          'page': 0,
          'size': 100,
          'total': 2,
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
    expect(snapshot.generationFailure?.code, 'FAILED');
    expect(snapshot.generationFailure?.message, '模型超时');
    expect(snapshot.tasks.length, 2);
    expect(snapshot.journals.single.date, const AiDay(2026, 10, 18));

    final AiObjectiveData objective = computeAiObjectiveData(
      tasks: snapshot.tasks,
      journals: snapshot.journals,
      now: DateTime.utc(2026, 10, 18, 1),
    );
    expect(objective.task.completionPercent, 50);
    expect(objective.task.closed, 1);
    expect(objective.task.ongoing, 1);
    expect(objective.task.countOf(TaskStatus.ongoing), 1);

    expect(
      harness.requests.every(
        (r) => r.headers['Authorization'] == 'Bearer test-token',
      ),
      isTrue,
    );
  });
}
