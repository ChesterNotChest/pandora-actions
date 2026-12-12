import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:workmanager/workmanager.dart';

import 'package:pandora_actions/core/auth/session_store.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/runtime/client_endpoint.dart';

import '../../../navigation/field_routes.dart';
import '../notification_repository.dart';
import 'background_notification_poller.dart';
import 'background_notification_poll_lock.dart';
import 'background_notification_session.dart';
import 'background_notification_state_store.dart';

/// 唯一周期任务的固定标识。
const String backgroundNotificationUniqueName =
    'pandora.notifications.periodic';
const String backgroundNotificationTaskName = 'pandora.notifications.poll';
const Duration backgroundNotificationFrequency = Duration(minutes: 15);
const Duration foregroundNotificationFrequency = Duration(minutes: 1);
typedef BackgroundNotificationLock = Future<void Function()?> Function(
  String ownerUserId,
);
const String backgroundNotificationChannelId = 'work_updates';
const String backgroundNotificationChannelName = '工作通知';
const String backgroundNotificationChannelDescription = '后台检查发现的新工作通知';
const String backgroundNotificationIcon = 'ic_stat_notification';

/// 同一平台实例上的注册/取消顺序。前台只可能有一个唯一任务；id 相同的
/// 迟到 register 若排在 cancel 之后会复活任务，因此必须串行。
final Expando<Future<void>> _platformOperationChains = Expando<Future<void>>(
  'backgroundNotificationPlatformOperations',
);

Future<T> _serializePlatformOperation<T>(
  BackgroundNotificationPlatform platform,
  Future<T> Function() operation,
) {
  final previous = _platformOperationChains[platform] ?? Future<void>.value();
  final completer = Completer<T>();
  final next = previous.then((_) async {
    try {
      completer.complete(await operation());
    } on Object catch (error, stackTrace) {
      completer.completeError(error, stackTrace);
    }
  });
  _platformOperationChains[platform] = next.then(
    (_) {},
    onError: (Object _, StackTrace _) {},
  );
  return completer.future;
}

bool shouldInitializeAndroidBackgroundNotifications({
  required bool isWeb,
  required TargetPlatform platform,
}) => !isWeb && platform == TargetPlatform.android;

/// WorkManager 的窄适配层，便于测试断言注册参数。
abstract interface class BackgroundWorkmanagerDriver {
  Future<void> initialize(Function callbackDispatcher);

  Future<void> registerPeriodicTask({
    required String uniqueName,
    required String taskName,
    required Duration frequency,
    required Constraints constraints,
    required ExistingPeriodicWorkPolicy existingWorkPolicy,
    required Map<String, dynamic> inputData,
  });

  Future<void> cancelByUniqueName(String uniqueName);
}

class RealBackgroundWorkmanagerDriver implements BackgroundWorkmanagerDriver {
  const RealBackgroundWorkmanagerDriver();

  @override
  Future<void> initialize(Function callbackDispatcher) =>
      Workmanager().initialize(callbackDispatcher);

  @override
  Future<void> registerPeriodicTask({
    required String uniqueName,
    required String taskName,
    required Duration frequency,
    required Constraints constraints,
    required ExistingPeriodicWorkPolicy existingWorkPolicy,
    required Map<String, dynamic> inputData,
  }) => Workmanager().registerPeriodicTask(
    uniqueName,
    taskName,
    frequency: frequency,
    constraints: constraints,
    existingWorkPolicy: existingWorkPolicy,
    inputData: inputData,
  );

  @override
  Future<void> cancelByUniqueName(String uniqueName) =>
      Workmanager().cancelByUniqueName(uniqueName);
}

/// 本地通知插件的窄适配层。
abstract interface class BackgroundLocalNotificationsDriver {
  Future<void> initialize({required void Function(String? payload) onPayload});

  Future<bool> requestPermission();

  Future<bool> notificationsEnabled();

  Future<void> createChannel();

  Future<void> show({
    required int id,
    required String title,
    required String body,
    required String payload,
  });

