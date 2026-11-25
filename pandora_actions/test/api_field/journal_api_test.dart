import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:pandora_actions/core/ui/task_status.dart';
import 'package:pandora_actions/field/features/journal/api/journal_api_repository.dart';
import 'package:pandora_actions/field/features/journal/api/journal_content_codec.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_draft.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_entry.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_failure.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_repository.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_task_ref.dart';

import 'support.dart';

DateTime fixedClock() => DateTime.utc(2026, 10, 18, 1);

void main() {
  test('已有日志缺少创建时刻时报错而非按今天放行', () async {
    final harness = FieldApiTestHarness(
      (request) async => jsonResponse({
        'items': [
          {
            'id': 100,
            'creatorId': 42,
            'date': '2026-10-18',
            'content': '不能推定编辑资格',
          },
        ],
        'last': true,
      }),
    );
    final api = await harness.build();
    addTearDown(harness.dispose);
    await expectLater(
      JournalApiRepository(api, clock: fixedClock).loadTodayJournal(),
      throwsA(isA<JournalFailure>()),
    );
    expect(harness.requests, hasLength(1), reason: '不追加查询或兼容请求');
  });

  test('月历请求只限本人及该月，返回可用于摘要的原文', () async {
    final harness = FieldApiTestHarness((request) async {
      expect(request.url.path, '/api/journals');
      expect(request.url.queryParameters, containsPair('creatorId', '42'));
      expect(request.url.queryParameters, containsPair('start', '2026-02-01'));
      expect(request.url.queryParameters, containsPair('end', '2026-02-28'));
      expect(request.url.queryParameters, containsPair('size', '100'));
      return jsonResponse({
        'items': [
          {
            'id': 7,
            'creatorId': 42,
            'createdAt': '2026-10-18T00:00:00.000Z',
            'date': '2026-02-28',
            'content': '月末日志正文',
          },
        ],
        'last': true,
        'total': 1,
      });
    });
    final api = await harness.build();
    addTearDown(harness.dispose);
    final rows = await JournalApiRepository(
      api,
      clock: fixedClock,
    ).loadJournalMonth(DateTime.utc(2026, 2));
    expect(rows.single.preview, '月末日志正文');
    expect(rows.single.businessDate, DateTime.utc(2026, 2, 28));
  });
  test('月历响应未结束分页或读取失败不能冒充空日志', () async {
    final harness = FieldApiTestHarness(
      (request) async => jsonResponse({'items': [], 'last': false}),
    );
    final api = await harness.build();
    addTearDown(harness.dispose);
    await expectLater(
      JournalApiRepository(
        api,
        clock: fixedClock,
      ).loadJournalMonth(DateTime.utc(2026, 10)),
      throwsA(isA<JournalFailure>()),
    );
  });

  test('下级日志人员和日期筛选使用服务端参数而非当前页过滤', () async {
    final harness = FieldApiTestHarness((request) async {
      expect(request.url.path, '/api/journals/subordinates');
      expect(request.url.queryParameters['creatorKeyword'], '张三');
      expect(request.url.queryParameters['start'], '2026-10-01');
      expect(request.url.queryParameters['end'], '2026-10-23');
      expect(request.url.queryParameters['page'], '1');
      return jsonResponse({'items': [], 'total': 0, 'last': true});
    });
    final api = await harness.build();
    addTearDown(harness.dispose);
    await JournalApiRepository(api, clock: fixedClock).listSubordinateJournals(
      offset: 20,
      limit: 20,
      creatorKeyword: '张三',
      start: DateTime(2026, 10, 1),
      end: DateTime(2026, 10, 23),
    );
  });

  test('补写按指定日期读取和保存，不替换成今天', () async {
    final date = DateTime.utc(2026, 10, 16);
    final harness = FieldApiTestHarness((request) async {
      if (request.method == 'GET') {
        expect(request.url.queryParameters['start'], '2026-10-16');
        expect(request.url.queryParameters['end'], '2026-10-16');
        return jsonResponse({
          'items': [],
          'last': true,
          'total': 0,
          'page': 0,
          'size': 1,
        });
      }
      expect(request.url.path, '/api/journals/daily');
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      expect(body['date'], '2026-10-16');
      expect(body['creatorId'], 42);
      return jsonResponse({
        'saved': true,
        'journal': {
          'id': 91,
          'creatorId': 42,
          'createdAt': '2026-10-18T00:00:00.000Z',
          'date': body['date'],
          'content': body['content'],
        },
        'generation': {'accepted': true, 'state': 'IN_PROGRESS'},
      });
    });
    final api = await harness.build();
    addTearDown(harness.dispose);
    final repo = JournalApiRepository(api, clock: fixedClock);
    expect(await repo.loadJournalForDate(date), isNull);
    final result = await repo.saveJournalForDate(
      date,
      const JournalDraft(body: '补写'),
    );
    expect(result.entry.businessDate, date);
  });

  test('近三天改写按原 id 提交并保留报告失败的已保存结果', () async {
    const draft = JournalDraft(body: '昨天修订');
    final harness = FieldApiTestHarness((request) async {
      expect(request.method, 'PUT');
      expect(request.url.path, '/api/journals/90');
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      expect(body.keys.toList(), ['content']);
      expect(
        JournalContentCodec.decode(body['content'] as String).body,
        '昨天修订',
      );
      return http.Response(
        jsonEncode({
          'success': true,
          'error': {'code': 'AI_UPSTREAM_FAILED', 'message': '报告失败'},
          'data': {
            'saved': true,
            'journal': {
              'id': 90,
              'creatorId': 42,
              'createdAt': '2026-10-18T00:00:00.000Z',
              'date': '2026-10-17',
              'content': body['content'],
            },
            'generation': {
              'accepted': false,
              'state': 'FAILED',
              'code': 'AI_UPSTREAM_FAILED',
              'message': '报告失败',
            },
          },
        }),
        200,
        headers: {'content-type': 'application/json'},
      );
    });
    final api = await harness.build();
    addTearDown(harness.dispose);
    final repo = JournalApiRepository(api, clock: fixedClock);
    final saved = await repo.rewriteJournal('90', draft);
    expect(saved.entry.id, '90');
    expect(saved.entry.businessDate, DateTime.utc(2026, 10, 17));
    expect(saved.entry.isOwn, isTrue);
    expect(saved.reportFailed, isTrue);
  });

  test('journal 当天解码/历史 0 基分页/引用候选走真实路径与凭据', () async {
    const JournalDraft todayDraft = JournalDraft(
      body: '今天工作\n\n明天计划',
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
              'createdAt': '2026-10-18T00:00:00.000Z',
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
              'createdAt': '2026-10-18T00:00:00.000Z',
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
              'startTime': '2026-09-30T16:00:00.000Z',
              'endTime': '2026-10-01T16:00:00.000Z',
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
    expect(today?.body, '今天工作\n\n明天计划');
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
    expect(candidates.items.single.startDate, DateTime.utc(2026, 10, 1));
    expect(candidates.items.single.endDate, DateTime.utc(2026, 10, 2));

    for (final http.Request request in harness.requests) {
      expect(request.headers['Authorization'], 'Bearer test-token');
    }
  });

  test(
    'journal 保存 200/saved=true：accepted/IN_PROGRESS 映射为生成中，不冒充已生成',
    () async {
      const JournalDraft draft = JournalDraft(
        body: ' 完成接口  \n明天补测试\n',
        references: <JournalTaskRef>[
          JournalTaskRef(taskId: '9', title: '候选任务'),
        ],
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
        expect(sent.body, draft.body);
        expect(sent.references.single.taskId, '9');

        return jsonResponse(<String, Object?>{
          'saved': true,
          'journal': <String, Object?>{
            'id': 101,
            'content': body['content'],
            'creatorId': 42,
            'createdAt': '2026-10-18T00:00:00.000Z',
            'date': '2026-10-18',
          },
          'generation': <String, Object?>{
            'accepted': true,
            'state': 'IN_PROGRESS',
            'code': null,
            'report': null,
          },
        });
      });
      final api = await harness.build();
      addTearDown(harness.dispose);
      final JournalApiRepository repository = JournalApiRepository(
        api,
        clock: fixedClock,
      );

      final result = await repository.saveTodayJournal(draft);
      expect(result.entry.id, '101');
      expect(result.entry.body, draft.body);
      expect(result.entry.references.single.taskId, '9');
      expect(result.reportState, JournalReportState.generating);
      expect(result.reportGenerating, isTrue);
      expect(result.reportFailed, isFalse);
      expect(result.reportMessage, contains('正在生成'));
      expect(
        harness.requests.single.headers['Authorization'],
        'Bearer test-token',
      );
    },
  );

  test(
    'journal 保存 200/saved=true：accepted=false/FAILED 只报生成未开始，不报原文保存失败',
    () async {
      final FieldApiTestHarness harness = FieldApiTestHarness((
        http.Request request,
      ) async {
        final Map<String, dynamic> body =
            jsonDecode(request.body) as Map<String, dynamic>;
        return jsonResponse(<String, Object?>{
          'saved': true,
          'journal': <String, Object?>{
            'id': 102,
            'content': body['content'],
            'creatorId': 42,
            'createdAt': '2026-10-18T00:00:00.000Z',
            'date': '2026-10-18',
          },
          'generation': <String, Object?>{
            'accepted': false,
            'state': 'FAILED',
            'code': 'INTERNAL_ERROR',
            'report': null,
          },
        });
      });
      final api = await harness.build();
      addTearDown(harness.dispose);
      final JournalApiRepository repository = JournalApiRepository(
        api,
        clock: fixedClock,
      );

      final result = await repository.saveTodayJournal(
        const JournalDraft(body: '原文仍然保存'),
      );

      expect(result.entry.body, '原文仍然保存');
      expect(result.reportState, JournalReportState.failed);
      expect(result.reportFailed, isTrue);
      expect(result.reportMessage, contains('日志原文已保存'));
      expect(result.reportMessage, contains('生成未开始'));
    },
  );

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
      repository.saveTodayJournal(const JournalDraft(body: '内容')),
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

  test('journal 下级日志：走 /api/journals/subordinates，映射姓名、职位与摘要', () async {
    final FieldApiTestHarness harness = FieldApiTestHarness((
      http.Request request,
    ) async {
      expect(request.url.path, '/api/journals/subordinates');
      expect(request.url.queryParameters['page'], '1');
      expect(request.url.queryParameters['size'], '20');
      // 不带 creatorId：范围由服务端按日志查看准则判定。
      expect(request.url.queryParameters.containsKey('creatorId'), isFalse);
      return jsonResponse(<String, Object?>{
        'items': <Object?>[
          <String, Object?>{
            'id': 88,
            'content': '下属原文',
            'creatorId': 12,
            'creatorName': '张三',
            'tags': [
              {'tagId': 9, 'content': '跟进', 'colorTagHex': '#112233'},
            ],
            'positionName': '员工',
            'date': '2026-10-17',
          },
          <String, Object?>{
            'id': 87,
            'content': '',
            'creatorId': 13,
            'creatorName': '李四',
            'positionName': '',
            'date': '2026-10-16',
          },
        ],
        'page': 1,
        'size': 20,
        'total': 22,
        'last': false,
      });
    });
    final api = await harness.build();
    addTearDown(harness.dispose);
    final JournalApiRepository repository = JournalApiRepository(
      api,
      clock: fixedClock,
    );

    final page = await repository.listSubordinateJournals(
      offset: 20,
      limit: 20,
    );

    expect(page.total, 22);
    expect(page.hasMore, isTrue);
    expect(page.items.first.id, '88');
    expect(page.items.first.creatorName, '张三');
    expect(page.items.first.authorLabel, '张三 · 员工');
    expect(page.items.first.preview, '下属原文');
    expect(page.items.first.businessDate, DateTime.utc(2026, 10, 17));
    // 职位缺失时只显示姓名，不补占位符。
    expect(page.items.last.authorLabel, '李四');
    expect(
      harness.requests.first.headers['Authorization'],
      'Bearer test-token',
    );
    expect(page.items.first.tags.single.id, 9);
    expect(page.items.first.tags.single.content, '跟进');
    expect(page.items.first.tags.single.hex, '#112233');
    expect(page.items.last.tags, isEmpty);
    expect(harness.requests, hasLength(1));
  });

  test('targetMonthUsesCreatorIdAndPropagates403', () async {
    final harness = FieldApiTestHarness((request) async {
      expect(request.url.path, '/api/journals');
      expect(request.url.queryParameters['creatorId'], '77');
      expect(request.url.queryParameters['start'], '2026-10-01');
      expect(request.url.queryParameters['end'], '2026-10-31');
      expect(request.url.queryParameters['page'], '0');
      expect(request.url.queryParameters['size'], '100');
      return jsonResponse(<String, Object?>{
        'items': <Object?>[
          <String, Object?>{
            'id': 501,
            'creatorId': 77,
            'createdAt': '2026-10-18T00:00:00.000Z',
            'date': '2026-10-22',
            'content': '目标人员日志',
          },
        ],
        'page': 0,
        'size': 100,
        'total': 1,
        'last': true,
      });
    });
    final api = await harness.build();
    addTearDown(harness.dispose);
    final JournalApiRepository repository = JournalApiRepository(
      api,
      clock: fixedClock,
    );

    final List<JournalSummary> rows = await repository
        .loadJournalMonthForPerson(DateTime.utc(2026, 10), '77');
    expect(rows.single.id, '501');
    expect(rows.single.businessDate, DateTime.utc(2026, 10, 22));
    expect(harness.requests.single.url.queryParameters['creatorId'], '77');

    // 服务端拒绝原样映射为权限失败；不得回退读本人。
    final denied = FieldApiTestHarness(
      (http.Request request) async =>
          errorResponse(403, code: 'FORBIDDEN', message: '无权查看该员工日志'),
    );
    final deniedApi = await denied.build();
    addTearDown(denied.dispose);
    await expectLater(
      JournalApiRepository(
        deniedApi,
        clock: fixedClock,
      ).loadJournalMonthForPerson(DateTime.utc(2026, 10), '77'),
      throwsA(
        isA<JournalFailure>().having(
          (JournalFailure failure) => failure.kind,
          'kind',
          JournalFailureKind.permissionDenied,
        ),
      ),
    );
    expect(
      denied.requests.single.url.queryParameters['creatorId'],
      '77',
      reason: '403 请求也只能带目标 creatorId，不能回退成本人',
    );
  });

  test('initialTagIds 只随首次创建原子提交，普通更新不误带或清空', () async {
    final List<Map<String, dynamic>> bodies = <Map<String, dynamic>>[];
    final harness = FieldApiTestHarness((request) async {
      expect(request.method, 'PUT');
      expect(request.url.path, '/api/journals/daily');
      final Map<String, dynamic> body =
          jsonDecode(request.body) as Map<String, dynamic>;
      expect(body['creatorId'], 42);
      expect(body['date'], '2026-10-18');
      bodies.add(body);
      return jsonResponse(<String, Object?>{
        'saved': true,
        'journal': <String, Object?>{
          'id': 92,
          'creatorId': 42,
          'createdAt': '2026-10-18T00:00:00.000Z',
          'date': body['date'],
          'content': body['content'],
        },
      });
    });
    final api = await harness.build();
    addTearDown(harness.dispose);
    final JournalApiRepository repository = JournalApiRepository(
      api,
      clock: fixedClock,
    );

    final JournalSaveResult created = await repository.saveTodayJournal(
      const JournalDraft(body: '带初始标签'),
      initialTagIds: <int>[7, 9, 7],
    );
    expect(created.entry.id, '92');
    expect(bodies.single['initialTagIds'], <int>[7, 9, 7]);

    // 普通更新省略 initialTagIds：生成 DTO 会带 null；不是上一轮标签列表。
    await repository.saveTodayJournal(const JournalDraft(body: '普通更新'));
    expect(bodies, hasLength(2));
    expect(bodies[1]['initialTagIds'], anyOf(isNull, isEmpty));
    expect(bodies[1]['initialTagIds'], isNot(equals(<int>[7, 9, 7])));

    // 显式空数组同样不写标签；空标签语义不能被上一轮标签污染。
    await repository.saveTodayJournal(
      const JournalDraft(body: '显式空标签更新'),
      initialTagIds: const <int>[],
    );
    expect(bodies, hasLength(3));
    expect(bodies[2]['initialTagIds'], isEmpty);
    expect(bodies[2]['initialTagIds'], isNot(equals(<int>[7, 9, 7])));

    expect(harness.requests, hasLength(3), reason: '每次只发一次日志保存，不调普通标签接口');
  });
}
