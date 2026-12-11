import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pandora_actions/admin/features/audit/api/backend_audit_repository.dart';
import 'package:pandora_actions/admin/features/audit/audit_controller.dart';
import 'package:pandora_actions/admin/features/audit/audit_models.dart';
import 'package:pandora_actions/admin/features/audit/audit_texts.dart';
import 'package:pandora_actions/core/time/business_time.dart';

import 'audit_test_support.dart';

Map<String, Object?> _itemJson({
  required int id,
  String occurredAt = '2026-10-25T02:15:00.000Z',
  String action = 'USER_PASSWORD_RESET',
  String targetType = 'USER',
  int? targetId = 42,
  String? relatedType,
  int? relatedId,
  bool success = true,
  String? errorCode,
  String? errorReason,
}) => <String, Object?>{
  'id': id,
  'occurredAt': occurredAt,
  'actorUserId': 7,
  'actorName': '管理员甲',
  'actorPosition': '管理员',
  'action': action,
  'targetType': targetType,
  'targetId': targetId,
  'relatedType': relatedType,
  'relatedId': relatedId,
  'success': success,
  'errorCode': errorCode,
  'errorReason': errorReason,
  'beforeJson': <String, Object?>{'username': 'reset.user'},
  'afterJson': null,
  'beforeTruncated': false,
  'afterTruncated': false,
};

http.Response _pageResponse(
  http.Request request, {
  int total = 2,
  bool last = false,
  List<Object?>? items,
}) {
  final int page = int.parse(request.url.queryParameters['page'] ?? '0');
  final int size = int.parse(request.url.queryParameters['size'] ?? '20');
  return http.Response(
    jsonEncode(<String, Object?>{
      'success': true,
      'data': <String, Object?>{
        'items':
            items ??
            <Object?>[
              _itemJson(id: page + 1),
              _itemJson(
                id: page + 10,
                action: 'DEPARTMENT_MEMBER_ADD',
                targetType: 'DEPARTMENT',
                targetId: 5,
                relatedType: 'USER',
                relatedId: 42,
              ),
            ],
        'page': page,
        'size': size,
        'total': total,
        'last': last,
      },
      'error': null,
    }),
    200,
    headers: const <String, String>{
      'content-type': 'application/json; charset=utf-8',
    },
  );
}

String _dateText(DateTime date) {
  String two(int value) => value.toString().padLeft(2, '0');
  return '${date.year.toString().padLeft(4, '0')}-'
      '${two(date.month)}-${two(date.day)}';
}

Map<String, Object?> _statsResponseJson() {
  final DateTime start = DateTime.utc(2025, 11, 3);
  final DateTime asOf = DateTime.utc(2026, 10, 28);
  final DateTime countDate = DateTime.utc(2026, 8, 17);
  return <String, Object?>{
    'success': true,
    'data': <String, Object?>{
      'windowStart': _dateText(start),
      'windowEnd': _dateText(start.add(const Duration(days: 363))),
      'asOf': _dateText(asOf),
      'total': 3,
      'succeeded': 2,
      'failed': 1,
      'days': <Object?>[
        for (int index = 0; index < 364; index++)
          () {
            final DateTime date = start.add(Duration(days: index));
            final bool counted = date == countDate;
            return <String, Object?>{
              'date': _dateText(date),
              'success': counted ? 2 : 0,
              'failed': counted ? 1 : 0,
              'total': counted ? 3 : 0,
              'future': date.isAfter(asOf),
            };
          }(),
      ],
    },
    'error': null,
  };
}

