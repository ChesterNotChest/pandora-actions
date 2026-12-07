import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pandora_actions/core/api/backend_api.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/field/api/backend_api_field_api.dart';
import 'package:pandora_actions/field/features/notifications/api/notification_api_repository.dart';
import 'package:pandora_actions/field/features/notifications/background/background_notification_poller.dart';
import 'package:pandora_actions/field/features/notifications/background/background_notification_state_store.dart';
import 'package:pandora_actions/field/features/notifications/background/background_notification_workmanager.dart';
import 'package:pandora_actions/field/features/notifications/notification_repository.dart';

import 'background_test_support.dart';

const String _owner = '7';
const int _generation = 1;

class _Rig {
  _Rig({this.pageSize = 20, this.budget = 8});

  final int pageSize;
  final int budget;
  final MemorySecureKeyValueStore memory = MemorySecureKeyValueStore();
  final FakeBackgroundPlatform platform = FakeBackgroundPlatform();
  late final BackgroundNotificationStateStore stateStore = memoryStateStore(
    memory,
  );
  late ScriptedGateway gateway;
  late BackgroundNotificationPoller poller;

  void configure(
    Future<NotificationPageData> Function(int page, bool conditional) handler, {
    int? requestBudget,
    int? pageSizeOverride,
    Future<bool> Function(BackgroundNotificationState state)? canPublish,
  }) {
    gateway = ScriptedGateway(handler);
    poller = BackgroundNotificationPoller(
      gateway: gateway,
      stateStore: stateStore,
      presenter: platform,
      ownerUserId: _owner,
      enableGeneration: _generation,
      pageSize: pageSizeOverride ?? pageSize,
      requestBudget: requestBudget ?? budget,
      canPublish: canPublish ?? (_) async => true,
      clock: () => DateTime.utc(2026, 12, 5, 2),
    );
  }

  Future<void> seed({
    Set<int> seen = const <int>{},
    Set<int> published = const <int>{},
    int generation = _generation,
    bool baseline = true,
  }) => stateStore.write(
    BackgroundNotificationState(
      ownerUserId: _owner,
      enableGeneration: generation,
      enabled: true,
      baselineCompleted: baseline,
      seenIds: <int>{...seen},
      publishedIds: <int>{...published},
      pageSize: pageSize,
    ),
  );

  Future<BackgroundNotificationPollResult> run() => poller.poll();

  Future<BackgroundNotificationPollResult> runUntilSettled({
    int maxRounds = 20,
  }) async {
    var result = await run();
    var rounds = 1;
    while (result.status == BackgroundNotificationPollStatus.incomplete &&
        rounds < maxRounds) {
      result = await run();
      rounds++;
    }
    return result;
  }
}

Future<NotificationPageData> Function(int, bool) pagesOf(
  List<List<NotificationItem>> pages, {
  bool notModified = false,
  int? total,
}) {
  final all = total ?? pages.fold<int>(0, (sum, page) => sum + page.length);
  return (page, _) async {
    if (page < 0 || page >= pages.length) {
      throw AppFailure.malformedResponse(developerDetail: '测试脚本没有第 $page 页。');
    }
    return testPage(
      items: pages[page],
      total: all,
      last: page == pages.length - 1,
      notModified: notModified,
    );
  };
}

Future<NotificationPageData> Function(int, bool) singlePage(
  List<NotificationItem> items, {
  bool notModified = false,
  int? total,
}) =>
    (_, _) async => testPage(
      items: items,
      total: total ?? items.length,
      last: true,
      notModified: notModified,
    );

