import 'dart:async';

import 'package:pandora_actions/core/auth/session_store.dart';
import 'package:pandora_actions/field/features/notifications/background/background_notification_session.dart';
import 'package:pandora_actions/field/features/notifications/background/background_notification_state_store.dart';
import 'package:pandora_actions/field/features/notifications/background/background_notification_workmanager.dart';
import 'package:pandora_actions/field/features/notifications/notification_repository.dart';
import 'package:workmanager/workmanager.dart';

class MemorySecureKeyValueStore implements SecureKeyValueStore {
  final Map<String, String> values = <String, String>{};
  int writes = 0;
  int deletes = 0;

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async {
    writes++;
    values[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    deletes++;
    values.remove(key);
  }
}

BackgroundNotificationStateStore memoryStateStore(
  MemorySecureKeyValueStore store,
) => BackgroundNotificationStateStore(keyValueStore: store);

NotificationItem testNotification(
  int id, {
  String title = '新通知',
  String summary = '请查看',
  DateTime? readAt,
  String eventType = 'TASK_COMMENT_CREATED',
  String availability = 'AVAILABLE',
  bool canVisit = true,
  bool canProcess = false,
}) => NotificationItem(
  id: id,
  title: title,
  summary: summary,
  occurredAt: DateTime.utc(2026, 12, 5, 1, id % 60),
  eventType: eventType,
  resolution: 'NOT_REQUIRED',
  readAt: readAt,
  targetId: 71,
  targetType: 'TASK',
  commentId: 3,
  canVisit: canVisit,
  canProcess: canProcess,
  availability: availability,
);

NotificationPageData testPage({
  required List<NotificationItem> items,
  required int total,
  required bool last,
  bool notModified = false,
}) => NotificationPageData(items, last, total: total, notModified: notModified);

/// 记录页面请求的受控 repository；只用于后台状态机测试。
class ScriptedGateway implements BackgroundNotificationGateway {
  ScriptedGateway(this.page);
  final Future<NotificationPageData> Function(int page, bool conditional) page;
  final List<(int, bool)> pageCalls = <(int, bool)>[];

  @override
  Future<T> withRepository<T>(
    Future<T> Function(NotificationRepository repository) action,
  ) async => action(_ScriptedRepository(this));
}

class _ScriptedRepository extends NotificationRepository {
  _ScriptedRepository(this.gateway);
  final ScriptedGateway gateway;

  @override
  Future<NotificationPageData> page(
    int page, {
    NotificationInboxFilter filter = NotificationInboxFilter.all,
    NotificationCategory category = NotificationCategory.all,
    bool conditional = false,
  }) {
    gateway.pageCalls.add((page, conditional));
    return gateway.page(page, conditional);
  }

  @override
  Future<NotificationItem> detail(int id) => throw UnimplementedError();
  @override
  Future<int> unreadCount() => throw UnimplementedError();
  @override
  Future<void> markRead(int id) => throw UnimplementedError();
  @override
  Future<void> markUnread(int id) => throw UnimplementedError();
  @override
  Future<void> delete(int id) => throw UnimplementedError();
}

/// 记录发布/取消/调度/权限调用的平台替身。
class FakeBackgroundPlatform implements BackgroundNotificationPlatform {
  bool permissionGranted = true;
  bool notificationsOn = true;
  Object? requestPermissionError;
  Object? registerError;
  String? launchPayloadValue;
  final List<String> events = <String>[];
  final List<NotificationItem> shown = <NotificationItem>[];
  final List<int> cancelled = <int>[];
  final List<Map<String, Object?>> registrations = <Map<String, Object?>>[];
  int initializeCalls = 0;
  int cancelPeriodicCalls = 0;
  int cancelAllCalls = 0;
  int launchPayloadCalls = 0;
  int registerCalls = 0;
  bool scheduled = false;
  String? lastOwner;
  int? lastGeneration;
  Completer<void>? firstRegisterGate;
  void Function(String? payload)? onPayload;

  @override
  Future<void> initialize({
    required void Function(String? payload) onPayload,
  }) async {
    initializeCalls++;
    this.onPayload = onPayload;
    events.add('initialize');
  }

  @override
  Future<void> initializeWorkmanager(Function callbackDispatcher) async {
    events.add('initializeWorkmanager');
  }

