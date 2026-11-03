import 'package:flutter/foundation.dart';
import 'package:pandora_actions/core/api/generated/openapi.enums.swagger.dart'
    as enums;
import 'package:pandora_actions/core/errors/app_failure.dart';

import '../../api/field_api.dart';
import '../../api/field_api_mapping.dart';

enum NotificationInboxFilter {
  all('ALL', '全部'),
  unread('UNREAD', '未读'),
  pending('PENDING', '待处理');

  const NotificationInboxFilter(this.apiValue, this.label);
  final String apiValue, label;
}

enum NotificationCategory {
  all('ALL', '全部类型'),
  review('REVIEW', '审核与关闭'),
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
      eventType == 'TASK_CLOSE_REQUESTED';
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
  factory NotificationItem.fromJson(Object? raw) {
    final d = FieldApiMapping.mapOf(raw, '通知');
    if (d['id'] is! int ||
        d['title'] is! String ||
        d['summary'] is! String ||
        d['eventType'] is! String ||
        d['resolutionState'] is! String) {
      throw AppFailure.malformedResponse();
    }
    DateTime? date(Object? value) {
      if (value == null) return null;
      final parsed = DateTime.tryParse('$value');
      if (parsed == null) throw AppFailure.malformedResponse();
      return parsed;
    }

    final at = date(d['occurredAt']);
    if (at == null) throw AppFailure.malformedResponse();
    return NotificationItem(
      id: d['id'] as int,
      title: d['title'] as String,
      summary: d['summary'] as String,
      occurredAt: at,
      eventType: d['eventType'] as String,
      resolution: d['resolutionState'] as String,
      readAt: date(d['readAt']),
      processedAt: date(d['processedAt']),
      targetId: d['targetId'] as int?,
      targetType: d['targetType'] as String?,
      commentId: d['commentId'] as int?,
      requestId: d['requestNotificationId'] as int?,
      targetName: d['targetName'] as String?,
      processorName: d['processorName'] as String?,
      reason: d['resolutionReason'] as String?,
      canVisit: d['canVisitTarget'] == true,
      canProcess: d['canProcess'] == true,
      availability: d['targetAvailability'] as String? ?? 'UNAVAILABLE',
    );
  }
}

class NotificationPageData {
  const NotificationPageData(this.items, this.last);
  final List<NotificationItem> items;
  final bool last;
}

abstract class NotificationRepository extends ChangeNotifier {
  Future<NotificationPageData> page(
    int page, {
    NotificationInboxFilter filter = NotificationInboxFilter.all,
    NotificationCategory category = NotificationCategory.all,
  });
  Future<NotificationItem> detail(int id);
  Future<int> unreadCount();
  Future<void> markRead(int id);
}

class NotificationApiRepository extends NotificationRepository {
  NotificationApiRepository(this.api) : _authorization = api.authorization;
  final String? _authorization;
  void _requireSession() {
    if (api.authorization != _authorization) throw AppFailure.unauthorized();
  }

  final FieldApi api;
  @override
  Future<NotificationPageData> page(
    int page, {
    NotificationInboxFilter filter = NotificationInboxFilter.all,
    NotificationCategory category = NotificationCategory.all,
  }) async {
    _requireSession();
    final raw = await api.invoke(
      (c, a) => c.apiNotificationsGet(
        authorization: a,
        page: page,
        size: 20,
        filter: enums.ApiNotificationsGetFilter.values.firstWhere(
          (v) => v.value == filter.apiValue,
        ),
        category: enums.ApiNotificationsGetCategory.values.firstWhere(
          (v) => v.value == category.apiValue,
        ),
      ),
    );
    _requireSession();
    final d = FieldApiMapping.mapOf(raw, '通知列表');
    if (d['items'] is! List) throw AppFailure.malformedResponse();
    return NotificationPageData(
      (d['items'] as List).map(NotificationItem.fromJson).toList(),
      FieldApiMapping.lastOf(d['last'], '通知末页'),
    );
  }

  @override
  Future<NotificationItem> detail(int id) async {
    _requireSession();
    final raw = await api.invoke(
      (c, a) => c.apiNotificationsIdGet(authorization: a, id: id),
    );
    _requireSession();
    return NotificationItem.fromJson(raw);
  }

  @override
  Future<int> unreadCount() async {
    _requireSession();
    final d = FieldApiMapping.mapOf(
      await api.invoke(
        (c, a) => c.apiNotificationsUnreadCountGet(authorization: a),
      ),
      '未读数',
    );
    _requireSession();
    final count = d['unreadCount'];
    if (count is! int || count < 0) throw AppFailure.malformedResponse();
    return count;
  }

  @override
  Future<void> markRead(int id) async {
    _requireSession();
    await api.invoke(
      (c, a) => c.apiNotificationsIdReadPut(authorization: a, id: id),
    );
    _requireSession();
    notifyListeners();
  }
}

class UnavailableNotificationRepository extends NotificationRepository {
  Never _fail() => throw StateError('通知服务暂不可用');
  @override
  Future<NotificationPageData> page(
    int page, {
    NotificationInboxFilter filter = NotificationInboxFilter.all,
    NotificationCategory category = NotificationCategory.all,
  }) async => _fail();
  @override
  Future<NotificationItem> detail(int id) async => _fail();
  @override
  Future<int> unreadCount() async => _fail();
  @override
  Future<void> markRead(int id) async => _fail();
}
