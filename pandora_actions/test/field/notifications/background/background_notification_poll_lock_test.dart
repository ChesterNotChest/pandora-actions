import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/notifications/background/background_notification_state_store.dart';
import 'package:pandora_actions/field/features/notifications/background/background_notification_workmanager.dart';
import 'package:pandora_actions/field/features/notifications/notification_repository.dart';

import 'background_test_support.dart';

class _Repository extends NotificationRepository {
  int reads = 0;

  @override
  Future<NotificationPageData> page(
    int page, {
    NotificationInboxFilter filter = NotificationInboxFilter.all,
    NotificationCategory category = NotificationCategory.all,
    bool conditional = false,
  }) async {
    reads++;
    return testPage(items: [testNotification(2)], total: 1, last: true);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('前台和工作进程竞争只发布一次', (tester) async {
    final platform = FakeBackgroundPlatform()..notificationsOn = true;
    final store = memoryStateStore(MemorySecureKeyValueStore());
    final repository = _Repository();
    await store.write(
      BackgroundNotificationState(
        ownerUserId: '7',
        enableGeneration: 11,
        enabled: true,
        baselineCompleted: true,
      ),
    );
    var held = false;
    final coordinator = BackgroundNotificationSessionCoordinator(
      platform: platform,
      stateStore: store,
      repository: repository,
      ownerUserId: '7',
      apiBaseUrl: 'https://api.test.local',
      acquireLock: (_) async {
        if (held) return null;
        held = true;
        return () => held = false;
      },
    );
    addTearDown(coordinator.dispose);
    await coordinator.start();
    held = true;
    await coordinator.resume();
    expect(repository.reads, 0);
    held = false;
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pump();
    expect(repository.reads, greaterThan(0));
    expect(platform.shown.map((item) => item.id), [2]);
    await coordinator.resume();
    expect(platform.shown.map((item) => item.id), [2]);
    final durable = await store.read('7');
    expect(durable?.enableGeneration, 11);
    expect(durable?.publishedIds, {2});
  });
}
