import 'dart:convert';

import 'package:pandora_actions/core/auth/session_store.dart';

import '../notification_repository.dart';

/// WorkManager 后台通知使用的账号命名空间状态键。
///
/// 状态只保存服务端通知摘要与进度，不保存凭据；凭据仍由
/// `SecureSessionStore` 独占。键包含用户 id，换号时不会读到旧账号状态。
const String backgroundNotificationStateKeyPrefix =
    'pandora.background_notifications.v1';

String backgroundNotificationStateKey(String ownerUserId) =>
    '$backgroundNotificationStateKeyPrefix.$ownerUserId';

/// 单条通知的规范化摘要。
///
/// 只为跨轮恢复/表示比较保存列表已有字段，不请求详情，也不新增通知模型。
class BackgroundNotificationSnapshot {
  const BackgroundNotificationSnapshot({
    required this.id,
    required this.title,
    required this.summary,
    required this.occurredAt,
    required this.eventType,
    required this.resolution,
    required this.availability,
    required this.canVisit,
    required this.canProcess,
    this.readAt,
    this.processedAt,
    this.targetId,
    this.targetType,
    this.commentId,
    this.requestId,
    this.targetName,
    this.processorName,
    this.reason,
  });

  factory BackgroundNotificationSnapshot.fromItem(NotificationItem item) =>
      BackgroundNotificationSnapshot(
        id: item.id,
        title: item.title,
        summary: item.summary,
        occurredAt: item.occurredAt.toUtc(),
        eventType: item.eventType,
        resolution: item.resolution,
        availability: item.availability,
        canVisit: item.canVisit,
        canProcess: item.canProcess,
        readAt: item.readAt?.toUtc(),
        processedAt: item.processedAt?.toUtc(),
        targetId: item.targetId,
        targetType: item.targetType,
        commentId: item.commentId,
        requestId: item.requestId,
        targetName: item.targetName,
        processorName: item.processorName,
        reason: item.reason,
      );

  static BackgroundNotificationSnapshot? tryFromJson(Object? value) {
    if (value is! Map) return null;
    final map = <String, Object?>{
      for (final entry in value.entries) entry.key.toString(): entry.value,
    };
    final id = map['id'];
    final occurredAt = _date(map['occurredAt']);
    final title = map['title'];
    final summary = map['summary'];
    final eventType = map['eventType'];
    final resolution = map['resolution'];
    final availability = map['availability'];
    if (id is! int ||
        occurredAt == null ||
        title is! String ||
        summary is! String ||
        eventType is! String ||
        resolution is! String ||
        availability is! String) {
      return null;
    }
    return BackgroundNotificationSnapshot(
      id: id,
      title: title,
      summary: summary,
      occurredAt: occurredAt,
      eventType: eventType,
      resolution: resolution,
      availability: availability,
      canVisit: map['canVisit'] == true,
      canProcess: map['canProcess'] == true,
      readAt: _date(map['readAt']),
      processedAt: _date(map['processedAt']),
      targetId: _int(map['targetId']),
      targetType: _string(map['targetType']),
      commentId: _int(map['commentId']),
      requestId: _int(map['requestId']),
      targetName: _string(map['targetName']),
      processorName: _string(map['processorName']),
      reason: _string(map['reason']),
    );
  }

  final int id;
  final String title, summary, eventType, resolution, availability;
  final DateTime occurredAt;
  final DateTime? readAt, processedAt;
  final int? targetId, commentId, requestId;
  final String? targetType, targetName, processorName, reason;
  final bool canVisit, canProcess;

  bool get unread => readAt == null;

  Map<String, Object?> toJson() => <String, Object?>{
    'id': id,
    'title': title,
    'summary': summary,
    'occurredAt': occurredAt.toUtc().toIso8601String(),
    'eventType': eventType,
    'resolution': resolution,
    'availability': availability,
    'canVisit': canVisit,
    'canProcess': canProcess,
    if (readAt != null) 'readAt': readAt!.toUtc().toIso8601String(),
    if (processedAt != null)
      'processedAt': processedAt!.toUtc().toIso8601String(),
    if (targetId != null) 'targetId': targetId,
    if (targetType != null) 'targetType': targetType,
    if (commentId != null) 'commentId': commentId,
    if (requestId != null) 'requestId': requestId,
    if (targetName != null) 'targetName': targetName,
    if (processorName != null) 'processorName': processorName,
    if (reason != null) 'reason': reason,
  };

  Map<String, Object?> canonical() => toJson();

  @override
  bool operator ==(Object other) =>
      other is BackgroundNotificationSnapshot &&
      jsonEncode(canonical()) == jsonEncode(other.canonical());

  @override
  int get hashCode => jsonEncode(canonical()).hashCode;

