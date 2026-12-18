import 'package:pandora_actions/field/features/notifications/api/notification_api_repository.dart';

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/field/api/field_api.dart';
import 'package:pandora_actions/field/features/notifications/notification_repository.dart';

import 'support.dart';

Map<String, Object?> notice({bool masked = false}) => {
  'id': 101,
  'title': masked ? '相关内容已无权查看' : '任务发起审核请求',
  'summary': masked ? '相关内容已无权查看' : '请审核产品方案',
  'eventType': 'TASK_REVIEW_REQUESTED',
  'resolutionState': 'APPROVED',
  'occurredAt': '2026-11-03T01:00:00.000Z',
  'readAt': null,
  'targetAvailability': masked ? 'FORBIDDEN' : 'AVAILABLE',
  'targetId': masked ? null : 71,
  'canVisitTarget': !masked,
  'canProcess': false,
};
void main() {
  test('personal unread and delete use authenticated writes and notify only on success', () async {
    final calls = <String>[];
    final h = FieldApiTestHarness((r) async {
      calls.add('${r.method} ${r.url.path}');
      return jsonResponse({'readAt': null, 'unreadCount': 0});
    });
    addTearDown(h.dispose);
    final repo = NotificationApiRepository(await h.build());
    addTearDown(repo.dispose);
    var notifications = 0;
    repo.addListener(() => notifications++);
    await repo.markUnread(101);
    await repo.delete(101);
    expect(calls, [
      'PUT /api/notifications/101/unread',
      'DELETE /api/notifications/101',
    ]);
    expect(notifications, 2);
  });

  test('通知详情解析customerId与targetId', () async {
    final h = FieldApiTestHarness(
      (_) async => jsonResponse({
        ...notice(),
        'eventType': 'CUSTOMER_LIAISON_REQUESTED',
        'resolutionState': 'OPEN',
        'targetType': 'CUSTOMER_LIAISON',
        'targetId': 66,
        'customerId': 44,
      }),
    );
    addTearDown(h.dispose);
    final repository = NotificationApiRepository(await h.build());
    addTearDown(repository.dispose);

    final item = await repository.detail(101);
    expect(item.customerId, 44);
    expect(item.targetId, 66);
    expect(item.targetType, 'CUSTOMER_LIAISON');
    expect(item.request, isTrue);
  });

  test('combined filters are sent to server before pagination', () async {
    final h = FieldApiTestHarness((r) async {
      expect(r.url.queryParameters['page'], '2');
      expect(r.url.queryParameters['filter'], 'UNREAD');
      expect(r.url.queryParameters['category'], 'COMMENT');
      expect(r.method, 'GET');
      return jsonResponse({'items': <Object>[], 'last': true, 'total': 0});
    });
    addTearDown(h.dispose);
    final repository = NotificationApiRepository(await h.build());
    addTearDown(repository.dispose);
    final result = await repository.page(
      2,
      filter: NotificationInboxFilter.unread,
      category: NotificationCategory.comment,
    );
    expect(result.items, isEmpty);
    expect(result.last, isTrue);
    expect(result.total, 0);
  });

  for (final event in [
    'TASK_COMMENT_CREATED',
    'JOURNAL_COMMENT_CREATED',
    'TASK_ASSIGNED',
    'TASK_CONTENT_UPDATED',
  ]) {
    test(
      '$event keeps informational state and comment target context',
      () async {
        final comment = event.endsWith('COMMENT_CREATED');
        final h = FieldApiTestHarness(
          (_) async => jsonResponse({
            ...notice(),
            'eventType': event,
            'resolutionState': 'NOT_REQUIRED',
            'targetType': event.startsWith('JOURNAL') ? 'JOURNAL' : 'TASK',
            'commentId': comment ? 201 : null,
          }),
        );
        addTearDown(h.dispose);
        final repository = NotificationApiRepository(await h.build());
        addTearDown(repository.dispose);
        final item = await repository.detail(101);
        expect(item.eventType, event);
        expect(item.informational, isTrue);
        expect(item.settled, isFalse);
        expect(item.canProcess, isFalse);
        expect(item.commentId, comment ? 201 : null);
        expect(
          item.targetType,
          event.startsWith('JOURNAL') ? 'JOURNAL' : 'TASK',
        );
        expect(item.unread, isTrue);
      },
    );
  }
  test('list is read-only; explicit read is the only write; unread processed is preserved', () async {
    final h = FieldApiTestHarness((r) async {
      if (r.url.path.endsWith('/read')) {
        return jsonResponse({
          'readAt': '2026-11-03T02:00:00.000Z',
          'unreadCount': 0,
        });
      }
      if (r.url.path.endsWith('unread-count')) {
        return jsonResponse({'unreadCount': 128});
      }
      if (r.url.path.endsWith('/101')) return jsonResponse(notice());
      return jsonResponse({
        'items': [notice()],
        'last': true,
        'total': 1,
      });
    });
    addTearDown(h.dispose);
    final repository = NotificationApiRepository(await h.build());
    addTearDown(repository.dispose);
    final page = await repository.page(2);
    expect(page.items.single.unread, isTrue);
    expect(page.items.single.settled, isTrue);
    expect(h.requests.single.url.queryParameters, {
      'page': '2',
      'size': '20',
      'filter': 'ALL',
      'category': 'ALL',
    });
    await repository.detail(101);
    expect(h.requests.every((r) => r.method == 'GET'), isTrue);
    expect(await repository.unreadCount(), 128);
    int updates = 0;
    repository.addListener(() => updates++);
    await repository.markRead(101);
    expect(updates, 1);
    expect(h.requests.last.method, 'PUT');
    expect(h.requests.last.url.path, '/api/notifications/101/read');
  });
  test(
    'redacted response never restores target or processing capability',
    () async {
      final h = FieldApiTestHarness(
        (_) async => jsonResponse(notice(masked: true)),
      );
      addTearDown(h.dispose);
      final repository = NotificationApiRepository(await h.build());
      addTearDown(repository.dispose);
      final n = await repository.detail(101);
      expect(n.targetId, isNull);
      expect(n.canVisit, isFalse);
      expect(n.canProcess, isFalse);
      expect(n.unread, isTrue);
      expect(n.settled, isTrue);
    },
  );
  test('failed mark-read does not broadcast success', () async {
    final h = FieldApiTestHarness(
      (_) async => errorResponse(503, code: 'UNAVAILABLE', message: '稍后重试'),
    );
    addTearDown(h.dispose);
    final repository = NotificationApiRepository(await h.build());
    addTearDown(repository.dispose);
    int updates = 0;
    repository.addListener(() => updates++);
    await expectLater(repository.markRead(101), throwsA(isA<AppFailure>()));
    expect(updates, 0);
  });

  test('total缺失或非法抛malformedResponse', () async {
    for (final payload in <Map<String, Object?>>[
      {'items': <Object>[], 'last': true},
      {'items': <Object>[], 'last': true, 'total': -1},
      {'items': <Object>[], 'last': true, 'total': '1'},
    ]) {
      final h = FieldApiTestHarness((_) async => jsonResponse(payload));
      addTearDown(h.dispose);
      final repository = NotificationApiRepository(await h.build());
      addTearDown(repository.dispose);
      await expectLater(
        repository.page(0),
        throwsA(
          isA<AppFailure>().having(
            (failure) => failure.kind,
            'kind',
            FailureKind.malformedResponse,
          ),
        ),
      );
    }
  });

  test(
    'late A response cannot be returned to B or mark B notifications read',
    () async {
      final api = _SwitchApi();
      final repository = NotificationApiRepository(api);
      addTearDown(repository.dispose);
      final pending = repository.detail(101);
      final check = expectLater(pending, throwsA(isA<AppFailure>()));
      api.token = 'Bearer B';
      api.response.complete(notice());
      await check;
      await expectLater(repository.markRead(101), throwsA(isA<AppFailure>()));
      expect(api.calls, 1);
    },
  );
}

class _SwitchApi extends Fake implements FieldApi {
  String token = 'Bearer A';
  final response = Completer<dynamic>();
  int calls = 0;
  @override
  String get authorization => token;
  @override
  Future<dynamic> invoke(dynamic request) {
    calls++;
    return response.future;
  }
}
