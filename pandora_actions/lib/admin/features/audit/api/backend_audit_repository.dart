import 'dart:async';

import 'package:flutter/foundation.dart' show Uint8List;

import 'package:chopper/chopper.dart';
import 'package:http/http.dart' as http;

import '../../../../core/api/backend_api.dart';
import '../../../../core/api/generated/openapi.swagger.dart' as generated;
import '../../../../core/errors/app_failure.dart';
import '../../api/admin_api.dart';
import '../../api/admin_api_context.dart' show asJsonMap;
import '../audit_models.dart';
import '../audit_repository.dart';
import '../audit_stats_models.dart';

/// 系统日志读取适配器。
///
/// 生产通过 [BackendAdminAuditRepository.shared] 使用管理端共享的 [AdminApi]
/// （同一个 `BackendApi`/generated client/会话凭据）；测试仍可通过 `http.Client`
/// 构造共享 `BackendApi`，从而继续断言真实 generated 请求的路径、查询参数与
/// Authorization 头。这里不手写端点、不复制凭据、不解析原始 JSON。
///
/// 安全边界：只转换已审白名单字段；before/after 快照只接受 JSON 对象，未知字段、
/// 原始载荷或任意自由文本不会进入页面模型（服务端已做脱敏与有界截断）。
class BackendAdminAuditRepository implements AdminAuditRepository {
  /// 测试兼容入口：用注入的 http.Client 构造共享 [BackendApi] + generated client。
  factory BackendAdminAuditRepository({
    required Uri baseUrl,
    required String? Function() authorization,
    http.Client? httpClient,
    Duration requestTimeout = const Duration(seconds: 30),
  }) {
    final BackendApi backend = BackendApi(
      baseUrl: baseUrl,
      token: authorization,
      httpClient: httpClient,
      requestTimeout: requestTimeout,
    );
    return BackendAdminAuditRepository._(
      _BackendApiAdminApi(backend),
      requestTimeout,
      backend,
    );
  }

  /// 生产入口：复用管理端上下文中同一 `BackendApi`/generated client/session。
  BackendAdminAuditRepository.shared({
    required AdminApi api,
    Duration requestTimeout = const Duration(seconds: 30),
  }) : this._(api, requestTimeout, null);

  BackendAdminAuditRepository._(
    this._api,
    this.requestTimeout,
    this._ownedBackend,
  );

  final AdminApi _api;
  final Duration requestTimeout;
  final BackendApi? _ownedBackend;

  @override
  Future<AuditPage> fetch(AuditQuery query) async {
    _validateQuery(query);
    final dynamic data = await _invoke(
      (client, authorization) => client.client.send<dynamic, dynamic>(
        Request(
          'GET',
          Uri.parse('/api/audit-logs'),
          client.client.baseUrl,
          headers: {'Authorization': ?authorization},
          parameters: {
            if (_businessDate(query.filters.start) != null)
              'start': _businessDate(query.filters.start),
            if (_businessDate(query.filters.end) != null)
              'end': _businessDate(query.filters.end),
            if (query.filters.normalizedKeyword.isNotEmpty)
              'actorKeyword': query.filters.normalizedKeyword,
            if (query.filters.action != null)
              'action': query.filters.action!.code,
            if (query.filters.targetType != null)
              'targetType': query.filters.targetType!.code,
            if (query.filters.result.successValue != null)
              'success': query.filters.result.successValue,
            'page': query.page,
            'size': query.size,
          },
        ),
      ),
    );
    try {
      final generated.PageResultAuditLogItem result =
          generated.PageResultAuditLogItem.fromJson(asJsonMap(data));
      return _page(result, query, asJsonMap(data));
    } on AuditFailure {
      rethrow;
    } on Object {
      throw _malformed('服务返回的数据无法识别，请稍后重试。');
    }
  }