  Future<void> cancel(int id);

  Future<void> cancelAll();

  Future<String?> launchPayload();
}

class RealBackgroundLocalNotificationsDriver
    implements BackgroundLocalNotificationsDriver {
  RealBackgroundLocalNotificationsDriver({
    FlutterLocalNotificationsPlugin? plugin,
  }) : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;

  @override
  Future<void> initialize({
    required void Function(String? payload) onPayload,
  }) async {
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings(backgroundNotificationIcon),
      ),
      onDidReceiveNotificationResponse: (response) =>
          onPayload(response.payload),
    );
  }

  @override
  Future<bool> requestPermission() async {
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    return await android?.requestNotificationsPermission() ?? false;
  }

  @override
  Future<bool> notificationsEnabled() async {
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    return await android?.areNotificationsEnabled() ?? false;
  }

  @override
  Future<void> createChannel() async {
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await android?.createNotificationChannel(
      const AndroidNotificationChannel(
        backgroundNotificationChannelId,
        backgroundNotificationChannelName,
        description: backgroundNotificationChannelDescription,
        importance: Importance.defaultImportance,
      ),
    );
  }

  @override
  Future<void> show({
    required int id,
    required String title,
    required String body,
    required String payload,
  }) => _plugin.show(
    id: id,
    title: title,
    body: body,
    payload: payload,
    notificationDetails: const NotificationDetails(
      android: AndroidNotificationDetails(
        backgroundNotificationChannelId,
        backgroundNotificationChannelName,
        icon: backgroundNotificationIcon,
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
      ),
    ),
  );

  @override
  Future<void> cancel(int id) => _plugin.cancel(id: id);

  @override
  Future<void> cancelAll() => _plugin.cancelAll();

  @override
  Future<String?> launchPayload() async {
    final details = await _plugin.getNotificationAppLaunchDetails();
    if (details == null || !details.didNotificationLaunchApp) return null;
    return details.notificationResponse?.payload;
  }
}

/// 后台通知平台端口：调度、权限、渠道与发布/取消。
abstract interface class BackgroundNotificationPlatform
    implements BackgroundNotificationPresenter {
  Future<void> initialize({required void Function(String? payload) onPayload});

  Future<void> initializeWorkmanager(Function callbackDispatcher);

  Future<bool> requestPermission();

  Future<bool> notificationsEnabled();

  Future<String?> launchPayload();

  Future<void> registerPeriodic({
    required String apiBaseUrl,
    required String ownerUserId,
    required int enableGeneration,
  });

  Future<void> cancelPeriodic();
}

class AndroidBackgroundNotificationPlatform
    implements BackgroundNotificationPlatform {
  AndroidBackgroundNotificationPlatform({
    BackgroundWorkmanagerDriver? workmanager,
    BackgroundLocalNotificationsDriver? notifications,
  }) : _workmanager = workmanager ?? const RealBackgroundWorkmanagerDriver(),
       _notifications =
           notifications ?? RealBackgroundLocalNotificationsDriver();

  final BackgroundWorkmanagerDriver _workmanager;
  final BackgroundLocalNotificationsDriver _notifications;
  bool _initialized = false;

  /// 唯一生产实例；测试可构造独立实例。
  static final AndroidBackgroundNotificationPlatform instance =
      AndroidBackgroundNotificationPlatform();

  @override
  Future<void> initialize({
    required void Function(String? payload) onPayload,
  }) async {
    if (_initialized) return;
    await _notifications.initialize(onPayload: onPayload);
    await _notifications.createChannel();
    _initialized = true;
  }

  @override
  Future<void> initializeWorkmanager(Function callbackDispatcher) =>
      _workmanager.initialize(callbackDispatcher);

  @override
  Future<bool> requestPermission() => _notifications.requestPermission();

  @override
  Future<bool> notificationsEnabled() => _notifications.notificationsEnabled();

  @override
  Future<String?> launchPayload() => _notifications.launchPayload();

  @override
  Future<void> registerPeriodic({
    required String apiBaseUrl,
    required String ownerUserId,
    required int enableGeneration,
  }) => _workmanager.registerPeriodicTask(
    uniqueName: backgroundNotificationUniqueName,
    taskName: backgroundNotificationTaskName,
    frequency: backgroundNotificationFrequency,
    constraints: Constraints(networkType: NetworkType.connected),
    existingWorkPolicy: ExistingPeriodicWorkPolicy.update,
    inputData: <String, dynamic>{
      'apiBaseUrl': apiBaseUrl,
      'ownerUserId': ownerUserId,
      'enableGeneration': enableGeneration,
    },
  );

  @override
  Future<void> cancelPeriodic() =>
      _workmanager.cancelByUniqueName(backgroundNotificationUniqueName);

  @override
  Future<void> show(NotificationItem item, {required String ownerUserId}) =>
      _notifications.show(
        id: stableBackgroundNotificationId(item.id),
        title: item.title,
        body: item.summary,
        payload: '$ownerUserId:${item.id}',
      );

  @override
  Future<void> cancel(int notificationId) =>
      _notifications.cancel(notificationId);

  @override
  Future<void> cancelAll() => _notifications.cancelAll();
}

