import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/time/business_time.dart';
import 'package:pandora_actions/field/api/field_data_sources.dart';
import 'package:pandora_actions/field/features/daily_plans/api/daily_plans_api_repository.dart';
import 'package:pandora_actions/field/features/daily_plans/daily_plan_models.dart';
import 'package:pandora_actions/field/features/daily_plans/daily_plans_controller.dart';
import 'package:pandora_actions/field/features/daily_plans/daily_plans_repository.dart';

import 'support.dart';

const BusinessTime _time = BusinessTime(Duration(hours: 8));
final DateTime _from = DateTime.utc(2026, 10, 31, 16);
final DateTime _to = DateTime.utc(2026, 11, 30, 16);

Map<String, Object?> _item({
  int id = 7,
  String content = '整理工作计划',
  String start = '2026-11-05T06:30:45.123Z',
  String? end,
}) => <String, Object?>{
  'id': id,
  'content': content,
  'start_time': start,
  'end_time': end ?? start,
};

void main() {
  test('每日事项请求只带Bearer和时间范围且不带owner-page-size', () async {
    final harness = FieldApiTestHarness((_) async => jsonResponse(<Object>[]));
    addTearDown(harness.dispose);
    final sources = FieldDataSources.fromApi(
      await harness.build(),
      time: _time,
    );
    expect(sources.dailyPlansRepository, isA<DailyPlansApiRepository>());
    await sources.dailyPlansRepository.readRange(start: _from, end: _to);
    final request = harness.requests.single;
    expect(request.method, 'GET');
    expect(request.url.path, '/api/daily-items');
    expect(request.headers['authorization'], 'Bearer test-token');
    expect(request.url.queryParameters, <String, String>{
      'start_time_from': '2026-10-31T16:00:00.000Z',
      'start_time_to': '2026-11-30T16:00:00.000Z',
    });
    expect(request.body, isEmpty);
  });

  test('每日事项GET返回完整数组且条目只解析id-content-start_time', () async {
    Object? response = <Object>[
      for (int id = 1; id <= 48; id++) _item(id: id, content: '事项$id'),
    ];
    final harness = FieldApiTestHarness((_) async => jsonResponse(response));
    addTearDown(harness.dispose);
    final repository = DailyPlansApiRepository(
      await harness.build(),
      time: _time,
    );
    final plans = await repository.readRange(start: _from, end: _to);
    expect(plans.length, 48);
    expect(
      plans.map((p) => p.id),
      orderedEquals(List<int>.generate(48, (i) => i + 1)),
    );
    expect(plans.last.content, '事项48');
    expect(
      plans.first.startInstant,
      DateTime.parse('2026-11-05T06:30:45.123Z'),
    );
    // 任一条不完整都拒绝整份快照，不能静默丢弃或返回部分成功。
    for (final invalid in <Object?>[
      <String, Object?>{'id': 9, 'start_time': '2026-11-05T06:30:45.123Z'},
      {..._item()}..remove('end_time'),
      _item(end: '2026-11-04T06:30:45.123Z'),
      _item(end: '2026-11-05T06:30:45'),
      _item(id: 0),
      _item(content: '  '),
      _item(start: '2026-11-05T06:30:45'),
      _item(start: '2026-11-05T06:30:45.123456Z'),
    ]) {
      response = <Object?>[_item(), invalid];
      await expectLater(
        repository.readRange(start: _from, end: _to),
        throwsA(
          isA<DailyPlansFailure>().having(
            (e) => e.kind,
            'kind',
            DailyPlansFailureKind.malformed,
          ),
        ),
      );
    }
  });

  test('每日事项403和404映射为领域失败', () async {
    int status = 403;
    final harness = FieldApiTestHarness(
      (_) async => errorResponse(
        status,
        code: status == 403 ? 'FORBIDDEN' : 'NOT_FOUND',
        message: '不能访问事项',
      ),
    );
    addTearDown(harness.dispose);
    final repository = DailyPlansApiRepository(
      await harness.build(),
      time: _time,
    );
    for (status in <int>[403, 404]) {
      final matcher = throwsA(
        isA<DailyPlansFailure>().having(
          (e) => e.kind,
          'kind',
          status == 403
              ? DailyPlansFailureKind.denied
              : DailyPlansFailureKind.notFound,
        ),
      );
      await expectLater(repository.readRange(start: _from, end: _to), matcher);
      await expectLater(repository.update(7, content: '更新'), matcher);
    }
  });

  Future<void> checkWrite({
    required bool create,
    required bool move,
    required DateTime date,
    required String expectedTime,
  }) async {
    final Map<String, Object?> original = _item();
    final harness = FieldApiTestHarness((request) async {
      if (request.method == 'GET') return jsonResponse(<Object>[original]);
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      return jsonResponse(
        _item(
          id: request.method == 'POST' ? 8 : 7,
          content: body['content'] as String? ?? '整理工作计划',
          start: body['start_time'] as String,
          end: body['end_time'] as String,
        ),
      );
    });
    addTearDown(harness.dispose);
    final DailyPlansRepository repository = DailyPlansApiRepository(
      await harness.build(),
      time: _time,
    );
    final controller = DailyPlansController(
      repository: repository,
      businessTime: _time,
      sessionKey: '42',
      now: () => DateTime.utc(2026, 11, 5, 2),
    );
    addTearDown(controller.dispose);
    await controller.ensureLoaded();
    final DailyPlan plan = controller.currentPlans.single;
    if (move) {
      await controller.move(plan, date);
    } else if (create) {
      await controller.create(
        DailyPlanDraft(content: ' 新的计划 ', businessDate: date),
      );
    } else {
      await controller.updatePlan(
        plan: plan,
        draft: DailyPlanDraft(content: ' 更新正文 ', businessDate: date),
      );
    }
    final writes = harness.requests.where((r) => r.method != 'GET').toList();
    expect(writes.length, 1);
    final request = writes.single;
    expect(request.method, create ? 'POST' : 'PATCH');
    expect(
      request.url.path,
      create ? '/api/daily-items' : '/api/daily-items/7',
    );
    expect(request.url.queryParameters, isEmpty);
    final body = jsonDecode(request.body) as Map<String, dynamic>;
    expect(
      body.keys,
      unorderedEquals(<String>['content', 'start_time', 'end_time']),
    );
    expect(body['start_time'], expectedTime);
    expect(body['end_time'], expectedTime);
    expect(
      body['content'],
      move
          ? isNull
          : create
          ? '新的计划'
          : '更新正文',
    );
    final changed = controller.currentPlans.singleWhere(
      (p) => p.id == (create ? 8 : 7),
    );
    if (create) {
      expect(
        controller.currentPlans.singleWhere((p) => p.id == 7).content,
        '整理工作计划',
      );
    }
    expect(changed.startInstant, DateTime.parse(expectedTime));
    expect(
      changed.content,
      move
          ? '整理工作计划'
          : create
          ? '新的计划'
          : '更新正文',
    );
  }

  test(
    'POST start_time 精确为2026-11-05T16:00:00.000Z且响应只含id-content-start_time',
    () => checkWrite(
      create: true,
      move: false,
      date: DateTime.utc(2026, 11, 6),
      expectedTime: '2026-11-05T16:00:00.000Z',
    ),
  );

  test(
    '仅改内容PATCH start_time精确为2026-11-04T16:00:00.000Z',
    () => checkWrite(
      create: false,
      move: false,
      date: DateTime.utc(2026, 11, 5),
      expectedTime: '2026-11-04T16:00:00.000Z',
    ),
  );

  test(
    '编辑目标日期保留原时分并发送对应 UTC 时间',
    () => checkWrite(
      create: false,
      move: false,
      date: DateTime.utc(2026, 11, 6, 14, 30),
      expectedTime: '2026-11-06T06:30:00.000Z',
    ),
  );

  test(
    '仅改内容保留原日期时分并发送对应 UTC 时间',
    () => checkWrite(
      create: false,
      move: false,
      date: DateTime.utc(2026, 11, 5, 14, 30),
      expectedTime: '2026-11-05T06:30:00.000Z',
    ),
  );

  test(
    '拖动PATCH保留14:30:45.123且仅为目标日06:30:45.123Z',
    () => checkWrite(
      create: false,
      move: true,
      date: DateTime.utc(2026, 11, 6),
      expectedTime: '2026-11-06T06:30:45.123Z',
    ),
  );

  test('删除走DELETE并解析ApiResponseVoid且错误映射为领域失败', () async {
    int status = 200;
    final harness = FieldApiTestHarness(
      (_) async => status == 200
          ? jsonResponse(null)
          : errorResponse(
              status,
              code: status == 403 ? 'FORBIDDEN' : 'NOT_FOUND',
              message: '删除失败',
            ),
    );
    addTearDown(harness.dispose);
    final repository = DailyPlansApiRepository(
      await harness.build(),
      time: _time,
    );
    await repository.delete(7);
    expect(harness.requests.single.method, 'DELETE');
    expect(harness.requests.single.url.path, '/api/daily-items/7');
    expect(harness.requests.single.body, isEmpty);
    for (status in <int>[403, 404]) {
      await expectLater(
        repository.delete(7),
        throwsA(
          isA<DailyPlansFailure>().having(
            (e) => e.kind,
            'kind',
            status == 403
                ? DailyPlansFailureKind.denied
                : DailyPlansFailureKind.notFound,
          ),
        ),
      );
    }
  });
}
