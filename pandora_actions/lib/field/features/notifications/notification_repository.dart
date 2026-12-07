import 'package:flutter/foundation.dart';

enum NotificationInboxFilter {
  all('ALL', '全部'),
  unread('UNREAD', '未读'),
  pending('PENDING', '待处理');

  const NotificationInboxFilter(this.apiValue, this.label);
  final String apiValue, label;
}

enum NotificationCategory {
  all('ALL', '全部类型'),
  review('REVIEW', '审核与验收'),
  comment('COMMENT', '评论'),
  update('UPDATE', '任务变更');

  const NotificationCategory(this.apiValue, this.label);
  final String apiValue, label;
}

class NotificationItem {
  const NotificationItem({
    required this.id,
    required this.title,
    required this.summary,
    required this.occurredAt,
    required this.eventType,
    required this.resolution,
    this.readAt,
    this.targetId,
    this.targetName,
    this.processorName,
    this.processedAt,
    this.reason,
    this.canVisit = false,
    this.canProcess = false,
    this.availability = 'AVAILABLE',
    this.requestId,
    this.commentId,
    this.targetType,
  });
  final int id;
  final String title, summary, eventType, resolution, availability;
  final DateTime occurredAt;
  final DateTime? readAt, processedAt;
  final int? targetId, requestId, commentId;
  final String? targetType;
  bool get comment =>
      eventType == 'TASK_COMMENT_CREATED' ||
      eventType == 'JOURNAL_COMMENT_CREATED';
  bool get informational =>
      comment ||
      eventType == 'TASK_ASSIGNED' ||
      eventType == 'TASK_CONTENT_UPDATED';
  final String? targetName, processorName, reason;
  final bool canVisit, canProcess;
  bool get unread => readAt == null;
  bool get request =>
      eventType == 'TASK_REVIEW_REQUESTED' ||
      eventType == 'TASK_CLOSE_REQUESTED' ||
      handoverRequest;
  bool get handoverRequest => eventType == 'TASK_HANDOVER_REQUESTED';
  bool get settled => request && resolution != 'OPEN';
  String get stateLabel => informational
      ? '查看通知'
      : switch (resolution) {
          'OPEN' => '待处理',
          'APPROVED' => '已处理 · 同意',
          'REJECTED' => '已处理 · 驳回',
          'SUPERSEDED' => '已失效',
          _ => '结果通知',
        };
}

class NotificationPageData {
  const NotificationPageData(
    this.items,
    this.last, {
    this.total,
    this.notModified = false,
  });

  final List<NotificationItem> items;
  final bool last;

  /// 服务端完整表示的当前总数。轮询/基线要求真实值；旧构造点可省略，
  /// 但真实 API 响应缺少合法 `total` 时适配器必须失败而不是猜 0。
  final int? total;

  /// 条件读取是否命中当前缓存（服务端 304）。
  final bool notModified;
}

abstract class NotificationRepository extends ChangeNotifier {
  Future<NotificationPageData> page(
    int page, {
    NotificationInboxFilter filter = NotificationInboxFilter.all,
    NotificationCategory category = NotificationCategory.all,
    bool conditional = false,
  });
  Future<NotificationItem> detail(int id);
  Future<int> unreadCount();
  Future<void> markRead(int id);
  Future<void> markUnread(int id);
  Future<void> delete(int id);
}

class UnavailableNotificationRepository extends NotificationRepository {
  Never _fail() => throw StateError('通知服务暂不可用');
  @override
  Future<NotificationPageData> page(
    int page, {
    NotificationInboxFilter filter = NotificationInboxFilter.all,
    NotificationCategory category = NotificationCategory.all,
    bool conditional = false,
  }) async => _fail();
  @override
  Future<NotificationItem> detail(int id) async => _fail();
  @override
  Future<int> unreadCount() async => _fail();
  @override
  Future<void> markRead(int id) async => _fail();
  @override
  Future<void> markUnread(int id) async => _fail();
  @override
  Future<void> delete(int id) async => _fail();
}
