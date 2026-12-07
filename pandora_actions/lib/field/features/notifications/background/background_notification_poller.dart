import 'package:pandora_actions/core/errors/app_failure.dart';

import '../notification_repository.dart';
import 'background_notification_session.dart';
import 'background_notification_state_store.dart';

/// 稳定本地通知 id：服务端通知 id 对 0x7fffffff 取模。
int stableBackgroundNotificationId(int notificationId) =>
    notificationId % 0x7fffffff;

/// 只发布列表摘要、取消既有本地通知的端口。
///
/// 生产实现放在 WorkManager/本地通知文件中；轮询器不直接依赖插件，便于
/// 用真实分页语义做状态机测试。
abstract interface class BackgroundNotificationPresenter {
  Future<void> show(NotificationItem item, {required String ownerUserId});

  Future<void> cancel(int notificationId);

  Future<void> cancelAll();
}

/// 把前台已认证的 repository 包成后台读取边界。
///
/// 用于已登录会话自动建立基线及恢复未完成检查；后台 worker 始终使用
/// [BackgroundNotificationSession]，不会复用 UI 的 token 快照。
class ForegroundNotificationGateway implements BackgroundNotificationGateway {
  const ForegroundNotificationGateway(this.repository);
  final NotificationRepository repository;

  @override
  Future<T> withRepository<T>(
    Future<T> Function(NotificationRepository repository) action,
  ) async {
    try {
      return await action(repository);
    } on AppFailure catch (failure) {
      if (failure.kind == FailureKind.forbidden) {
        throw BackgroundNotificationStop(
          BackgroundNotificationStopReason.forbidden,
          failure,
        );
      }
      rethrow;
    }
  }
}

enum BackgroundNotificationPollStatus {
  /// 完成一次完整核对（可能没有新通知）。
  completed,

  /// 本轮预算耗尽，进度已持久化。
  incomplete,

  /// 本能力必须停止（会话/账号/权限边界）。
  stopped,

  /// 网络/TLS/错误响应；保留状态等待下一次调度。
  transientFailure,
}

class BackgroundNotificationPollResult {
  const BackgroundNotificationPollResult({
    required this.status,
    this.stopReason,
    this.published = 0,
    this.cancelled = 0,
  });

  final BackgroundNotificationPollStatus status;
  final BackgroundNotificationStopReason? stopReason;
  final int published;
  final int cancelled;

  bool get mustDisable =>
      status == BackgroundNotificationPollStatus.stopped &&
      stopReason != BackgroundNotificationStopReason.stateChanged;

  bool get completed => status == BackgroundNotificationPollStatus.completed;
}

enum _PollStep { advanced, restarted, inconsistent, complete }