void main() {
  test('批量导入动作筛选与空目标展示', () async {
    final List<http.Request> requests = <http.Request>[];
    final http.Client client = MockClient((http.Request request) async {
      requests.add(request);
      return _pageResponse(
        request,
        total: 1,
        last: true,
        items: <Object?>[
          _itemJson(
            id: 1,
            action: 'CUSTOMER_IMPORT',
            targetType: 'CUSTOMER',
            targetId: null,
          ),
        ],
      );
    });
    final BackendAdminAuditRepository repository = BackendAdminAuditRepository(
      baseUrl: Uri.parse('http://backend.test'),
      authorization: () => 'Bearer test-token',
      httpClient: client,
    );
    final AuditController controller = AuditController(
      repository: repository,
      businessTime: BusinessTime.defaults,
      clock: auditClock,
    );
    addTearDown(controller.dispose);
    addTearDown(repository.close);

    controller.setAction(AuditAction.customerImport);
    expect(await controller.applyFilters(), isTrue);
    expect(requests.single.url.queryParameters['action'], 'CUSTOMER_IMPORT');
    expect(
      controller.phase,
      AuditPagePhase.ready,
      reason: '${controller.failure}',
    );
    expect(controller.items.single.actionLabel, '客户批量导入');
    expect(controller.items.single.targetId, isNull);
    expect(controller.items.single.targetLabel, '客户');
  });

  test('applyFiltersThenPageKeepsConditions', () async {
    final List<http.Request> requests = <http.Request>[];
    final http.Client client = MockClient((http.Request request) async {
      requests.add(request);
      return _pageResponse(
        request,
        last: request.url.queryParameters['page'] == '1',
      );
    });
    final BackendAdminAuditRepository repository = BackendAdminAuditRepository(
      baseUrl: Uri.parse('http://backend.test'),
      authorization: () => 'Bearer test-token',
      httpClient: client,
    );
    final AuditController controller = AuditController(
      repository: repository,
      businessTime: BusinessTime.defaults,
      clock: auditClock,
    );
    addTearDown(controller.dispose);
    addTearDown(repository.close);

    controller
      ..setStartDate(DateTime.utc(2026, 10, 1))
      ..setEndDate(DateTime.utc(2026, 10, 3))
      ..setKeyword('  张三  ')
      ..setAction(AuditAction.userPasswordReset)
      ..setTargetType(AuditTargetType.user)
      ..setResult(AuditResultFilter.success);

    expect(await controller.applyFilters(), isTrue);
    expect(requests, hasLength(1));
    final Uri first = requests.first.url;
    expect(first.path, '/api/audit-logs');
    expect(first.queryParameters['start'], '2026-10-01');
    expect(first.queryParameters['end'], '2026-10-03');
    expect(first.queryParameters['actorKeyword'], '张三');
    expect(first.queryParameters['action'], 'USER_PASSWORD_RESET');
    expect(first.queryParameters['targetType'], 'USER');
    expect(first.queryParameters['success'], 'true');
    expect(first.queryParameters['page'], '0');
    expect(first.queryParameters['size'], '20');
    expect(requests.first.headers['Authorization'], 'Bearer test-token');
    expect(controller.page, 0);
    expect(controller.total, 2);
    expect(controller.items, hasLength(2));
    expect(controller.items.first.success, isTrue);
    expect(controller.items.first.beforeJson['username'], 'reset.user');
    expect(controller.items.first.isTrigger, isTrue);

    await controller.nextPage();
    expect(requests, hasLength(2));
    final Uri second = requests.last.url;
    expect(second.queryParameters['start'], '2026-10-01');
    expect(second.queryParameters['end'], '2026-10-03');
    expect(second.queryParameters['actorKeyword'], '张三');
    expect(second.queryParameters['action'], 'USER_PASSWORD_RESET');
    expect(second.queryParameters['targetType'], 'USER');
    expect(second.queryParameters['success'], 'true');
    expect(second.queryParameters['page'], '1');
    expect(second.queryParameters['size'], '20');
    expect(controller.page, 1);
    expect(controller.last, isTrue);
    // 两页由服务端稳定顺序给出，页间 id 不重复。
    expect(controller.items.first.id, '2');
    expect(controller.items.map((AuditEntry e) => e.id).toSet(), <String>{
      '2',
      '11',
    });

    // 已是末页：继续请求下一页不得发出重复请求。
    await controller.nextPage();
    expect(requests, hasLength(2));
  });

  test('resultFilterMapsToOptionalSuccessAndResetsPage', () async {
    final List<http.Request> requests = <http.Request>[];
    final http.Client client = MockClient((http.Request request) async {
      requests.add(request);
      return _pageResponse(request);
    });
    final BackendAdminAuditRepository repository = BackendAdminAuditRepository(
      baseUrl: Uri.parse('http://backend.test'),
      authorization: () => 'Bearer test-token',
      httpClient: client,
    );
    final AuditController controller = AuditController(
      repository: repository,
      businessTime: BusinessTime.defaults,
      clock: auditClock,
    );
    addTearDown(controller.dispose);
    addTearDown(repository.close);

    controller
      ..setStartDate(DateTime.utc(2026, 10, 1))
      ..setEndDate(DateTime.utc(2026, 10, 3))
      ..setKeyword('张三');

    expect(await controller.applyFilters(), isTrue);
    expect(requests.last.url.queryParameters.containsKey('success'), isFalse);

    controller.setResult(AuditResultFilter.success);
    expect(await controller.applyFilters(), isTrue);
    final Uri successRequest = requests.last.url;
    expect(successRequest.queryParameters['success'], 'true');
    expect(successRequest.queryParameters['page'], '0');
    expect(successRequest.queryParameters['actorKeyword'], '张三');

    controller.setResult(AuditResultFilter.failure);
    expect(await controller.applyFilters(), isTrue);
    final Uri failureRequest = requests.last.url;
    expect(failureRequest.queryParameters['success'], 'false');
    expect(failureRequest.queryParameters['page'], '0');
    expect(failureRequest.queryParameters['actorKeyword'], '张三');
    expect(requests, hasLength(3));
    expect(
      requests.expand((http.Request r) => r.url.queryParameters.keys),
      isNot(contains('onlyFailed')),
    );
  });

  test('pageSizeChangeKeepsFiltersAndRequestsFirstPage', () async {
    final List<http.Request> requests = <http.Request>[];
    final http.Client client = MockClient((http.Request request) async {
      requests.add(request);
      return _pageResponse(request, last: false);
    });
    final BackendAdminAuditRepository repository = BackendAdminAuditRepository(
      baseUrl: Uri.parse('http://backend.test'),
      authorization: () => 'Bearer test-token',
      httpClient: client,
    );
    final AuditController controller = AuditController(
      repository: repository,
      businessTime: BusinessTime.defaults,
      clock: auditClock,
    );
    addTearDown(controller.dispose);
    addTearDown(repository.close);

    controller
      ..setStartDate(DateTime.utc(2026, 10, 1))
      ..setEndDate(DateTime.utc(2026, 10, 3))
      ..setKeyword('张三');
    expect(await controller.applyFilters(), isTrue);
    expect(requests.last.url.queryParameters['size'], '20');

    await controller.setPageSize(50);
    final Uri resized = requests.last.url;
    expect(resized.queryParameters['size'], '50');
    expect(resized.queryParameters['page'], '0');
    expect(resized.queryParameters['start'], '2026-10-01');
    expect(resized.queryParameters['end'], '2026-10-03');
    expect(resized.queryParameters['actorKeyword'], '张三');

    await controller.nextPage();
    expect(requests.last.url.queryParameters['size'], '50');
    expect(requests.last.url.queryParameters['page'], '1');

    await controller.resetFilters();
    expect(requests.last.url.queryParameters['size'], '50');
    expect(requests.last.url.queryParameters['page'], '0');
    expect(controller.pageSize, 50);
  });

  test('rejectsPartialReversedOrOver31DayRange', () async {
    final FakeAdminAuditRepository repository = FakeAdminAuditRepository();
    final AuditController controller = AuditController(
      repository: repository,
      businessTime: BusinessTime.defaults,
      clock: auditClock,
    );
    addTearDown(controller.dispose);

    controller
      ..setStartDate(null)
      ..setEndDate(DateTime.utc(2026, 10, 3));
    expect(await controller.applyFilters(), isFalse);
    expect(controller.startDateError, isNotNull);
    expect(repository.queries, isEmpty);

    controller
      ..setStartDate(DateTime.utc(2026, 10, 5))
      ..setEndDate(DateTime.utc(2026, 10, 3));
    expect(await controller.applyFilters(), isFalse);
    expect(controller.endDateError, contains('不能早于'));
    expect(repository.queries, isEmpty);

    controller
      ..setStartDate(DateTime.utc(2026, 9, 1))
      ..setEndDate(DateTime.utc(2026, 10, 25));
    expect(await controller.applyFilters(), isFalse);
    expect(controller.endDateError, contains('31'));
    expect(repository.queries, isEmpty);

    // 31 个业务日的闭区间是合法的。
    controller
      ..setStartDate(DateTime.utc(2026, 9, 25))
      ..setEndDate(DateTime.utc(2026, 10, 25));
    expect(await controller.applyFilters(), isTrue);
    expect(repository.queries, hasLength(1));
  });

  test('resetRestoresSevenDaysAndAllFilters', () async {
    final FakeAdminAuditRepository repository = FakeAdminAuditRepository();
    final AuditController controller = AuditController(
      repository: repository,
      businessTime: BusinessTime.defaults,
      clock: auditClock,
    );
    addTearDown(controller.dispose);

    controller
      ..setStartDate(DateTime.utc(2026, 8, 1))
      ..setEndDate(DateTime.utc(2026, 8, 20))
      ..setKeyword('李四')
      ..setAction(AuditAction.taskCreate)
      ..setTargetType(AuditTargetType.task)
      ..setResult(AuditResultFilter.failure);
    await controller.setPageSize(50);

    await controller.resetFilters();

    expect(controller.draftStart, DateTime.utc(2026, 10, 19));
    expect(controller.draftEnd, DateTime.utc(2026, 10, 25));
    expect(controller.draftKeyword, isEmpty);
    expect(controller.draftAction, isNull);
    expect(controller.draftTargetType, isNull);
    expect(controller.draftResult, AuditResultFilter.all);
    expect(controller.pageSize, 50);
    expect(repository.queries, hasLength(2));
    final AuditQuery query = repository.lastQuery;
    expect(query.page, 0);
    expect(query.size, 50);
    expect(query.filters.start, DateTime.utc(2026, 10, 19));
    expect(query.filters.end, DateTime.utc(2026, 10, 25));
    expect(query.filters.normalizedKeyword, isEmpty);
    expect(query.filters.action, isNull);
    expect(query.filters.targetType, isNull);
    expect(query.filters.result, AuditResultFilter.all);
  });

  test('staleResponseCannotOverwriteCurrentFilter', () async {
    final Completer<AuditPage> oldResponse = Completer<AuditPage>();
    final FakeAdminAuditRepository repository = FakeAdminAuditRepository(
      handler: (AuditQuery query) {
        return switch (query.filters.normalizedKeyword) {
          '旧条件' => oldResponse.future,
          '新条件' => Future<AuditPage>.value(
            auditPageOf(<AuditEntry>[tagRelationEntry()]),
          ),
          _ => Future<AuditPage>.value(
            auditPageOf(<AuditEntry>[passwordResetEntry()]),
          ),
        };
      },
    );
    final AuditController controller = AuditController(
      repository: repository,
      businessTime: BusinessTime.defaults,
      clock: auditClock,
    );
    addTearDown(controller.dispose);

    await controller.loadInitial();
    expect(controller.items.single.id, '1');

    controller.setKeyword('旧条件');
    final Future<bool> oldApply = controller.applyFilters();
    await settleAuditMicrotasks();
    expect(controller.phase, AuditPagePhase.loading);

    controller.setKeyword('新条件');
    expect(await controller.applyFilters(), isTrue);
    expect(controller.items.single.id, '3');
    expect(controller.draftKeyword, '新条件');

    oldResponse.complete(
      auditPageOf(<AuditEntry>[passwordResetEntry(id: 'stale')]),
    );
    expect(await oldApply, isTrue);
    await settleAuditMicrotasks();

    // 旧响应后到不得覆盖当前筛选、页码与结果。
    expect(controller.draftKeyword, '新条件');
    expect(controller.applied.normalizedKeyword, '新条件');
    expect(controller.page, 0);
    expect(controller.items.single.id, '3');
    expect(
      controller.items.map((AuditEntry e) => e.id),
      isNot(contains('stale')),
    );
    expect(repository.queries.map((AuditQuery q) => q.page), <int>[0, 0, 0]);
  });

  test('forbiddenFromRealHttpHasNoTotalAndMapsToDeniedFailure', () async {
    final http.Client client = MockClient((http.Request request) async {
      return http.Response(
        jsonEncode(<String, Object?>{
          'success': false,
          'data': null,
          'error': <String, Object?>{
            'code': 'FORBIDDEN',
            'message': '没有权限',
            'fields': <String, Object?>{},
          },
        }),
        403,
        headers: const <String, String>{
          'content-type': 'application/json; charset=utf-8',
        },
      );
    });
    final BackendAdminAuditRepository repository = BackendAdminAuditRepository(
      baseUrl: Uri.parse('http://backend.test'),
      authorization: () => 'Bearer test-token',
      httpClient: client,
    );
    addTearDown(repository.close);

    await expectLater(
      repository.fetch(
        AuditQuery(
          filters: AuditFilters(
            start: DateTime.utc(2026, 10, 1),
            end: DateTime.utc(2026, 10, 7),
          ),
        ),
      ),
      throwsA(
        isA<AuditFailure>()
            .having(
              (AuditFailure failure) => failure.kind,
              'kind',
              AuditFailureKind.forbidden,
            )
            .having(
              (AuditFailure failure) => failure.description,
              'description',
              AuditTexts.deniedMessage,
            ),
      ),
    );
  });

  test('fetchStatsUsesIndependentEndpointAndParsesFixedWindow', () async {
    final List<http.Request> requests = <http.Request>[];
    final http.Client client = MockClient((http.Request request) async {
      requests.add(request);
      return http.Response(
        jsonEncode(_statsResponseJson()),
        200,
        headers: const <String, String>{
          'content-type': 'application/json; charset=utf-8',
        },
      );
    });
    final BackendAdminAuditRepository repository = BackendAdminAuditRepository(
      baseUrl: Uri.parse('http://backend.test'),
      authorization: () => 'Bearer test-token',
      httpClient: client,
    );
    addTearDown(repository.close);

    final stats = await repository.fetchStats();
    expect(requests, hasLength(1));
    expect(requests.single.url.path, '/api/audit-logs/stats');
    expect(requests.single.url.query, isEmpty);
    expect(stats.windowStart, DateTime.utc(2025, 11, 3));
    expect(stats.windowEnd, DateTime.utc(2026, 11, 1));
    expect(stats.asOf, DateTime.utc(2026, 10, 28));
    expect(stats.days, hasLength(364));
    expect(stats.total, 3);
    expect(stats.succeeded, 2);
    expect(stats.failed, 1);
    final day = stats.days.firstWhere(
      (value) => value.date == DateTime.utc(2026, 8, 17),
    );
    expect(day.success, 2);
    expect(day.failed, 1);
    expect(day.total, 3);
    expect(day.future, isFalse);
  });
}