/// 一条通知点击目标。payload 只携带发布账号和服务端通知 id。
class BackgroundNotificationTapTarget {
  const BackgroundNotificationTapTarget({
    required this.ownerUserId,
    required this.notificationId,
  });

  final String ownerUserId;
  final int notificationId;

  String get location => '${FieldRoutes.notifications}/$notificationId';

  static BackgroundNotificationTapTarget? tryParse(String? payload) {
    if (payload == null) return null;
    final index = payload.lastIndexOf(':');
    if (index <= 0 || index == payload.length - 1) return null;
    final owner = payload.substring(0, index);
    final id = int.tryParse(payload.substring(index + 1));
    if (owner.isEmpty || id == null || id <= 0) return null;
    return BackgroundNotificationTapTarget(
      ownerUserId: owner,
      notificationId: id,
    );
  }
}

/// 冷/热启动共用的待消费 payload 链。
///
/// session 尚未恢复时保留；恢复后账号不符、payload 非法或仍无会话才丢弃。
class BackgroundNotificationTaps extends ChangeNotifier {
  BackgroundNotificationTaps();

  static final BackgroundNotificationTaps instance =
      BackgroundNotificationTaps();

  String? _pending;

  String? get pendingPayload => _pending;

  void hold(String? payload) {
    if (payload == null || payload.isEmpty) return;
    _pending = payload;
    notifyListeners();
  }

  void clear() {
    if (_pending == null) return;
    _pending = null;
    notifyListeners();
  }

  /// 返回一次可消费目标；不满足账号/恢复条件时按规则保留或丢弃。
  BackgroundNotificationTapTarget? consume({
    required String? currentUserId,
    required bool sessionRestored,
  }) {
    final payload = _pending;
    if (payload == null) return null;
    final target = BackgroundNotificationTapTarget.tryParse(payload);
    if (target == null) {
      clear();
      return null;
    }
    if (currentUserId == null) {
      if (sessionRestored) clear();
      return null;
    }
    if (target.ownerUserId != currentUserId) {
      clear();
      return null;
    }
    clear();
    return target;
  }
}

/// 入口级初始化、后台任务与账号生命周期收口。
class BackgroundNotifications {
  const BackgroundNotifications._();

  static BackgroundNotificationPlatform platform =
      AndroidBackgroundNotificationPlatform.instance;
  static BackgroundNotificationTaps taps = BackgroundNotificationTaps.instance;
  static BackgroundNotificationStateStore stateStore =
      const BackgroundNotificationStateStore();