  @override
  Future<bool> requestPermission() async {
    events.add('requestPermission');
    final error = requestPermissionError;
    if (error != null) throw error;
    return permissionGranted;
  }

  @override
  Future<bool> notificationsEnabled() async {
    events.add('notificationsEnabled');
    return notificationsOn;
  }

  @override
  Future<String?> launchPayload() async {
    launchPayloadCalls++;
    return launchPayloadValue;
  }

  @override
  Future<void> registerPeriodic({
    required String apiBaseUrl,
    required String ownerUserId,
    required int enableGeneration,
  }) async {
    registerCalls++;
    events.add('registerPeriodic');
    if (registerCalls == 1 && firstRegisterGate != null) {
      await firstRegisterGate!.future;
    }
    final error = registerError;
    if (error != null) throw error;
    scheduled = true;
    lastOwner = ownerUserId;
    lastGeneration = enableGeneration;
    registrations.add(<String, Object?>{
      'apiBaseUrl': apiBaseUrl,
      'ownerUserId': ownerUserId,
      'enableGeneration': enableGeneration,
    });
  }

  @override
  Future<void> cancelPeriodic() async {
    cancelPeriodicCalls++;
    scheduled = false;
    events.add('cancelPeriodic');
  }

  @override
  Future<void> show(
    NotificationItem item, {
    required String ownerUserId,
  }) async {
    events.add('show:${item.id}');
    shown.add(item);
  }

  @override
  Future<void> cancel(int notificationId) async {
    events.add('cancel:$notificationId');
    cancelled.add(notificationId);
  }

  @override
  Future<void> cancelAll() async {
    cancelAllCalls++;
    events.add('cancelAll');
  }
}

class FakeWorkmanagerDriver implements BackgroundWorkmanagerDriver {
  int initializeCalls = 0;
  int cancelCalls = 0;
  final List<Map<String, Object?>> registrations = <Map<String, Object?>>[];
  Function? dispatcher;

  @override
  Future<void> initialize(Function callbackDispatcher) async {
    initializeCalls++;
    dispatcher = callbackDispatcher;
  }

  @override
  Future<void> registerPeriodicTask({
    required String uniqueName,
    required String taskName,
    required Duration frequency,
    required Constraints constraints,
    required ExistingPeriodicWorkPolicy existingWorkPolicy,
    required Map<String, dynamic> inputData,
  }) async {
    registrations.add(<String, Object?>{
      'uniqueName': uniqueName,
      'taskName': taskName,
      'frequency': frequency,
      'networkType': constraints.networkType,
      'existingWorkPolicy': existingWorkPolicy,
      'inputData': inputData,
    });
  }

  @override
  Future<void> cancelByUniqueName(String uniqueName) async {
    cancelCalls++;
  }
}

class FakeLocalNotificationsDriver
    implements BackgroundLocalNotificationsDriver {
  int initializeCalls = 0;
  int requestCalls = 0;
  int enabledCalls = 0;
  int channelCalls = 0;
  int cancelAllCalls = 0;
  final List<int> cancelled = <int>[];
  final List<Map<String, Object?>> shown = <Map<String, Object?>>[];
  bool permissionGranted = true;
  bool enabled = true;
  String? launchPayloadValue;
  void Function(String? payload)? onPayload;

  @override
  Future<void> initialize({
    required void Function(String? payload) onPayload,
  }) async {
    initializeCalls++;
    this.onPayload = onPayload;
  }

  @override
  Future<bool> requestPermission() async {
    requestCalls++;
    return permissionGranted;
  }

  @override
  Future<bool> notificationsEnabled() async {
    enabledCalls++;
    return enabled;
  }

  @override
  Future<void> createChannel() async {
    channelCalls++;
  }

  @override
  Future<void> show({
    required int id,
    required String title,
    required String body,
    required String payload,
  }) async {
    shown.add(<String, Object?>{
      'id': id,
      'title': title,
      'body': body,
      'payload': payload,
    });
  }

  @override
  Future<void> cancel(int id) async {
    cancelled.add(id);
  }

  @override
  Future<void> cancelAll() async {
    cancelAllCalls++;
  }

  @override
  Future<String?> launchPayload() async => launchPayloadValue;
}