  @override
  Future<AuditStats> fetchStats() async {
    final dynamic data = await _invoke(
      (generated.Openapi client, String? authorization) =>
          client.apiAuditLogsStatsGet(authorization: authorization),
    );
    try {
      final generated.AuditStatsResponse response =
          generated.AuditStatsResponse.fromJson(asJsonMap(data));
      return _stats(response);
    } on AuditFailure {
      rethrow;
    } on Object {
      throw _malformed('服务返回的统计窗口无法识别，请稍后重试。');
    }
  }

  @override
  void close() {
    _ownedBackend?.close();
  }

  Future<dynamic> _invoke(
    Future<Response<dynamic>> Function(
      generated.Openapi client,
      String? authorization,
    )
    request,
  ) async {
    try {
      return await _api.invoke(request).timeout(requestTimeout);
    } on AppFailure catch (failure) {
      throw _fromAppFailure(failure);
    } on TimeoutException {
      throw const AuditFailure(
        AuditFailureKind.timeout,
        message: '读取系统日志超时，请稍后重试。',
      );
    } on Object catch (error, stackTrace) {
      throw _fromAppFailure(AppFailure.from(error, stackTrace));
    }
  }

  AuditFailure _fromAppFailure(AppFailure failure) {
    return switch (failure.kind) {
      FailureKind.timeout => const AuditFailure(
        AuditFailureKind.timeout,
        message: '读取系统日志超时，请稍后重试。',
      ),
      FailureKind.network => AuditFailure(
        AuditFailureKind.network,
        message: failure.userMessage,
      ),
      FailureKind.unauthorized => const AuditFailure(
        AuditFailureKind.unauthenticated,
      ),
      FailureKind.admissionDenied => const AuditFailure(
        AuditFailureKind.admissionDenied,
      ),
      FailureKind.forbidden => const AuditFailure(AuditFailureKind.forbidden),
      FailureKind.validation => const AuditFailure(AuditFailureKind.validation),
      FailureKind.malformedResponse => const AuditFailure(
        AuditFailureKind.malformedResponse,
      ),
      FailureKind.server => const AuditFailure(AuditFailureKind.server),
      _ => const AuditFailure(AuditFailureKind.unknown),
    };
  }

  AuditPage _page(
    generated.PageResultAuditLogItem result,
    AuditQuery query,
    Map<String, dynamic> raw,
  ) {
    final int responsePage = _requiredInt(result.page);
    final int responseSize = _requiredInt(result.size);
    final int total = _requiredInt(result.total);
    final bool last = _requiredBool(result.last);
    if (responsePage != query.page ||
        responseSize != query.size ||
        responsePage < 0 ||
        responseSize < 1 ||
        total < 0) {
      throw _malformed('服务返回的分页信息与请求不一致，请稍后重试。');
    }
    final List<generated.AuditLogItem> rawItems =
        result.items ?? const <generated.AuditLogItem>[];
    if (rawItems.length > responseSize) {
      throw _malformed('服务返回的数据无法识别，请稍后重试。');
    }
    final List<AuditEntry> items = <AuditEntry>[
      for (var i = 0; i < rawItems.length; i++)
        _entry(
          rawItems[i],
          actionCode: asJsonMap((raw['items'] as List)[i])['action'] as String?,
        ),
    ];
    return AuditPage(
      items: List<AuditEntry>.unmodifiable(items),
      page: responsePage,
      size: responseSize,
      total: total,
      last: last,
    );
  }