  /// 只在 Android 初始化插件与 WorkManager；启动失败不能让 APP 无法使用。
  static Future<void> bootstrapMain({
    bool isWeb = kIsWeb,
    TargetPlatform? platformName,
    BackgroundNotificationPlatform? notificationPlatform,
  }) async {
    if (!shouldInitializeAndroidBackgroundNotifications(
      isWeb: isWeb,
      platform: platformName ?? defaultTargetPlatform,
    )) {
      return;
    }
    final target = notificationPlatform ?? platform;
    try {
      await target.initialize(onPayload: taps.hold);
    } on Object catch (error, stackTrace) {
      _report('本地通知初始化失败', error, stackTrace);
    }
    try {
      await target.initializeWorkmanager(callbackDispatcher);
    } on Object catch (error, stackTrace) {
      _report('WorkManager 初始化失败', error, stackTrace);
    }
    try {
      taps.hold(await target.launchPayload());
    } on Object catch (error, stackTrace) {
      _report('读取通知冷启动 payload 失败', error, stackTrace);
    }
  }

  /// 退出/换号/权限撤销时取消任务、通知与本账号状态。
  static Future<void> stopAndClear({
    required String? ownerUserId,
    BackgroundNotificationPlatform? notificationPlatform,
    BackgroundNotificationStateStore? store,
    VoidCallback? clearConditionalCache,
  }) async {
    final target = notificationPlatform ?? platform;
    final state = store ?? stateStore;
    try {
      await _serializePlatformOperation(target, target.cancelPeriodic);
    } on Object catch (error, stackTrace) {
      _report('取消后台通知任务失败', error, stackTrace);
    }
    try {
      await target.cancelAll();
    } on Object catch (error, stackTrace) {
      _report('取消本地通知失败', error, stackTrace);
    }
    if (ownerUserId != null) {
      try {
        await state.clear(ownerUserId);
      } on Object catch (error, stackTrace) {
        _report('清理后台通知状态失败', error, stackTrace);
      }
    }
    clearConditionalCache?.call();
    taps.clear();
  }

  /// 会话变更：只有用户确实变化/退出才清理，静默换 access 不取消任务。
  static Future<void> onSessionChanged({
    required String? previousUserId,
    required String? nextUserId,
    BackgroundNotificationPlatform? notificationPlatform,
    BackgroundNotificationStateStore? store,
    VoidCallback? clearConditionalCache,
  }) async {
    if (previousUserId == null || previousUserId == nextUserId) return;
    final release = await _waitForBackgroundNotificationLock(previousUserId);
    try {
      await stopAndClear(
        ownerUserId: previousUserId,
        notificationPlatform: notificationPlatform,
        store: store,
        clearConditionalCache: clearConditionalCache,
      );
    } finally {
      release();
    }
  }

  static void _report(String message, Object error, StackTrace stackTrace) {
    debugPrint('$message: $error');
  }

  /// 为已登录会话创建后台协调器，不依赖任何页面入口。
  static BackgroundNotificationSessionCoordinator? createSessionCoordinator({
    required NotificationRepository repository,
    required String? ownerUserId,
    required String? apiBaseUrl,
    BackgroundNotificationPlatform? notificationPlatform,
    BackgroundNotificationStateStore? store,
    DateTime Function()? clock,
    VoidCallback? clearConditionalCache,
    String? Function()? currentOwnerUserId,
  }) {
    if (ownerUserId == null || ownerUserId.isEmpty) return null;
    return BackgroundNotificationSessionCoordinator(
      platform: notificationPlatform ?? platform,
      stateStore: store ?? stateStore,
      repository: repository,
      ownerUserId: ownerUserId,
      apiBaseUrl: apiBaseUrl,
      clock: clock,
      clearConditionalCache: clearConditionalCache,
      currentOwnerUserId: currentOwnerUserId,
    );
  }
}

/// 顶层 WorkManager 入口：只初始化本地通知插件后执行一个后台任务。
@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    return executeBackgroundNotificationTask(task, inputData);
  });
}