/// 后台通知状态机。
///
/// 一次完整核对分 scan 与 verify 两阶段。scan 从 `scanNextPage` 前向读取并
/// 保存每页规范化表示；verify 从 `verifyNextPage` 重新条件读取并在表示相同
/// 时采用新鲜页。只有两阶段都完整且 `total`/页数/唯一 ID 数一致才发布或
/// 取消；失败、预算耗尽和表示变化只更新游标，不触碰已发布通知。
class BackgroundNotificationPoller {
  BackgroundNotificationPoller({
    required this.gateway,
    required this.stateStore,
    required this.presenter,
    required this.ownerUserId,
    required this.enableGeneration,
    required this.canPublish,
    this.pageSize = 20,
    this.requestBudget = 8,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final BackgroundNotificationGateway gateway;
  final BackgroundNotificationStateStore stateStore;
  final BackgroundNotificationPresenter presenter;
  final String ownerUserId;
  final int enableGeneration;
  final Future<bool> Function(BackgroundNotificationState state) canPublish;
  final int pageSize;
  final int requestBudget;
  final DateTime Function() _clock;

  /// 首次启用：普通完整 GET 建立基线，只记录已见，不发布历史。
  ///
  /// 基线本身必须完整且与 `total` 一致；不完整时抛出包级失败，不写状态、
  /// 不注册任务。调用方负责在成功后再注册 WorkManager。
  Future<BackgroundNotificationState> establishBaseline({
    Future<bool> Function()? canPersist,
  }) async {
    final pages = <int, BackgroundNotificationStoredPage>{};
    int? total;
    var page = 0;
    while (true) {
      final result = await gateway.withRepository(
        (repository) => repository.page(page, conditional: false),
      );
      final pageTotal = result.total;
      if (pageTotal == null || pageTotal < 0) {
        throw AppFailure.malformedResponse(developerDetail: '通知基线缺少合法 total。');
      }
      if (total == null) {
        total = pageTotal;
      } else if (total != pageTotal) {
        throw AppFailure.malformedResponse(
          developerDetail: '通知基线分页间 total 发生变化。',
        );
      }
      pages[page] = _pageFrom(result);
      final expected = _expectedPageCount(total);
      if (result.last) {
        if (page != expected - 1) {
          throw AppFailure.malformedResponse(
            developerDetail: '通知基线末页与 total 不一致。',
          );
        }
        break;
      }
      if (page + 1 >= expected) {
        throw AppFailure.malformedResponse(
          developerDetail: '通知基线页数与 total 不一致。',
        );
      }
      page++;
    }
    if (!_pagesAreComplete(pages, total)) {
      throw AppFailure.malformedResponse(
        developerDetail: '通知基线唯一 ID 数与 total 不一致。',
      );
    }
    final seen = <int>{
      for (final page in pages.values)
        for (final item in page.items) item.id,
    };
    final now = _clock().toUtc();
    final state = BackgroundNotificationState(
      ownerUserId: ownerUserId,
      enableGeneration: enableGeneration,
      enabled: false,
      baselineCompleted: true,
      seenIds: seen,
      lastCompletedAt: now,
      lastAttemptAt: now,
      pageSize: pageSize,
    );
    if (canPersist != null && !await canPersist()) {
      throw const BackgroundNotificationStop(
        BackgroundNotificationStopReason.stateChanged,
      );
    }
    await stateStore.write(state);
    return state;
  }

  /// 执行一轮受预算约束的后台检查；不读取通知详情。
  Future<BackgroundNotificationPollResult> poll() async {
    final initial = await stateStore.read(ownerUserId);
    if (initial == null ||
        !initial.enabled ||
        !initial.baselineCompleted ||
        initial.enableGeneration != enableGeneration) {
      return const BackgroundNotificationPollResult(
        status: BackgroundNotificationPollStatus.stopped,
        stopReason: BackgroundNotificationStopReason.stateChanged,
      );
    }
    final state = initial;
    state.lastAttemptAt = _clock().toUtc();
    if (state.idle) state.beginNewScan();
    var budget = requestBudget;
    try {
      while (budget > 0) {
        final _PollStep step;
        if (state.verifying) {
          step = await _verifyPage(state);
        } else if (state.scanning) {
          step = await _scanPage(state);
        } else {
          return await _commit(state);
        }
        budget--;
        await _saveIfCurrent(state);
        if (step == _PollStep.restarted) {
          // 表示变化或 total 变化不能在同一轮里无限重扫；丢弃旧进度，
          // 让下一次调度从第 0 页重新完整核对。
          state.resetProgress();
          state.beginNewScan();
          await _saveIfCurrent(state);
          return const BackgroundNotificationPollResult(
            status: BackgroundNotificationPollStatus.transientFailure,
          );
        }
        if (step == _PollStep.inconsistent) {
          state.resetProgress();
          await _saveIfCurrent(state);
          return const BackgroundNotificationPollResult(
            status: BackgroundNotificationPollStatus.transientFailure,
          );
        }
        if (step == _PollStep.complete) {
          return await _commit(state);
        }
      }
      await _saveIfCurrent(state);
      return const BackgroundNotificationPollResult(
        status: BackgroundNotificationPollStatus.incomplete,
      );
    } on BackgroundNotificationStop catch (stop) {
      return BackgroundNotificationPollResult(
        status: BackgroundNotificationPollStatus.stopped,
        stopReason: stop.reason,
      );
    } on AppFailure {
      try {
        await _saveIfCurrent(state);
      } on BackgroundNotificationStop catch (stop) {
        return BackgroundNotificationPollResult(
          status: BackgroundNotificationPollStatus.stopped,
          stopReason: stop.reason,
        );
      }
      return const BackgroundNotificationPollResult(
        status: BackgroundNotificationPollStatus.transientFailure,
      );
    }
  }

  Future<_PollStep> _scanPage(BackgroundNotificationState state) async {
    final page = state.scanNextPage!;
    final result = await gateway.withRepository(
      (repository) => repository.page(page, conditional: true),
    );
    final total = result.total;
    if (total == null || total < 0) {
      throw AppFailure.malformedResponse(developerDetail: '后台通知分页缺少合法 total。');
    }
    if (state.scanTotal == null) {
      state.scanTotal = total;
    } else if (state.scanTotal != total) {
      return _PollStep.restarted;
    }
    final expected = _expectedPageCount(total);
    if (page >= expected) return _PollStep.restarted;

    final stored = _pageFrom(result);
    if (result.notModified) {
      final saved = state.pages[page];
      // 新一轮/进程重启后的 scan 没有 pending 页，但服务端 304 已基于
      // 当前缓存重新验证该页；直接采用返回的当前表示。只有已有 pending
      // 页时才有必要比较，避免把合法 304 当成需要强制完整 GET 的变化。
      if (saved != null && !saved.sameRepresentation(stored)) {
        return _PollStep.restarted;
      }
    }
    state.pages[page] = stored;
    if (result.last) {
      if (page != expected - 1) return _PollStep.restarted;
      if (!_pagesAreComplete(state.pages, total)) {
        return _PollStep.inconsistent;
      }
      state.scanNextPage = null;
      state.verifyNextPage = 0;
      return _PollStep.advanced;
    }
    state.scanNextPage = page + 1;
    return _PollStep.advanced;
  }

  Future<_PollStep> _verifyPage(BackgroundNotificationState state) async {
    final page = state.verifyNextPage!;
    final total = state.scanTotal;
    final saved = state.pages[page];
    if (total == null || saved == null) return _PollStep.restarted;
    final expected = _expectedPageCount(total);
    if (page >= expected) return _PollStep.restarted;

    final result = await gateway.withRepository(
      (repository) => repository.page(page, conditional: true),
    );
    if (result.total != total) return _PollStep.restarted;
    final fresh = _pageFrom(result);
    if (result.notModified) {
      if (!saved.sameRepresentation(fresh)) return _PollStep.restarted;
    } else {
      if (!saved.sameRepresentation(fresh)) return _PollStep.restarted;
      state.pages[page] = fresh;
    }
    if (page == expected - 1) {
      if (!fresh.last) return _PollStep.restarted;
      if (!_pagesAreComplete(state.pages, total)) {
        return _PollStep.inconsistent;
      }
      state.verifyNextPage = null;
      return _PollStep.complete;
    }
    if (fresh.last) return _PollStep.restarted;
    state.verifyNextPage = page + 1;
    return _PollStep.advanced;
  }

  Future<BackgroundNotificationPollResult> _commit(
    BackgroundNotificationState state,
  ) async {
    final total = state.scanTotal;
    if (total == null || !_pagesAreComplete(state.pages, total)) {
      return const BackgroundNotificationPollResult(
        status: BackgroundNotificationPollStatus.transientFailure,
      );
    }
    final current = <int, BackgroundNotificationSnapshot>{
      for (final page in state.pages.values)
        for (final item in page.items) item.id: item,
    };
    if (current.length != total) {
      return const BackgroundNotificationPollResult(
        status: BackgroundNotificationPollStatus.transientFailure,
      );
    }

    final unseenRead = <int>[];
    final toPublish = <NotificationItem>[];
    for (final page in state.pages.values) {
      for (final item in page.items) {
        if (!state.seenIds.contains(item.id)) {
          if (item.unread) {
            toPublish.add(_toItem(item));
          } else {
            unseenRead.add(item.id);
          }
        }
      }
    }
    final cancellations = <int>[
      for (final id in state.publishedIds)
        if (!current.containsKey(id)) id,
    ];

    if (!await canPublish(state)) {
      return const BackgroundNotificationPollResult(
        status: BackgroundNotificationPollStatus.stopped,
        stopReason: BackgroundNotificationStopReason.stateChanged,
      );
    }

    var published = 0;
    var cancelled = 0;
    try {
      for (final id in unseenRead) {
        state.seenIds.add(id);
      }
      for (final item in toPublish) {
        if (!await canPublish(state)) {
          throw const BackgroundNotificationStop(
            BackgroundNotificationStopReason.stateChanged,
          );
        }
        await presenter.show(item, ownerUserId: ownerUserId);
        state.seenIds.add(item.id);
        state.publishedIds.add(item.id);
        published++;
        await _saveIfCurrent(state);
      }
      // 当前有效但仍存在的已发布通知保留（包括 readAt 变化）。
      for (final item in current.values) {
        if (state.seenIds.contains(item.id)) continue;
        state.seenIds.add(item.id);
      }
      for (final id in cancellations) {
        if (!await canPublish(state)) {
          throw const BackgroundNotificationStop(
            BackgroundNotificationStopReason.stateChanged,
          );
        }
        await presenter.cancel(stableBackgroundNotificationId(id));
        state.publishedIds.remove(id);
        cancelled++;
        await _saveIfCurrent(state);
      }
      state.resetProgress();
      state.lastCompletedAt = _clock().toUtc();
      await _saveIfCurrent(state);
      return BackgroundNotificationPollResult(
        status: BackgroundNotificationPollStatus.completed,
        published: published,
        cancelled: cancelled,
      );
    } on BackgroundNotificationStop catch (stop) {
      return BackgroundNotificationPollResult(
        status: BackgroundNotificationPollStatus.stopped,
        stopReason: stop.reason,
        published: published,
        cancelled: cancelled,
      );
    } on Object {
      try {
        await _saveIfCurrent(state);
      } on BackgroundNotificationStop catch (stop) {
        return BackgroundNotificationPollResult(
          status: BackgroundNotificationPollStatus.stopped,
          stopReason: stop.reason,
          published: published,
          cancelled: cancelled,
        );
      }
      return BackgroundNotificationPollResult(
        status: BackgroundNotificationPollStatus.transientFailure,
        published: published,
        cancelled: cancelled,
      );
    }
  }

  Future<void> _saveIfCurrent(BackgroundNotificationState state) async {
    final current = await stateStore.read(ownerUserId);
    if (current == null ||
        current.enableGeneration != state.enableGeneration ||
        current.enabled != state.enabled ||
        current.ownerUserId != state.ownerUserId) {
      throw const BackgroundNotificationStop(
        BackgroundNotificationStopReason.stateChanged,
      );
    }
    await stateStore.write(state);
  }

  BackgroundNotificationStoredPage _pageFrom(NotificationPageData data) =>
      BackgroundNotificationStoredPage(
        last: data.last,
        items: <BackgroundNotificationSnapshot>[
          for (final item in data.items)
            BackgroundNotificationSnapshot.fromItem(item),
        ],
      );

  NotificationItem _toItem(BackgroundNotificationSnapshot snapshot) =>
      NotificationItem(
        id: snapshot.id,
        title: snapshot.title,
        summary: snapshot.summary,
        occurredAt: snapshot.occurredAt,
        eventType: snapshot.eventType,
        resolution: snapshot.resolution,
        readAt: snapshot.readAt,
        processedAt: snapshot.processedAt,
        targetId: snapshot.targetId,
        targetType: snapshot.targetType,
        commentId: snapshot.commentId,
        requestId: snapshot.requestId,
        targetName: snapshot.targetName,
        processorName: snapshot.processorName,
        reason: snapshot.reason,
        canVisit: snapshot.canVisit,
        canProcess: snapshot.canProcess,
        availability: snapshot.availability,
      );

  int _expectedPageCount(int total) =>
      total <= 0 ? 1 : (total / pageSize).ceil();

  bool _pagesAreComplete(
    Map<int, BackgroundNotificationStoredPage> pages,
    int total,
  ) {
    final expected = _expectedPageCount(total);
    if (pages.length != expected) return false;
    final ids = <int>{};
    for (var page = 0; page < expected; page++) {
      final stored = pages[page];
      if (stored == null) return false;
      if (page == expected - 1) {
        if (!stored.last) return false;
      } else if (stored.last) {
        return false;
      }
      for (final item in stored.items) {
        ids.add(item.id);
      }
    }
    return ids.length == total;
  }
}
