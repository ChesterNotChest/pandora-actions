import 'package:pandora_actions/core/api/generated/openapi.enums.swagger.dart'
    as enums;
import 'package:pandora_actions/core/errors/app_failure.dart';

import '../../../api/field_api.dart';
import '../../../api/field_api_mapping.dart';
import '../notification_repository.dart';

NotificationItem notificationItemFromJson(Object? raw) {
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
    bool conditional = false,
  }) async {
    _requireSession();
    final cacheKey =
        'notifications:${filter.apiValue}:${category.apiValue}:$page:20';
    dynamic raw;
    var notModified = false;
    try {
      if (conditional) {
        final result = await api.invokeConditional(
          cacheKey: cacheKey,
          request: (c, a, ifNoneMatch) => c.apiNotificationsGet(
            authorization: a,
            page: page,
            size: 20,
            filter: enums.ApiNotificationsGetFilter.values.firstWhere(
              (v) => v.value == filter.apiValue,
            ),
            category: enums.ApiNotificationsGetCategory.values.firstWhere(
              (v) => v.value == category.apiValue,
            ),
            ifNoneMatch: ifNoneMatch,
          ),
        );
        raw = result.data;
        notModified = result.notModified;
      } else {
        raw = await api.invokeFull(
          cacheKey: cacheKey,
          request: (c, a) => c.apiNotificationsGet(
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
      }
    } on AppFailure catch (failure) {
      // generated DTO 在 total 类型非法时可能先抛无法归类的解析异常；
      // 通知列表读取仍应归为响应损坏，不能伪装成网络/服务端失败。
      if (failure.kind == FailureKind.unknown) {
        throw AppFailure.malformedResponse(cause: failure);
      }
      rethrow;
    }
    _requireSession();
    final d = FieldApiMapping.mapOf(raw, '通知列表');
    if (d['items'] is! List) throw AppFailure.malformedResponse();
    final total = d['total'];
    if (total is! int || total < 0) {
      throw AppFailure.malformedResponse(developerDetail: '通知列表缺少合法的 total。');
    }
    return NotificationPageData(
      (d['items'] as List).map(notificationItemFromJson).toList(),
      FieldApiMapping.lastOf(d['last'], '通知末页'),
      total: total,
      notModified: notModified,
    );
  }

  @override
  Future<NotificationItem> detail(int id) async {
    _requireSession();
    final raw = await api.invoke(
      (c, a) => c.apiNotificationsIdGet(authorization: a, id: id),
    );
    _requireSession();
    return notificationItemFromJson(raw);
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

  @override
  Future<void> markUnread(int id) async {
    _requireSession();
    await api.invoke(
      (c, a) => c.apiNotificationsIdUnreadPut(authorization: a, id: id),
    );
    _requireSession();
    notifyListeners();
  }

  @override
  Future<void> delete(int id) async {
    _requireSession();
    await api.invoke(
      (c, a) => c.apiNotificationsIdDelete(authorization: a, id: id),
    );
    _requireSession();
    notifyListeners();
  }
}