/// 后台执行体；测试可直接调用，生产由 [callbackDispatcher] 进入。
Future<bool> executeBackgroundNotificationTask(
  String task,
  Map<String, dynamic>? inputData, {
  BackgroundNotificationPlatform? notificationPlatform,
  BackgroundNotificationStateStore? store,
  SessionStore sessionStore = const SecureSessionStore(),
  BackgroundNotificationLock acquireLock = tryBackgroundNotificationLock,
  Future<BackgroundNotificationSession?> Function({
    required Uri apiBaseUrl,
    required String ownerUserId,
    required int enableGeneration,
  })?
  sessionFactory,
}) async {
  if (task != backgroundNotificationTaskName) return true;
  final target = notificationPlatform ?? BackgroundNotifications.platform;
  final stateStore = store ?? BackgroundNotifications.stateStore;
  final apiRaw = inputData?['apiBaseUrl'];
  final owner = inputData?['ownerUserId'];
  final generation = inputData?['enableGeneration'];
  if (apiRaw is! String || owner is! String || generation is! int) {
    return false;
  }
  final apiBaseUrl = Uri.tryParse(apiRaw);
  if (apiBaseUrl == null ||
      (apiBaseUrl.scheme != 'http' && apiBaseUrl.scheme != 'https') ||
      apiBaseUrl.host.isEmpty) {
    return false;
  }
  final release = await acquireLock(owner);
  if (release == null) return true;
  try {
    try {
      await target.initialize(onPayload: (_) {});
    } on Object {
      return false;
    }
    try {
      if (!await target.notificationsEnabled()) {
        if (await _ownsCurrentCapability(
          ownerUserId: owner,
          enableGeneration: generation,
          sessionStore: sessionStore,
          stateStore: stateStore,
        )) {
          await BackgroundNotifications.stopAndClear(
            ownerUserId: owner,
            notificationPlatform: target,
            store: stateStore,
          );
        }
        return true;
      }
    } on Object {
      return false;
    }

    BackgroundNotificationSession? session;
    try {
      if (sessionFactory != null) {
        session = await sessionFactory(
          apiBaseUrl: apiBaseUrl,
          ownerUserId: owner,
          enableGeneration: generation,
        );
      } else {
        session = await BackgroundNotificationSession.open(
          apiBaseUrl: apiBaseUrl,
          ownerUserId: owner,
          enableGeneration: generation,
          store: sessionStore,
        );
      }
    } on BackgroundNotificationStop {
      if (await _ownsCurrentCapability(
        ownerUserId: owner,
        enableGeneration: generation,
        sessionStore: sessionStore,
        stateStore: stateStore,
      )) {
        await BackgroundNotifications.stopAndClear(
          ownerUserId: owner,
          notificationPlatform: target,
          store: stateStore,
        );
      }
      return true;
    }
    if (session == null) {
      if (await _ownsCurrentCapability(
        ownerUserId: owner,
        enableGeneration: generation,
        sessionStore: sessionStore,
        stateStore: stateStore,
      )) {
        await BackgroundNotifications.stopAndClear(
          ownerUserId: owner,
          notificationPlatform: target,
          store: stateStore,
        );
      }
      return true;
    }

    final currentSession = session;
    final poller = BackgroundNotificationPoller(
      gateway: currentSession,
      stateStore: stateStore,
      presenter: target,
      ownerUserId: owner,
      enableGeneration: generation,
      canPublish: (state) async {
        final durable = await stateStore.read(owner);
        return durable != null &&
            durable.enableGeneration == generation &&
            durable.enabled &&
            await currentSession.verifyOwner();
      },
    );
    try {
      final result = await poller.poll();
      if (result.mustDisable &&
          await _ownsCurrentCapability(
            ownerUserId: owner,
            enableGeneration: generation,
            sessionStore: sessionStore,
            stateStore: stateStore,
          )) {
        await BackgroundNotifications.stopAndClear(
          ownerUserId: owner,
          notificationPlatform: target,
          store: stateStore,
        );
      }
      return true;
    } on Object catch (error, stackTrace) {
      BackgroundNotifications._report('后台通知检查失败', error, stackTrace);
      return false;
    } finally {
      currentSession.dispose();
    }
  } finally {
    release();
  }
}

