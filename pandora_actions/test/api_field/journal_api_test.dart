import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:pandora_actions/core/ui/task_status.dart';
import 'package:pandora_actions/field/features/journal/api/journal_api_repository.dart';
import 'package:pandora_actions/field/features/journal/api/journal_content_codec.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_draft.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_entry.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_failure.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_task_ref.dart';

import 'support.dart';

DateTime fixedClock() => DateTime.utc(2026, 10, 18, 1);

void main() {
  test('journal 当天解码/历史 0 基分页/引用候选走真实路径与凭据', () async {
    const JournalDraft todayDraft = JournalDraft(
      workedText: '今天工作',
      planText: '明天计划',
      references: <JournalTaskRef>[
        JournalTaskRef(taskId: '9', title: '候选任务', status: TaskStatus.closed),
      ],
    );
    final String todayContent = JournalContentCodec.encode(todayDraft);
    final FieldApiTestHarness harness = FieldApiTestHarness((
      http.Request request,
    ) async {
      if (request.url.path == '/api/journals' &&
          request.url.queryParameters['page'] == '0') {
        expect(request.url.queryParameters['creatorId'], '42');
        expect(request.url.queryParameters['start'], '2026-10-18');
        expect(request.url.queryParameters['end'], '2026-10-18');
        expect(request.url.queryParameters['size'], '1');
        return jsonResponse(<String, Object?>{
          'items': <Object?>[
            <String, Object?>{
              'id': 100,
              'content': todayContent,
              'creatorId': 42,
              'date': '2026-10-18',
            },
          ],
          'page': 0,
          'size': 1,
          'total': 1,
          'last': true,
        });
      }
      if (request.url.path == '/api/journals') {
        expect(request.url.queryParameters['page'], '1');
        expect(request.url.queryParameters['size'], '20');
        expect(request.url.queryParameters['start'], '1000-01-01');
        expect(request.url.queryParameters['end'], '2026-10-18');
        return jsonResponse(<String, Object?>{
          'items': <Object?>[
            <String, Object?>{
              'id': 90,
              'content': '普通旧原文',
              'creatorId': 42,
              'date': '2026-09-01',
            },
          ],
          'page': 1,
          'size': 20,
          'total': 21,
          'last': false,
        });
      }
      if (request.url.path == '/api/tasks/assigned/candidates') {
        expect(request.url.queryParameters['page'], '0');
        expect(request.url.queryParameters['size'], '20');
        return jsonResponse(<String, Object?>{
          'items': <Object?>[
            <String, Object?>{
              'id': 9,
              'name': '候选任务',
              'status': 'CLOSED',
              'startTime': '2026-10-01T00:00:00',
              'endTime': '2026-10-02T00:00:00',
            },
          ],
          'page': 0,
          'size': 20,
          'total': 1,
          'last': true,
        });
      }
      return errorResponse(404, code: 'NOT_FOUND', message: 'unexpected');
    });
    final api = await harness.build();
    addTearDown(harness.dispose);
    final JournalApiRepository repository = JournalApiRepository(
      api,
      clock: fixedClock,
    );

    final JournalEntry? today = await repository.loadTodayJournal();
    expect(today?.id, '100');
    expect(today?.workedText, '今天工作');
    expect(today?.planText, '明天计划');
    expect(today?.references.single.taskId, '9');

    final page = await repository.listJournalHistory(offset: 20, limit: 20);
    expect(page.items.single.id, '90');
    expect(page.hasMore, isTrue);
    expect(page.total, 21);
    expect(page.items.single.preview, '普通旧原文');

    final candidates = await repository.listReferenceableTasks(
      offset: 0,
      limit: 20,
    );
    expect(candidates.items.single.taskId, '9');
    expect(candidates.items.single.status, TaskStatus.closed);

    for (final http.Request request in harness.requests) {
      expect(request.headers['Authorization'], 'Bearer test-token');
    }
  });

  test('journal 保存把两段与引用写入 content；报告失败按 data.saved 识别为部分成功', () async {
    const JournalDraft draft = JournalDraft(
      workedText: ' 完成接口  ',
      planText: '\n明天补测试\n',
      references: <JournalTaskRef>[JournalTaskRef(taskId: '9', title: '候选任务')],
    );
    final FieldApiTestHarness harness = FieldApiTestHarness((
      http.Request request,
    ) async {
      expect(request.method, 'PUT');
      expect(request.url.path, '/api/journals/daily');
      final Map<String, dynamic> body =
          jsonDecode(request.body) as Map<String, dynamic>;
      expect(body['creatorId'], 42);
      expect(body['date'], '2026-10-18');
      final JournalDraft sent = JournalContentCodec.decode(
        body['content'] as String,
      );
      expect(sent.workedText, draft.workedText);
      expect(sent.planText, draft.planText);
      expect(sent.references.single.taskId, '9');

      return jsonResponse(
        <String, Object?>{
          'saved': true,
          'journal': <String, Object?>{
            'id': 101,
            'content': body['content'],
            'creatorId': 42,
            'date': '2026-10-18',
          },
          'generation': <String, Object?>{
            'success': false,
            'status': 502,
            'code': 'AI_UPSTREAM_FAILED',
            'report': null,
          },
        },
        status: 502,
        success: false,
        errorCode: 'AI_UPSTREAM_FAILED',
        errorMessage: '报告生成失败',
      );
    });
    final api = await harness.build();
    addTearDown(harness.dispose);
    final JournalApiRepository repository = JournalApiRepository(
      api,
      clock: fixedClock,
    );

    final result = await repository.saveTodayJournal(draft);
    expect(result.entry.id, '101');
    expect(result.entry.workedText, draft.workedText);
    expect(result.entry.planText, draft.planText);
    expect(result.entry.references.single.taskId, '9');
    expect(result.reportFailed, isTrue);
    expect(result.reportMessage, contains('报告生成失败'));
    expect(
      harness.requests.single.headers['Authorization'],
      'Bearer test-token',
    );
  });

  test('journal 保存原文未落库时按服务端失败码抛出，不凭相同正文猜成功', () async {
    final FieldApiTestHarness harness = FieldApiTestHarness(
      (http.Request request) async =>
          errorResponse(409, code: 'STATE_CONFLICT', message: '只能修改当天日志'),
    );
    final api = await harness.build();
    addTearDown(harness.dispose);
    final JournalApiRepository repository = JournalApiRepository(
      api,
      clock: fixedClock,
    );

    await expectLater(
      repository.saveTodayJournal(const JournalDraft(workedText: '内容')),
      throwsA(
        isA<JournalFailure>().having(
          (JournalFailure f) => f.kind,
          'kind',
          JournalFailureKind.dayChanged,
        ),
      ),
    );
    expect(harness.requests.length, 1);
  });

  test('journal 403 映射为权限失败', () async {
    final FieldApiTestHarness harness = FieldApiTestHarness(
      (http.Request request) async =>
          errorResponse(403, code: 'FORBIDDEN', message: '无权查看日志'),
    );
    final api = await harness.build();
    addTearDown(harness.dispose);
    final JournalApiRepository repository = JournalApiRepository(
      api,
      clock: fixedClock,
    );

    await expectLater(
      repository.loadTodayJournal(),
      throwsA(
        isA<JournalFailure>().having(
          (JournalFailure f) => f.kind,
          'kind',
          JournalFailureKind.permissionDenied,
        ),
      ),
    );
  });
}
