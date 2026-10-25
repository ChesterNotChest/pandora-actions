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
  required String id,
  String occurredAt = '2026-10-25T02:15:00.000Z',
  String action = 'USER_PASSWORD_RESET',
  String targetType = 'USER',
  Object? targetId = '42',
  String? relatedType,
  Object? relatedId,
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
};

http.Response _pageResponse(
  http.Request request, {
  int total = 2,
  bool last = false,
}) {
  final int page = int.parse(request.url.queryParameters['page'] ?? '0');
  return http.Response(
    jsonEncode(<String, Object?>{
      'success': true,
      'data': <String, Object?>{
        'items': <Object?>[
          _itemJson(id: '${page + 1}'),
          _itemJson(
            id: '${page + 10}',
            action: 'DEPARTMENT_MEMBER_ADD',
            targetType: 'DEPARTMENT',
            targetId: '5',
            relatedType: 'USER',
            relatedId: '42',
          ),
        ],
        'page': page,
        'size': 20,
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

void main() {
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
      ..setTargetType(AuditTargetType.user);

    expect(await controller.applyFilters(), isTrue);
    expect(requests, hasLength(1));
    final Uri first = requests.first.url;
    expect(first.path, '/api/audit-logs');
    expect(first.queryParameters['start'], '2026-10-01');
    expect(first.queryParameters['end'], '2026-10-03');
    expect(first.queryParameters['actorKeyword'], '张三');
    expect(first.queryParameters['action'], 'USER_PASSWORD_RESET');
    expect(first.queryParameters['targetType'], 'USER');
    expect(first.queryParameters['page'], '0');
    expect(first.queryParameters['size'], '20');
    expect(requests.first.headers['Authorization'], 'Bearer test-token');
    expect(controller.page, 0);
    expect(controller.total, 2);
    expect(controller.items, hasLength(2));

    await controller.nextPage();
    expect(requests, hasLength(2));
    final Uri second = requests.last.url;
    expect(second.queryParameters['start'], '2026-10-01');
    expect(second.queryParameters['end'], '2026-10-03');
    expect(second.queryParameters['actorKeyword'], '张三');
    expect(second.queryParameters['action'], 'USER_PASSWORD_RESET');
    expect(second.queryParameters['targetType'], 'USER');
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
      ..setTargetType(AuditTargetType.task);

    await controller.resetFilters();

    expect(controller.draftStart, DateTime.utc(2026, 10, 19));
    expect(controller.draftEnd, DateTime.utc(2026, 10, 25));
    expect(controller.draftKeyword, isEmpty);
    expect(controller.draftAction, isNull);
    expect(controller.draftTargetType, isNull);
    expect(repository.queries, hasLength(1));
    final AuditQuery query = repository.lastQuery;
    expect(query.page, 0);
    expect(query.filters.start, DateTime.utc(2026, 10, 19));
    expect(query.filters.end, DateTime.utc(2026, 10, 25));
    expect(query.filters.normalizedKeyword, isEmpty);
    expect(query.filters.action, isNull);
    expect(query.filters.targetType, isNull);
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
}