/// 旧 worker 的清理闸门：只有持久会话仍是该账号（或已无会话）且当前账号
/// 状态仍属于同一 enableGeneration 时才允许取消唯一任务/本地通知。
///
/// 一个旧 A 回调不能因为 `Session.open` 发现当前是 B 就取消 B 刚注册的任务。
Future<bool> _ownsCurrentCapability({
  required String ownerUserId,
  required int enableGeneration,
  required SessionStore sessionStore,
  required BackgroundNotificationStateStore stateStore,
}) async {
  try {
    final session = await sessionStore.read(ClientEndpoint.field);
    if (session != null && session.user.id != ownerUserId) return false;
    final state = await stateStore.read(ownerUserId);
    return state != null &&
        state.enabled &&
        state.enableGeneration == enableGeneration;
  } on Object {
    return false;
  }
}

Future<void Function()> _waitForBackgroundNotificationLock(String owner) async {
  while (true) {
    final release = await tryBackgroundNotificationLock(owner);
    if (release != null) return release;
    await Future<void>.delayed(const Duration(milliseconds: 250));
  }
}

/// 随登录会话运行；只有系统权限请求，不暴露应用内开关或页面状态。
class BackgroundNotificationSessionCoordinator {
  BackgroundNotificationSessionCoordinator({
    required this.platform,
    required this.stateStore,
    required this.repository,
    required this.ownerUserId,
    required this.apiBaseUrl,
    this.clock,
    this.clearConditionalCache,
    this.currentOwnerUserId,
    this.acquireLock = tryBackgroundNotificationLock,
  });

  final BackgroundNotificationPlatform platform;
  final BackgroundNotificationStateStore stateStore;
  final NotificationRepository repository;
  final String ownerUserId;
  final String? apiBaseUrl;
  final DateTime Function()? clock;
  final VoidCallback? clearConditionalCache;
  final String? Function()? currentOwnerUserId;
  final BackgroundNotificationLock acquireLock;
  Timer? _lockRetry;
  bool _foregroundPaused = false;
  bool _busy = false;
  bool _enabled = false;
  bool _disposed = false;
  bool _registrationInFlight = false;
  int _intent = 0;
  int _generation = 0;

  bool get enabled => _enabled;
  bool get busy => _busy;
  bool _current(int intent) =>
      !_disposed &&
      intent == _intent &&
      (currentOwnerUserId == null || currentOwnerUserId!() == ownerUserId);

  BackgroundNotificationPoller _poller() => BackgroundNotificationPoller(
    gateway: ForegroundNotificationGateway(repository),
    stateStore: stateStore,
    presenter: platform,
    ownerUserId: ownerUserId,
    enableGeneration: _generation,
    clock: clock,
    canPublish: (state) async {
      if (!_current(_intent)) return false;
      final durable = await stateStore.read(ownerUserId);
      return durable != null &&
          durable.enabled &&
          durable.enableGeneration == state.enableGeneration;
    },
  );