  static DateTime? _date(Object? value) {
    if (value is! String || value.isEmpty) return null;
    return DateTime.tryParse(value)?.toUtc();
  }

  static int? _int(Object? value) => value is int ? value : null;
  static String? _string(Object? value) => value is String ? value : null;
}

/// 完整分页中的一页。`last` 也参与保守比较：末页位置变化同样意味着表示变化。
class BackgroundNotificationStoredPage {
  const BackgroundNotificationStoredPage({
    required this.last,
    required this.items,
  });

  final bool last;
  final List<BackgroundNotificationSnapshot> items;

  static BackgroundNotificationStoredPage? tryFromJson(Object? value) {
    if (value is! Map) return null;
    final rawItems = value['items'];
    if (rawItems is! List || value['last'] is! bool) return null;
    final items = <BackgroundNotificationSnapshot>[];
    for (final raw in rawItems) {
      final item = BackgroundNotificationSnapshot.tryFromJson(raw);
      if (item == null) return null;
      items.add(item);
    }
    return BackgroundNotificationStoredPage(
      last: value['last'] as bool,
      items: items,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'last': last,
    'items': <Object?>[for (final item in items) item.toJson()],
  };

  bool sameRepresentation(BackgroundNotificationStoredPage other) {
    if (last != other.last || items.length != other.items.length) return false;
    for (var i = 0; i < items.length; i++) {
      if (items[i] != other.items[i]) return false;
    }
    return true;
  }
}

/// 一个账号的持久检查状态。
///
/// `pages` 是按页保存的待复核完整表示；scan/verify 各自只保存下一位置，
/// 因此单轮预算耗尽不会从零重放旧页。
class BackgroundNotificationState {
  BackgroundNotificationState({
    required this.ownerUserId,
    required this.enableGeneration,
    this.enabled = false,
    this.baselineCompleted = false,
    Set<int>? seenIds,
    Set<int>? publishedIds,
    this.scanNextPage,
    this.verifyNextPage,
    this.scanTotal,
    Map<int, BackgroundNotificationStoredPage>? pages,
    this.lastCompletedAt,
    this.lastAttemptAt,
    this.pageSize = 20,
  }) : seenIds = seenIds ?? <int>{},
       publishedIds = publishedIds ?? <int>{},
       pages = pages ?? <int, BackgroundNotificationStoredPage>{};

  final String ownerUserId;
  final int enableGeneration;
  bool enabled;
  bool baselineCompleted;
  final Set<int> seenIds;
  final Set<int> publishedIds;

  /// 前向扫描下一待读页；null 表示尚未开始或已完成转入复核。
  int? scanNextPage;

  /// 完成前复核下一待读页；null 表示当前不在复核阶段。
  int? verifyNextPage;
  int? scanTotal;
  final Map<int, BackgroundNotificationStoredPage> pages;
  DateTime? lastCompletedAt;
  DateTime? lastAttemptAt;
  final int pageSize;

  int get expectedPageCount {
    final total = scanTotal;
    if (total == null) return 0;
    if (total <= 0) return 1;
    return (total / pageSize).ceil();
  }

  bool get scanning => scanNextPage != null;
  bool get verifying => verifyNextPage != null;
  bool get idle => scanNextPage == null && verifyNextPage == null;

  void beginNewScan() {
    scanNextPage = 0;
    verifyNextPage = null;
    scanTotal = null;
    pages.clear();
  }

  void resetProgress() {
    scanNextPage = null;
    verifyNextPage = null;
    scanTotal = null;
    pages.clear();
  }

  bool get hasPendingProgress =>
      scanNextPage != null || verifyNextPage != null || scanTotal != null;

  BackgroundNotificationState copy() => BackgroundNotificationState(
    ownerUserId: ownerUserId,
    enableGeneration: enableGeneration,
    enabled: enabled,
    baselineCompleted: baselineCompleted,
    seenIds: <int>{...seenIds},
    publishedIds: <int>{...publishedIds},
    scanNextPage: scanNextPage,
    verifyNextPage: verifyNextPage,
    scanTotal: scanTotal,
    pages: <int, BackgroundNotificationStoredPage>{...pages},
    lastCompletedAt: lastCompletedAt,
    lastAttemptAt: lastAttemptAt,
    pageSize: pageSize,
  );