  AuditEntry _entry(generated.AuditLogItem item, {String? actionCode}) {
    final String id = _requiredId(item.id);
    final String actorUserId = item.actorUserId == 0
        ? '0'
        : _requiredId(item.actorUserId);
    final String action = _requiredCode(actionCode ?? item.action?.value);
    final String targetType = _requiredCode(item.targetType?.value);
    final bool success = _requiredBool(item.success);
    final String? targetId = _optionalId(item.targetId);
    final bool isCustomerImport =
        action == AuditAction.customerImport.code &&
        targetType == AuditTargetType.customer.code;
    if (targetId == null &&
        success &&
        targetType.trim() != AuditTargetType.goalHome.code &&
        !isCustomerImport) {
      throw _malformed('服务返回的数据无法识别，请稍后重试。');
    }
    final String? relatedType = _optionalString(item.relatedType?.value);
    final String? relatedId = _optionalId(item.relatedId);
    if ((relatedType == null) != (relatedId == null)) {
      throw _malformed('服务返回的数据无法识别，请稍后重试。');
    }
    final Map<String, dynamic> beforeJson = _jsonObject(item.beforeJson);
    final Map<String, dynamic>? afterJson = _jsonObjectOrNull(item.afterJson);
    return AuditEntry(
      id: id,
      occurredAt: _requiredInstant(item.occurredAt),
      actorUserId: actorUserId,
      actorName: _optionalString(item.actorName) ?? '',
      actorPosition: _optionalString(item.actorPosition) ?? '',
      actionCode: action,
      targetTypeCode: targetType,
      targetId: targetId,
      relatedTypeCode: relatedType,
      relatedId: relatedId,
      success: success,
      errorCode: success ? null : _optionalString(item.errorCode),
      errorReason: success ? null : _optionalString(item.errorReason),
      beforeJson: beforeJson,
      afterJson: afterJson,
      beforeTruncated: item.beforeTruncated ?? false,
      afterTruncated: afterJson != null && (item.afterTruncated ?? false),
    );
  }

  static Map<String, dynamic> _jsonObject(Map<String, dynamic>? raw) {
    if (raw == null || raw.isEmpty) return const <String, dynamic>{};
    return Map<String, dynamic>.unmodifiable(raw);
  }

  static Map<String, dynamic>? _jsonObjectOrNull(Map<String, dynamic>? raw) {
    if (raw == null || raw.isEmpty) return null;
    return Map<String, dynamic>.unmodifiable(raw);
  }

  AuditStats _stats(generated.AuditStatsResponse response) {
    final DateTime windowStart = _requiredBusinessDate(response.windowStart);
    final DateTime windowEnd = _requiredBusinessDate(response.windowEnd);
    final DateTime asOf = _requiredBusinessDate(response.asOf);
    final int total = _requiredInt(response.total);
    final int succeeded = _requiredInt(response.succeeded);
    final int failed = _requiredInt(response.failed);
    final List<generated.AuditDayStat> rawDays =
        response.days ?? const <generated.AuditDayStat>[];
    if (rawDays.length != AuditStats.windowDays ||
        windowStart.weekday != DateTime.monday ||
        windowEnd.weekday != DateTime.sunday ||
        windowEnd.difference(windowStart).inDays != AuditStats.windowDays - 1 ||
        asOf.isBefore(windowStart) ||
        asOf.isAfter(windowEnd)) {
      throw _malformed('服务返回的统计窗口无法识别，请稍后重试。');
    }

    int successSum = 0;
    int failedSum = 0;
    int totalSum = 0;
    final List<AuditDayCount> days = <AuditDayCount>[];
    for (int index = 0; index < rawDays.length; index++) {
      final generated.AuditDayStat raw = rawDays[index];
      final DateTime expected = windowStart.add(Duration(days: index));
      final DateTime date = _requiredBusinessDate(raw.date);
      final int daySuccess = _requiredInt(raw.success);
      final int dayFailed = _requiredInt(raw.failed);
      final int dayTotal = _requiredInt(raw.total);
      final bool future = _requiredBool(raw.future);
      if (date != expected ||
          daySuccess < 0 ||
          dayFailed < 0 ||
          dayTotal != daySuccess + dayFailed ||
          future != date.isAfter(asOf)) {
        throw _malformed('服务返回的统计窗口无法识别，请稍后重试。');
      }
      successSum += daySuccess;
      failedSum += dayFailed;
      totalSum += dayTotal;
      days.add(
        AuditDayCount(
          date: date,
          success: daySuccess,
          failed: dayFailed,
          total: dayTotal,
          future: future,
        ),
      );
    }
    if (total != totalSum || succeeded != successSum || failed != failedSum) {
      throw _malformed('服务返回的统计汇总与分日数据不一致，请稍后重试。');
    }
    return AuditStats(
      windowStart: windowStart,
      windowEnd: windowEnd,
      asOf: asOf,
      total: total,
      succeeded: succeeded,
      failed: failed,
      days: List<AuditDayCount>.unmodifiable(days),
    );
  }