void main() {
  test('退出后清空已见与缓存', () async {
    final rig = _Rig();
    await rig.seed(seen: {1}, published: {2});
    var clearedCache = false;
    final controller = BackgroundNotificationSessionCoordinator(
      platform: rig.platform,
      stateStore: rig.stateStore,
      repository: UnavailableNotificationRepository(),
      ownerUserId: _owner,
      apiBaseUrl: 'https://api.test.local',
      clock: () => DateTime.utc(2026, 12, 5, 2),
      clearConditionalCache: () => clearedCache = true,
    );
    addTearDown(controller.dispose);

    await controller.stop();

    expect(rig.memory.values, isEmpty);
    expect(rig.platform.cancelPeriodicCalls, 1);
    expect(rig.platform.cancelAllCalls, 1);
    expect(clearedCache, isTrue);
    expect(await rig.stateStore.read(_owner), isNull);
  });

  test('基线后新有效未读才提醒', () async {
    final rig = _Rig();
    var current = <NotificationItem>[
      testNotification(1),
      testNotification(2, readAt: DateTime.utc(2026, 12, 5, 1)),
    ];
    rig.configure((page, conditional) async {
      final total = current.length;
      return testPage(
        items: List<NotificationItem>.of(current),
        total: total,
        last: true,
      );
    });
    final baseline = await rig.poller.establishBaseline();
    expect(rig.platform.shown, isEmpty);
    expect(baseline.seenIds, {1, 2});
    baseline.enabled = true;
    await rig.stateStore.write(baseline);

    current = <NotificationItem>[...current, testNotification(3)];
    final result = await rig.run();

    expect(result.status, BackgroundNotificationPollStatus.completed);
    expect(rig.platform.shown.map((item) => item.id), [3]);
  });

  test('重启后从已保存基线继续不重来', () async {
    final rig = _Rig();
    var current = <NotificationItem>[testNotification(1)];
    rig.configure(singlePage(current));
    final baseline = await rig.poller.establishBaseline();
    baseline.enabled = true;
    await rig.stateStore.write(baseline);

    current = <NotificationItem>[testNotification(1), testNotification(2)];
    final restarted = _Rig(pageSize: rig.pageSize, budget: rig.budget);
    restarted.memory.values.addAll(rig.memory.values);
    restarted.configure(singlePage(current));
    final result = await restarted.run();

    expect(result.status, BackgroundNotificationPollStatus.completed);
    expect(restarted.platform.shown.map((item) => item.id), [2]);
    expect((await restarted.stateStore.read(_owner))?.seenIds, {1, 2});
  });

  test('历史未读已读删除失权均不补投', () async {
    final rig = _Rig();
    final current = <NotificationItem>[
      testNotification(1),
      testNotification(2, readAt: DateTime.utc(2026, 12, 5, 1)),
      testNotification(3, availability: 'FORBIDDEN', canVisit: false),
    ];
    rig.configure(singlePage(current));
    final baseline = await rig.poller.establishBaseline();

    expect(baseline.seenIds, {1, 2, 3});
    expect(rig.platform.shown, isEmpty);
  });

  test('新通知只提醒一次', () async {
    final rig = _Rig();
    var current = <NotificationItem>[testNotification(1)];
    rig.configure(
      (_, _) async => testPage(
        items: List<NotificationItem>.of(current),
        total: current.length,
        last: true,
      ),
    );
    await rig.seed(seen: {1});

    current = <NotificationItem>[testNotification(1), testNotification(2)];
    await rig.run();
    expect(rig.platform.shown.map((item) => item.id), [2]);

    final again = await rig.run();
    expect(again.status, BackgroundNotificationPollStatus.completed);
    expect(rig.platform.shown.map((item) => item.id), [2]);
    expect((await rig.stateStore.read(_owner))?.publishedIds, {2});
  });

  test('多页新通知合并去重', () async {
    final rig = _Rig(pageSize: 2);
    rig.configure(
      pagesOf([
        [testNotification(1), testNotification(2)],
        [testNotification(3)],
      ]),
    );
    await rig.seed(seen: {1});

    final result = await rig.run();

    expect(result.status, BackgroundNotificationPollStatus.completed);
    expect(rig.platform.shown.map((item) => item.id), [2, 3]);
  });

  test('304不重复提醒', () async {
    final rig = _Rig();
    var calls = 0;
    rig.configure((page, conditional) async {
      calls++;
      if (calls == 1) {
        return testPage(items: [testNotification(1)], total: 1, last: true);
      }
      return testPage(
        items: [testNotification(1)],
        total: 1,
        last: true,
        notModified: true,
      );
    });
    await rig.seed(seen: {1});

    final result = await rig.run();

    expect(result.status, BackgroundNotificationPollStatus.completed);
    expect(rig.platform.shown, isEmpty);
  });

  test('读态变化不当作新通知', () async {
    final rig = _Rig();
    rig.configure(
      singlePage([testNotification(1, readAt: DateTime.utc(2026, 12, 5, 1))]),
    );
    await rig.seed(seen: {1}, published: {1});

    final result = await rig.run();

    expect(result.status, BackgroundNotificationPollStatus.completed);
    expect(rig.platform.shown, isEmpty);
    expect(rig.platform.cancelled, isEmpty);
    expect((await rig.stateStore.read(_owner))?.publishedIds, {1});
  });

  test('完整核对确认删除失权才取消', () async {
    final rig = _Rig();
    rig.configure(singlePage([testNotification(1)]));
    await rig.seed(seen: {1, 2}, published: {1, 2});

    final result = await rig.run();

    expect(result.status, BackgroundNotificationPollStatus.completed);
    expect(rig.platform.cancelled, [2]);
    expect(rig.platform.shown, isEmpty);
    expect((await rig.stateStore.read(_owner))?.publishedIds, {1});
  });

  test('只读列表摘要不请求详情', () async {
    final rig = _Rig();
    rig.configure(singlePage([testNotification(1), testNotification(2)]));
    await rig.seed(seen: {1});

    final result = await rig.run();

    expect(result.status, BackgroundNotificationPollStatus.completed);
    expect(rig.platform.shown.map((item) => item.id), [2]);
  });

  test('完整分页核对新未读并复核已发布', () async {
    final rig = _Rig(pageSize: 2);
    rig.configure(
      pagesOf([
        [
          testNotification(1, readAt: DateTime.utc(2026, 12, 5, 1)),
          testNotification(2),
        ],
        [testNotification(3)],
      ]),
    );
    await rig.seed(seen: {1}, published: {1});

    final result = await rig.run();

    expect(result.status, BackgroundNotificationPollStatus.completed);
    expect(rig.platform.shown.map((item) => item.id), [2, 3]);
    expect(rig.platform.cancelled, isEmpty);
    expect((await rig.stateStore.read(_owner))?.publishedIds, {1, 2, 3});
  });

  test('跨页移动不重复不丢失', () async {
    final rig = _Rig(pageSize: 2);
    rig.configure(
      pagesOf([
        [testNotification(2), testNotification(1)],
        [testNotification(3)],
      ]),
    );
    await rig.seed(seen: {1, 2, 3}, published: {1, 2, 3});

    final result = await rig.run();

    expect(result.status, BackgroundNotificationPollStatus.completed);
    expect(rig.platform.shown, isEmpty);
    expect(rig.platform.cancelled, isEmpty);
    expect((await rig.stateStore.read(_owner))?.publishedIds, {1, 2, 3});
  });

  test('单页缺失不取消已发布通知', () async {
    final rig = _Rig(pageSize: 2);
    rig.configure(
      pagesOf([
        [testNotification(1), testNotification(2)],
        <NotificationItem>[],
      ], total: 3),
    );
    await rig.seed(seen: {1, 2, 3}, published: {1, 2, 3});

    final result = await rig.run();

    expect(result.status, BackgroundNotificationPollStatus.transientFailure);
    expect(rig.platform.cancelled, isEmpty);
    expect(rig.platform.shown, isEmpty);
    expect((await rig.stateStore.read(_owner))?.publishedIds, {1, 2, 3});
  });

  test('部分失败或total变化不增不删', () async {
    final rig = _Rig(pageSize: 2);
    rig.configure((page, conditional) async {
      if (page == 0) {
        return testPage(items: [testNotification(1)], total: 2, last: false);
      }
      throw AppFailure.network();
    });
    await rig.seed(seen: {1}, published: {1});
    final failed = await rig.run();
    expect(failed.status, BackgroundNotificationPollStatus.transientFailure);
    expect(rig.platform.shown, isEmpty);
    expect(rig.platform.cancelled, isEmpty);

    final changed = _Rig(pageSize: 2);
    changed.configure((page, conditional) async {
      if (page == 0) {
        return testPage(items: [testNotification(1)], total: 2, last: false);
      }
      return testPage(items: [testNotification(2)], total: 3, last: true);
    });
    await changed.seed(seen: {1}, published: {1});
    final result = await changed.run();
    expect(result.status, BackgroundNotificationPollStatus.transientFailure);
    expect(changed.platform.shown, isEmpty);
    expect(changed.platform.cancelled, isEmpty);
    expect((await changed.stateStore.read(_owner))?.publishedIds, {1});
  });

  test('失败保留pending与已发布状态', () async {
    final rig = _Rig(pageSize: 2);
    rig.configure((page, conditional) async {
      if (page == 0) {
        return testPage(
          items: [testNotification(1), testNotification(2)],
          total: 4,
          last: false,
        );
      }
      throw AppFailure.network();
    });
    await rig.seed(seen: {1}, published: {1});

    final result = await rig.run();

    expect(result.status, BackgroundNotificationPollStatus.transientFailure);
    final stored = await rig.stateStore.read(_owner);
    expect(stored?.scanNextPage, 1);
    expect(stored?.pages[0]?.items.map((item) => item.id), [1, 2]);
    expect(stored?.publishedIds, {1});
    expect(rig.platform.shown, isEmpty);
    expect(rig.platform.cancelled, isEmpty);
  });

  test('高总量跨轮续跑不重复', () async {
    final rig = _Rig(pageSize: 1, budget: 2);
    final items = [
      testNotification(1),
      testNotification(2),
      testNotification(3),
    ];
    rig.configure(
      pagesOf([
        [items[0]],
        [items[1]],
        [items[2]],
      ]),
    );
    await rig.seed();

    final result = await rig.runUntilSettled();

    expect(result.status, BackgroundNotificationPollStatus.completed);
    expect(rig.platform.shown.map((item) => item.id), [1, 2, 3]);
    expect(rig.platform.shown.map((item) => item.id).toSet(), {1, 2, 3});
    expect((await rig.stateStore.read(_owner))?.publishedIds, {1, 2, 3});
  });

  test('预算耗尽scanCursor继续不重放', () async {
    final rig = _Rig(pageSize: 1, budget: 1);
    rig.configure(
      pagesOf([
        [testNotification(1)],
        [testNotification(2)],
      ]),
    );
    await rig.seed();

    await rig.run();
    expect(rig.gateway.pageCalls, [(0, true)]);
    final afterFirst = await rig.stateStore.read(_owner);
    expect(afterFirst?.scanNextPage, 1);
    await rig.run();
    expect(rig.gateway.pageCalls, [(0, true), (1, true)]);
    expect(rig.gateway.pageCalls.where((call) => call.$1 == 0), hasLength(1));
  });

  test('verify阶段从verifyCursor继续', () async {
    final rig = _Rig(pageSize: 2, budget: 2);
    rig.configure(
      pagesOf([
        [testNotification(1), testNotification(2)],
        [testNotification(3), testNotification(4)],
      ]),
    );
    await rig.seed();

    final first = await rig.run();
    expect(first.status, BackgroundNotificationPollStatus.incomplete);
    final afterScan = await rig.stateStore.read(_owner);
    expect(afterScan?.scanNextPage, isNull);
    expect(afterScan?.verifyNextPage, 0);
    final callsAfterScan = rig.gateway.pageCalls.length;

    final second = await rig.run();
    expect(second.status, BackgroundNotificationPollStatus.completed);
    final verifyCalls = rig.gateway.pageCalls.skip(callsAfterScan).toList();
    expect(verifyCalls.first, (0, true));
    expect(verifyCalls.length, 2);
  });

  test('跨轮保存摘要读态', () async {
    final rig = _Rig(pageSize: 1, budget: 1);
    final read = testNotification(1, readAt: DateTime.utc(2026, 12, 5, 1));
    rig.configure(singlePage([read]));
    await rig.seed();

    await rig.run();
    final stored = await rig.stateStore.read(_owner);
    expect(stored?.pages[0]?.items.single.id, 1);
    expect(stored?.pages[0]?.items.single.readAt, read.readAt);
  });

  test('账号命名空间状态隔离', () async {
    final rig = _Rig();
    rig.configure(singlePage([testNotification(1)]));
    await rig.seed(seen: {1});
    await rig.stateStore.write(
      BackgroundNotificationState(
        ownerUserId: '8',
        enableGeneration: 2,
        enabled: true,
        baselineCompleted: true,
        seenIds: {9},
        publishedIds: {9},
      ),
    );

    await rig.run();

    final other = await rig.stateStore.read('8');
    expect(other?.seenIds, {9});
    expect(other?.publishedIds, {9});
    expect(other?.enableGeneration, 2);
    await rig.stateStore.clear(_owner);
    expect(await rig.stateStore.read(_owner), isNull);
    expect(await rig.stateStore.read('8'), isNotNull);
  });

  test('恢复同页304复用摘要', () async {
    final rig = _Rig(budget: 1);
    var calls = 0;
    rig.configure((page, conditional) async {
      calls++;
      return testPage(
        items: [testNotification(1)],
        total: 1,
        last: true,
        notModified: calls > 1,
      );
    });
    await rig.seed(seen: {1}, published: {1});

    await rig.run();
    expect((await rig.stateStore.read(_owner))?.verifyNextPage, 0);
    final result = await rig.run();

    expect(result.status, BackgroundNotificationPollStatus.completed);
    expect(rig.platform.shown, isEmpty);
    expect(rig.platform.cancelled, isEmpty);
  });

  test('恢复同页200同表示继续', () async {
    final rig = _Rig(budget: 1);
    var calls = 0;
    rig.configure((page, conditional) async {
      calls++;
      return testPage(items: [testNotification(1)], total: 1, last: true);
    });
    await rig.seed(seen: {1}, published: {1});

    await rig.run();
    final result = await rig.run();

    expect(calls, 2);
    expect(result.status, BackgroundNotificationPollStatus.completed);
    expect(rig.platform.shown, isEmpty);
    expect(rig.platform.cancelled, isEmpty);
  });

  test('恢复同页200变化重启', () async {
    final rig = _Rig(pageSize: 1, budget: 2);
    var calls = 0;
    rig.configure((page, conditional) async {
      calls++;
      if (page == 0) {
        return testPage(
          items: [testNotification(calls > 1 ? 2 : 1)],
          total: 2,
          last: false,
        );
      }
      return testPage(items: [testNotification(2)], total: 2, last: true);
    });
    await rig.seed(seen: {1, 2}, published: {1, 2});

    await rig.run();
    final result = await rig.run();

    expect(result.status, BackgroundNotificationPollStatus.transientFailure);
    final stored = await rig.stateStore.read(_owner);
    expect(stored?.pages, isEmpty);
    expect(stored?.scanNextPage, 0);
    expect(rig.platform.shown, isEmpty);
    expect(rig.platform.cancelled, isEmpty);
  });

  test('进程重启无缓存200同表示继续', () async {
    final rig = _Rig(pageSize: 1, budget: 1);
    rig.configure(
      pagesOf([
        [testNotification(1)],
        [testNotification(2)],
      ]),
    );
    await rig.seed(seen: {1}, published: {1});
    await rig.run();

    final restarted = _Rig(pageSize: 1, budget: 2);
    restarted.memory.values.addAll(rig.memory.values);
    restarted.configure(
      pagesOf([
        [testNotification(1)],
        [testNotification(2)],
      ]),
    );
    final result = await restarted.runUntilSettled();

    expect(result.status, BackgroundNotificationPollStatus.completed);
    expect(restarted.platform.shown.map((item) => item.id), [2]);
    expect(restarted.platform.cancelled, isEmpty);
  });

  test('已读变化不新增也不单独取消', () async {
    final rig = _Rig();
    rig.configure(
      singlePage([testNotification(1, readAt: DateTime.utc(2026, 12, 5, 1))]),
    );
    await rig.seed(seen: {1}, published: {1});

    final result = await rig.run();

    expect(result.status, BackgroundNotificationPollStatus.completed);
    expect(rig.platform.shown, isEmpty);
    expect(rig.platform.cancelled, isEmpty);
    expect((await rig.stateStore.read(_owner))?.publishedIds, {1});
  });

  test('真实缓存304连续轮次可完成完整核对', () async {
    var notModified = 0;
    final client = MockClient((request) async {
      if (request.headers.containsKey('If-None-Match')) {
        notModified++;
        return http.Response('', 304, headers: const {'etag': '"v1"'});
      }
      return http.Response(
        jsonEncode({
          'success': true,
          'data': {
            'items': [_notificationJson(1)],
            'last': true,
            'total': 1,
          },
        }),
        200,
        headers: const {'content-type': 'application/json', 'etag': '"v1"'},
      );
    });
    final backend = BackendApi(
      baseUrl: Uri.parse('https://api.test.local'),
      token: () => 'token',
      httpClient: client,
    );
    final fieldApi = BackendApiFieldApi.forBackground(
      backend: backend,
      currentUserId: () => _owner,
    );
    final repository = NotificationApiRepository(fieldApi);
    addTearDown(repository.dispose);
    addTearDown(backend.close);
    final memory = MemorySecureKeyValueStore();
    final stateStore = memoryStateStore(memory);
    final presenter = FakeBackgroundPlatform();
    await stateStore.write(
      BackgroundNotificationState(
        ownerUserId: _owner,
        enableGeneration: _generation,
        enabled: true,
        baselineCompleted: true,
        seenIds: {1},
      ),
    );
    BackgroundNotificationPoller pollerFor() => BackgroundNotificationPoller(
      gateway: ForegroundNotificationGateway(repository),
      stateStore: stateStore,
      presenter: presenter,
      ownerUserId: _owner,
      enableGeneration: _generation,
      canPublish: (_) async => true,
      clock: () => DateTime.utc(2026, 12, 5, 2),
    );

    final first = await pollerFor().poll();
    expect(first.status, BackgroundNotificationPollStatus.completed);
    expect(notModified, 1);

    // 第二轮 scan 没有 pending 页；服务端基于当前缓存返回 304，必须直接
    // 采用返回的当前表示，而不是为了拿到完整正文重启/强制普通 GET。
    final second = await pollerFor().poll();
    expect(second.status, BackgroundNotificationPollStatus.completed);
    expect(notModified, greaterThanOrEqualTo(2));

    // 进程重启/新 poller 同样没有 pending 页，缓存仍可 304。
    final restarted = await pollerFor().poll();
    expect(restarted.status, BackgroundNotificationPollStatus.completed);
    expect(presenter.shown, isEmpty);
    expect(presenter.cancelled, isEmpty);
  });
}

Map<String, Object?> _notificationJson(int id) => <String, Object?>{
  'id': id,
  'title': '新通知',
  'summary': '请查看',
  'eventType': 'TASK_COMMENT_CREATED',
  'resolutionState': 'NOT_REQUIRED',
  'occurredAt': '2026-12-05T01:00:00.000Z',
  'readAt': null,
  'canVisitTarget': true,
  'canProcess': false,
  'targetAvailability': 'AVAILABLE',
};