  Map<String, Object?> toJson() => <String, Object?>{
    'ownerUserId': ownerUserId,
    'enableGeneration': enableGeneration,
    'enabled': enabled,
    'baselineCompleted': baselineCompleted,
    'seenIds': <int>[...seenIds]..sort(),
    'publishedIds': <int>[...publishedIds]..sort(),
    if (scanNextPage != null) 'scanNextPage': scanNextPage,
    if (verifyNextPage != null) 'verifyNextPage': verifyNextPage,
    if (scanTotal != null) 'scanTotal': scanTotal,
    'pages': <String, Object?>{
      for (final entry in pages.entries) '${entry.key}': entry.value.toJson(),
    },
    if (lastCompletedAt != null)
      'lastCompletedAt': lastCompletedAt!.toUtc().toIso8601String(),
    if (lastAttemptAt != null)
      'lastAttemptAt': lastAttemptAt!.toUtc().toIso8601String(),
    'pageSize': pageSize,
  };

  static BackgroundNotificationState? tryFromJson(Object? value) {
    if (value is! Map) return null;
    final map = <String, Object?>{
      for (final entry in value.entries) entry.key.toString(): entry.value,
    };
    final owner = map['ownerUserId'];
    final generation = map['enableGeneration'];
    final pageSize = map['pageSize'];
    if (owner is! String ||
        owner.isEmpty ||
        generation is! int ||
        (pageSize is int && pageSize <= 0)) {
      return null;
    }
    final rawSeen = map['seenIds'];
    final rawPublished = map['publishedIds'];
    final seen = <int>{};
    final published = <int>{};
    if (rawSeen is List) {
      for (final raw in rawSeen) {
        if (raw is! int) return null;
        seen.add(raw);
      }
    } else if (rawSeen != null) {
      return null;
    }
    if (rawPublished is List) {
      for (final raw in rawPublished) {
        if (raw is! int) return null;
        published.add(raw);
      }
    } else if (rawPublished != null) {
      return null;
    }
    final pages = <int, BackgroundNotificationStoredPage>{};
    final rawPages = map['pages'];
    if (rawPages is Map) {
      for (final entry in rawPages.entries) {
        final page = int.tryParse(entry.key.toString());
        if (page == null || page < 0) return null;
        final stored = BackgroundNotificationStoredPage.tryFromJson(
          entry.value,
        );
        if (stored == null) return null;
        pages[page] = stored;
      }
    } else if (rawPages != null) {
      return null;
    }
    final scanNext = map['scanNextPage'];
    final verifyNext = map['verifyNextPage'];
    final total = map['scanTotal'];
    if ((scanNext != null && (scanNext is! int || scanNext < 0)) ||
        (verifyNext != null && (verifyNext is! int || verifyNext < 0)) ||
        (total != null && (total is! int || total < 0))) {
      return null;
    }
    return BackgroundNotificationState(
      ownerUserId: owner,
      enableGeneration: generation,
      enabled: map['enabled'] == true,
      baselineCompleted: map['baselineCompleted'] == true,
      seenIds: seen,
      publishedIds: published,
      scanNextPage: scanNext as int?,
      verifyNextPage: verifyNext as int?,
      scanTotal: total as int?,
      pages: pages,
      lastCompletedAt: _date(map['lastCompletedAt']),
      lastAttemptAt: _date(map['lastAttemptAt']),
      pageSize: pageSize is int ? pageSize : 20,
    );
  }

  static DateTime? _date(Object? value) {
    if (value is! String || value.isEmpty) return null;
    return DateTime.tryParse(value)?.toUtc();
  }
}

/// 账号命名空间状态存储。
///
/// 复用现有 `SecureKeyValueStore`，不新增数据库；写入只覆盖本账号键。
class BackgroundNotificationStateStore {
  const BackgroundNotificationStateStore({
    this.keyValueStore = const FlutterSecureKeyValueStore(),
  });

  final SecureKeyValueStore keyValueStore;

  // 系统权限属于本次安装，不随账号退出或撤销权限清理。
  static const _permissionRequestedKey =
      'pandora.background_notifications.permission_requested';

  Future<bool> permissionRequested() async =>
      await keyValueStore.read(_permissionRequestedKey) == 'true';

  Future<void> markPermissionRequested() =>
      keyValueStore.write(_permissionRequestedKey, 'true');

  Future<BackgroundNotificationState?> read(String ownerUserId) async {
    final raw = await keyValueStore.read(
      backgroundNotificationStateKey(ownerUserId),
    );
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      final state = BackgroundNotificationState.tryFromJson(decoded);
      if (state == null || state.ownerUserId != ownerUserId) {
        await clear(ownerUserId);
        return null;
      }
      return state;
    } on FormatException {
      await clear(ownerUserId);
      return null;
    }
  }

  Future<void> write(BackgroundNotificationState state) => keyValueStore.write(
    backgroundNotificationStateKey(state.ownerUserId),
    jsonEncode(state.toJson()),
  );

  Future<void> clear(String ownerUserId) =>
      keyValueStore.delete(backgroundNotificationStateKey(ownerUserId));
}