  /// 登录成功或恢复会话后调用，首次只请求一次系统权限。
  Future<void> start({
    bool requestPermission = true,
    bool checkNow = false,
  }) async {
    if (_busy ||
        (checkNow && _foregroundPaused) ||
        !_current(_intent) ||
        apiBaseUrl == null ||
        apiBaseUrl!.isEmpty) {
      return;
    }
    final intent = ++_intent;
    _busy = true;
    void Function()? release;
    try {
      var allowed = await platform.notificationsEnabled();
      if (!_current(intent)) return;
      if (!allowed &&
          requestPermission &&
          !await stateStore.permissionRequested()) {
        if (!_current(intent)) return;
        await stateStore.markPermissionRequested();
        if (!_current(intent)) return;
        allowed = await platform.requestPermission();
        if (!_current(intent)) return;
        allowed = allowed && await platform.notificationsEnabled();
      }
      if (!_current(intent)) return;
      release = await acquireLock(ownerUserId);
      if (!_current(intent) || (checkNow && _foregroundPaused)) return;
      if (release == null) {
        _lockRetry?.cancel();
        _lockRetry = Timer(const Duration(milliseconds: 250), () {
          if (_current(intent) && !_foregroundPaused) {
            unawaited(start(requestPermission: false, checkNow: checkNow));
          }
        });
        return;
      }
      var state = await stateStore.read(ownerUserId);
      if (!_current(intent)) return;
      if (!allowed) {
        if (_enabled || state != null) await _stopLocked();
        return;
      }
      if (state?.baselineCompleted == true) {
        _generation = state!.enableGeneration;
        if (_enabled && state.enabled) {
          // 网络失败或预算耗尽留下的进度，前台恢复只补偿一轮。
          if (checkNow) {
            final result = await _poller().poll();
            if (_current(intent) && result.mustDisable) await _stopLocked();
          }
          return;
        }
      } else {
        _generation = (clock ?? DateTime.now)().microsecondsSinceEpoch;
        state = await _poller().establishBaseline(
          canPersist: () async => _current(intent),
        );
      }
      if (!_current(intent)) return;
      _registrationInFlight = true;
      try {
        await _serializePlatformOperation(platform, () async {
          if (!_current(intent)) return;
          await platform.registerPeriodic(
            apiBaseUrl: apiBaseUrl!,
            ownerUserId: ownerUserId,
            enableGeneration: _generation,
          );
        });
      } finally {
        _registrationInFlight = false;
      }
      if (!_current(intent)) return;
      state.enabled = true;
      await stateStore.write(state);
      if (!_current(intent)) return;
      _enabled = true;
      if (checkNow) {
        final result = await _poller().poll();
        if (_current(intent) && result.mustDisable) await _stopLocked();
      }
    } on BackgroundNotificationStop catch (stopReason) {
      if (_current(intent) &&
          stopReason.reason != BackgroundNotificationStopReason.stateChanged) {
        if (release != null) await _stopLocked();
      }
    } on AppFailure catch (failure) {
      if (_current(intent) && failure.kind == FailureKind.forbidden) {
        if (release != null) await _stopLocked();
      }
      BackgroundNotifications._report(
        '后台通知自动启动失败',
        failure,
        StackTrace.current,
      );
    } on Object catch (error, stackTrace) {
      BackgroundNotifications._report('后台通知自动启动失败', error, stackTrace);
    } finally {
      release?.call();
      _busy = false;
    }
  }

  Future<void> resume() {
    allowForeground();
    return start(requestPermission: false, checkNow: true);
  }

  void allowForeground() => _foregroundPaused = false;

  void pauseForeground() {
    _foregroundPaused = true;
    _lockRetry?.cancel();
    _lockRetry = null;
  }

  Future<void> stop() async {
    _intent++;
    pauseForeground();
    final release = await _waitForBackgroundNotificationLock(ownerUserId);
    try {
      await _stopLocked();
    } finally {
      release();
    }
  }

  Future<void> _stopLocked() async {
    _intent++;
    _enabled = false;
    final cancel = _serializePlatformOperation(
      platform,
      platform.cancelPeriodic,
    );
    if (_registrationInFlight) {
      unawaited(cancel.then((_) {}, onError: (Object _, StackTrace _) {}));
    } else {
      try {
        await cancel;
      } on Object catch (error, stackTrace) {
        BackgroundNotifications._report('取消后台通知任务失败', error, stackTrace);
      }
    }
    try {
      await platform.cancelAll();
    } on Object catch (error, stackTrace) {
      BackgroundNotifications._report('取消本地通知失败', error, stackTrace);
    }
    try {
      await stateStore.clear(ownerUserId);
    } on Object catch (error, stackTrace) {
      BackgroundNotifications._report('清理后台通知状态失败', error, stackTrace);
    }
    clearConditionalCache?.call();
    BackgroundNotifications.taps.clear();
  }

  /// 销毁前台协调器不撤销已注册的后台工作。
  void dispose() {
    _disposed = true;
    pauseForeground();
    _intent++;
  }
}