  static String? _businessDate(DateTime? date) {
    if (date == null) return null;
    String two(int value) => value.toString().padLeft(2, '0');
    return '${date.year.toString().padLeft(4, '0')}-'
        '${two(date.month)}-${two(date.day)}';
  }

  static String _requiredId(int? value) {
    if (value == null || value <= 0) {
      throw _malformed('服务返回的数据无法识别，请稍后重试。');
    }
    return '$value';
  }

  static String? _optionalId(int? value) {
    if (value == null || value <= 0) return null;
    return '$value';
  }

  static String _requiredCode(String? value) {
    final String? code = _optionalString(value);
    if (code == null) {
      throw _malformed('服务返回的数据无法识别，请稍后重试。');
    }
    return code;
  }

  static String? _optionalString(Object? value) {
    if (value == null) return null;
    final String text = value.toString().trim();
    return text.isEmpty ? null : text;
  }

  static int _requiredInt(int? value) {
    if (value == null) {
      throw _malformed('服务返回的数据无法识别，请稍后重试。');
    }
    return value;
  }

  static bool _requiredBool(bool? value) {
    if (value == null) {
      throw _malformed('服务返回的数据无法识别，请稍后重试。');
    }
    return value;
  }

  static DateTime _requiredInstant(DateTime? value) {
    if (value == null || !value.isUtc) {
      throw _malformed('服务返回的数据无法识别，请稍后重试。');
    }
    return value.toUtc();
  }

  static DateTime _requiredBusinessDate(DateTime? value) {
    if (value == null) {
      throw _malformed('服务返回的统计窗口无法识别，请稍后重试。');
    }
    return DateTime.utc(value.year, value.month, value.day);
  }

  static AuditFailure _malformed(String message) =>
      AuditFailure(AuditFailureKind.malformedResponse, message: message);

  static void _validateQuery(AuditQuery query) {
    if (query.page < 0 ||
        query.size < 1 ||
        query.size > AuditQuery.maxPageSize) {
      throw const AuditFailure(
        AuditFailureKind.validation,
        message: '分页参数不合法。',
      );
    }
    final bool hasStart = query.filters.start != null;
    final bool hasEnd = query.filters.end != null;
    if (hasStart != hasEnd) {
      throw const AuditFailure(
        AuditFailureKind.validation,
        message: '开始日期和结束日期必须同时提供。',
      );
    }
    if (hasStart && query.filters.start!.isAfter(query.filters.end!)) {
      throw const AuditFailure(
        AuditFailureKind.validation,
        message: '结束日期不能早于开始日期。',
      );
    }
  }

  @override
  String toString() => 'BackendAdminAuditRepository(generated client)';
}

/// 测试/兼容入口把注入的共享 [BackendApi] 适配为 [AdminApi]。
class _BackendApiAdminApi implements AdminApi {
  const _BackendApiAdminApi(this._backend);

  final BackendApi _backend;

  @override
  String? get authorization => _backend.authorization;

  @override
  Future<dynamic> invoke(
    Future<Response<dynamic>> Function(
      generated.Openapi client,
      String? authorization,
    )
    request, {
    Duration? requestTimeout,
  }) => _backend.invoke(request, requestTimeout: requestTimeout);

  @override
  Future<Uint8List> fetchBinary(String path, {String? label}) =>
      _backend.fetchBinary(path, label: label ?? '文件');
}
