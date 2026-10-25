import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../../core/api/transport_client.dart';
import '../../../../core/errors/app_failure.dart';
import '../audit_models.dart';
import '../audit_repository.dart';
import '../audit_stats_models.dart';

/// 真实系统日志读取适配器。
///
/// 生成客户端尚未包含审计端点，且本轮禁止手改生成物，因此这里使用共享的
/// 传输客户端 [createTransportClient] 发真实 HTTP；响应仍按统一
/// `ApiResponse` 包络解析。parent 统一生成 OpenAPI/Dart 后，只需替换本文件的
/// 请求层，页面、控制器与模型不需要变化。
///
/// 安全边界：只解析已审白名单字段；`details` 只接受已审 key 与短字符串/数字/
/// 布尔，未知字段、未知详情 key、前后差异或原始载荷一律不进入模型或界面。
class BackendAdminAuditRepository implements AdminAuditRepository {
  BackendAdminAuditRepository({
    required this.baseUrl,
    required this.authorization,
    http.Client? httpClient,
    this.requestTimeout = const Duration(seconds: 30),
    this.onAuthFailure,
  }) : _client = httpClient ?? createTransportClient(),
       _ownsClient = httpClient == null;

  static const String path = '/api/audit-logs';
  static const String statsPath = '/api/audit-logs/stats';

  final Uri baseUrl;

  /// 当前共享请求层的 `Authorization` 头；可为 null（交由服务端 401）。
  final String? Function() authorization;

  final Duration requestTimeout;

  /// 401/准入被拒时交给会话层处理；普通 403 不清理登录态。
  final void Function(AppFailure failure, String? usedAuthorization)?
  onAuthFailure;

  final http.Client _client;
  final bool _ownsClient;

  @override
  Future<AuditPage> fetch(AuditQuery query) async {
    _validateQuery(query);
    final Map<String, dynamic> data = await _getData(_endpoint(query));
    return _page(data, query);
  }

  @override
  Future<AuditStats> fetchStats() async {
    final Map<String, dynamic> data = await _getData(
      baseUrl.resolve(statsPath),
    );
    return _stats(data);
  }

  @override
  void close() {
    if (_ownsClient) _client.close();
  }

  Uri _endpoint(AuditQuery query) {
    final AuditFilters filters = query.filters;
    final Map<String, String> params = <String, String>{
      if (filters.start != null) 'start': _businessDate(filters.start!),
      if (filters.end != null) 'end': _businessDate(filters.end!),
      if (filters.normalizedKeyword.isNotEmpty)
        'actorKeyword': filters.normalizedKeyword,
      if (filters.action != null) 'action': filters.action!.code,
      if (filters.targetType != null) 'targetType': filters.targetType!.code,
      if (filters.result.successValue != null)
        'success': filters.result.successValue! ? 'true' : 'false',
      'page': query.page.toString(),
      'size': query.size.toString(),
    };
    return baseUrl
        .resolve(path)
        .replace(queryParameters: params.isEmpty ? null : params);
  }

  Map<String, String> _headers(String? usedAuthorization) {
    return <String, String>{
      'Accept': 'application/json',
      if (usedAuthorization != null && usedAuthorization.trim().isNotEmpty)
        'Authorization': usedAuthorization,
    };
  }

  /// 执行一次 GET 并拆出统一包络里的 `data`。
  ///
  /// 列表与统计共用同一套超时、认证失败、HTTP 状态和包络错误映射，避免两处
  /// 口径漂移。
  Future<Map<String, dynamic>> _getData(Uri uri) async {
    final String? usedAuthorization = authorization();
    final http.Response response;
    try {
      response = await _client
          .get(uri, headers: _headers(usedAuthorization))
          .timeout(requestTimeout);
    } on TimeoutException catch (error, stackTrace) {
      final AppFailure failure = AppFailure.timeout(
        message: '读取系统日志超时，请稍后重试。',
        cause: error,
        stackTrace: stackTrace,
      );
      throw AuditFailure(
        AuditFailureKind.timeout,
        message: failure.userMessage,
      );
    } on Object catch (error, stackTrace) {
      final AppFailure failure = AppFailure.from(error, stackTrace);
      final AuditFailureKind kind = switch (failure.kind) {
        FailureKind.timeout => AuditFailureKind.timeout,
        FailureKind.network => AuditFailureKind.network,
        FailureKind.unauthorized => AuditFailureKind.unauthenticated,
        FailureKind.admissionDenied => AuditFailureKind.admissionDenied,
        FailureKind.forbidden => AuditFailureKind.forbidden,
        FailureKind.validation => AuditFailureKind.validation,
        FailureKind.malformedResponse => AuditFailureKind.malformedResponse,
        _ => AuditFailureKind.unknown,
      };
      throw AuditFailure(kind, message: failure.userMessage);
    }

    Map<String, dynamic>? envelope;
    try {
      final Object? decoded = jsonDecode(response.body);
      if (decoded is Map) {
        envelope = <String, dynamic>{
          for (final MapEntry<dynamic, dynamic> entry in decoded.entries)
            entry.key.toString(): entry.value,
        };
      }
    } on FormatException {
      envelope = null;
    }

    final int status = response.statusCode;
    if (status < 200 || status >= 300) {
      throw _failureForHttp(status, envelope, usedAuthorization);
    }
    if (envelope == null) {
      throw _malformed('服务返回的数据无法识别，请稍后重试。');
    }
    if (envelope['success'] != true) {
      throw _failureForEnvelope(envelope, usedAuthorization, status: status);
    }
    final Object? data = envelope['data'];
    if (data is! Map) {
      throw _malformed('服务返回的数据无法识别，请稍后重试。');
    }
    return <String, dynamic>{
      for (final MapEntry<dynamic, dynamic> entry in data.entries)
        entry.key.toString(): entry.value,
    };
  }

  AuditPage _page(Map<String, dynamic> page, AuditQuery query) {
    final Object? rawItems = page['items'];
    if (rawItems is! List) {
      throw _malformed('服务返回的数据无法识别，请稍后重试。');
    }
    final int responsePage = _requiredInt(page['page']);
    final int responseSize = _requiredInt(page['size']);
    final int total = _requiredInt(page['total']);
    final bool last = _requiredBool(page['last']);
    if (responsePage != query.page || responseSize != query.size) {
      throw _malformed('服务返回的分页信息与请求不一致，请稍后重试。');
    }
    if (responsePage < 0 || responseSize < 1 || total < 0) {
      throw _malformed('服务返回的数据无法识别，请稍后重试。');
    }
    if (rawItems.length > responseSize) {
      throw _malformed('服务返回的数据无法识别，请稍后重试。');
    }
    final List<AuditEntry> items = <AuditEntry>[];
    for (final Object? raw in rawItems) {
      if (raw is! Map) {
        throw _malformed('服务返回的数据无法识别，请稍后重试。');
      }
      items.add(
        _entry(<String, dynamic>{
          for (final MapEntry<dynamic, dynamic> entry in raw.entries)
            entry.key.toString(): entry.value,
        }),
      );
    }
    return AuditPage(
      items: List<AuditEntry>.unmodifiable(items),
      page: responsePage,
      size: responseSize,
      total: total,
      last: last,
    );
  }

  AuditStats _stats(Map<String, dynamic> data) {
    final DateTime windowStart = _businessDateValue(data['windowStart']);
    final DateTime windowEnd = _businessDateValue(data['windowEnd']);
    final DateTime asOf = _businessDateValue(data['asOf']);
    final int total = _requiredInt(data['total']);
    final int succeeded = _requiredInt(data['succeeded']);
    final int failed = _requiredInt(data['failed']);
    final Object? rawDays = data['days'];
    if (rawDays is! List ||
        rawDays.length != AuditStats.windowDays ||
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
      final Object? raw = rawDays[index];
      if (raw is! Map) {
        throw _malformed('服务返回的统计窗口无法识别，请稍后重试。');
      }
      final Map<String, dynamic> day = <String, dynamic>{
        for (final MapEntry<dynamic, dynamic> entry in raw.entries)
          entry.key.toString(): entry.value,
      };
      final DateTime expected = windowStart.add(Duration(days: index));
      final DateTime date = _businessDateValue(day['date']);
      final int daySuccess = _requiredInt(day['success']);
      final int dayFailed = _requiredInt(day['failed']);
      final int dayTotal = _requiredInt(day['total']);
      final bool future = _requiredBool(day['future']);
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

  AuditFailure _failureForHttp(
    int status,
    Map<String, dynamic>? envelope,
    String? usedAuthorization,
  ) {
    final String? code = _errorString(envelope, 'code');
    final Map<String, String> fields = _errorFields(envelope);
    final bool adminDenied =
        fields['adminAdmission']?.toUpperCase() == 'DENIED';
    if (status == 401 || code == 'UNAUTHENTICATED') {
      _reportAuthFailure(
        AppFailure.unauthorized(
          code: code,
          message: '登录状态已失效，请重新登录。',
          statusCode: status,
        ),
        usedAuthorization,
      );
      return const AuditFailure(
        AuditFailureKind.unauthenticated,
        message: '登录状态已失效，请重新登录。',
      );
    }
    if (status == 403 || code == 'FORBIDDEN') {
      if (adminDenied) {
        _reportAuthFailure(
          AppFailure.admissionDenied(
            code: code,
            statusCode: status,
            message: '当前账号暂时无法使用管理端。',
          ),
          usedAuthorization,
        );
        return const AuditFailure(
          AuditFailureKind.admissionDenied,
          message: '当前账号暂时无法使用管理端。',
        );
      }
      return const AuditFailure(
        AuditFailureKind.forbidden,
        message: '当前账号没有查看系统日志的权限。',
      );
    }
    if (status == 400 || status == 422 || code == 'VALIDATION_FAILED') {
      return const AuditFailure(
        AuditFailureKind.validation,
        message: '筛选条件未通过校验。',
      );
    }
    if (status >= 500 || code == 'INTERNAL_ERROR') {
      return const AuditFailure(
        AuditFailureKind.server,
        message: '服务暂时不可用，请稍后重试。',
      );
    }
    return const AuditFailure(
      AuditFailureKind.unknown,
      message: '读取系统日志失败，请稍后重试。',
    );
  }

  AuditFailure _failureForEnvelope(
    Map<String, dynamic>? envelope,
    String? usedAuthorization, {
    required int status,
  }) {
    // 统一包络在 2xx 下也可能表示失败；按同一稳定错误族分类。
    return _failureForHttp(status, envelope, usedAuthorization);
  }

  void _reportAuthFailure(AppFailure failure, String? usedAuthorization) {
    final callback = onAuthFailure;
    if (callback == null) return;
    callback(failure, usedAuthorization);
  }

  AuditEntry _entry(Map<String, dynamic> raw) {
    final String id = _requiredId(raw['id']);
    final String occurredAtText = _requiredString(raw['occurredAt']);
    final String actorUserId = _requiredId(
      _firstPresent(raw, const <String>['actorUserId', 'actorId']),
    );
    final String action = _requiredString(
      _firstPresent(raw, const <String>['action', 'actionCode']),
    );
    final String targetType = _requiredString(raw['targetType']);
    final bool success = _requiredBool(raw['success']);
    final String? targetId = _optionalId(raw['targetId']);
    if (targetId == null &&
        success &&
        targetType.trim() != AuditTargetType.goalHome.code) {
      throw _malformed('服务返回的数据无法识别，请稍后重试。');
    }
    final String? relatedType = _optionalString(raw['relatedType']);
    final String? relatedId = _optionalId(raw['relatedId']);
    if ((relatedType == null) != (relatedId == null)) {
      throw _malformed('服务返回的数据无法识别，请稍后重试。');
    }
    final List<AuditDetail> details = _details(raw);
    final Object? rawDetails = raw['details'];
    final bool detailsOverCap = rawDetails is List && rawDetails.length > 12;
    final bool detailsTruncated =
        (_optionalBool(raw['detailsTruncated']) ?? false) ||
        details.any((AuditDetail detail) => detail.truncated) ||
        detailsOverCap;
    return AuditEntry(
      id: id,
      occurredAt: _instant(occurredAtText),
      actorUserId: actorUserId,
      actorName: _optionalString(raw['actorName']) ?? '',
      actorPosition: _optionalString(raw['actorPosition']) ?? '',
      actionCode: action,
      targetTypeCode: targetType,
      targetId: targetId,
      relatedTypeCode: relatedType,
      relatedId: relatedId,
      success: success,
      errorCode: success ? null : _optionalString(raw['errorCode']),
      errorReason: success ? null : _optionalString(raw['errorReason']),
      details: details,
      detailsTruncated: detailsTruncated,
    );
  }

  List<AuditDetail> _details(Map<String, dynamic> raw) {
    final Object? rawDetails = raw['details'];
    if (rawDetails == null) return const <AuditDetail>[];
    if (rawDetails is! List) {
      throw _malformed('服务返回的数据无法识别，请稍后重试。');
    }
    final List<AuditDetail> details = <AuditDetail>[];
    for (final Object? rawDetail in rawDetails) {
      if (rawDetail is! Map) continue;
      final Map<String, dynamic> detail = <String, dynamic>{
        for (final MapEntry<dynamic, dynamic> entry in rawDetail.entries)
          entry.key.toString(): entry.value,
      };
      final String? key = _optionalString(detail['key']);
      if (key == null || !auditDetailDisplayKeys.contains(key)) continue;
      final String? value = _detailValue(detail['value']);
      if (value == null) continue;
      final bool serverTruncated = _optionalBool(detail['truncated']) ?? false;
      final String capped = _capDetailValue(value);
      final bool truncated = serverTruncated || capped.length != value.length;
      details.add(AuditDetail(key: key, value: capped, truncated: truncated));
      if (details.length >= 12) break;
    }
    return List<AuditDetail>.unmodifiable(details);
  }

  static String? _detailValue(Object? value) {
    if (value == null) return null;
    if (value is bool) return value ? 'true' : 'false';
    if (value is num) return value.toString();
    if (value is String) {
      final String text = value.trim();
      return text.isEmpty ? null : text;
    }
    return null;
  }

  static String _capDetailValue(String value) {
    if (value.runes.length <= 120) return value;
    return String.fromCharCodes(value.runes.take(120));
  }

  static Object? _firstPresent(Map<String, dynamic> raw, List<String> keys) {
    for (final String key in keys) {
      final Object? value = raw[key];
      if (value != null) return value;
    }
    return null;
  }

  static Map<String, String> _errorFields(Map<String, dynamic>? envelope) {
    final Object? error = envelope?['error'];
    if (error is! Map) return const <String, String>{};
    final Object? fields = error['fields'];
    if (fields is! Map) return const <String, String>{};
    return <String, String>{
      for (final MapEntry<dynamic, dynamic> entry in fields.entries)
        if (entry.value != null) entry.key.toString(): entry.value.toString(),
    };
  }

  static String? _errorString(Map<String, dynamic>? envelope, String key) {
    final Object? error = envelope?['error'];
    if (error is! Map) return null;
    final Object? value = error[key];
    return value?.toString();
  }

  static String _requiredId(Object? value) {
    final String? id = _optionalId(value);
    if (id == null) throw _malformed('服务返回的数据无法识别，请稍后重试。');
    return id;
  }

  static String? _optionalId(Object? value) {
    if (value == null) return null;
    if (value is int) return value > 0 ? '$value' : null;
    if (value is num) {
      if (value <= 0 || value != value.toInt()) return null;
      return '${value.toInt()}';
    }
    final String text = value.toString().trim();
    if (text.isEmpty) return null;
    final int? parsed = int.tryParse(text);
    if (parsed != null) return parsed > 0 ? '$parsed' : null;
    return text;
  }

  static String _requiredString(Object? value) {
    final String? text = _optionalString(value);
    if (text == null) {
      throw _malformed('服务返回的数据无法识别，请稍后重试。');
    }
    return text;
  }

  static String? _optionalString(Object? value) {
    if (value == null) return null;
    if (value is! String) {
      return value.toString().trim().isEmpty ? null : value.toString().trim();
    }
    final String text = value.trim();
    return text.isEmpty ? null : text;
  }

  static int _requiredInt(Object? value) {
    if (value is int) return value;
    if (value is num && value == value.toInt()) return value.toInt();
    if (value is String) {
      final int? parsed = int.tryParse(value.trim());
      if (parsed != null) return parsed;
    }
    throw _malformed('服务返回的数据无法识别，请稍后重试。');
  }

  static bool _requiredBool(Object? value) {
    if (value is bool) return value;
    final String? text = _optionalString(value);
    if (text == 'true') return true;
    if (text == 'false') return false;
    throw _malformed('服务返回的数据无法识别，请稍后重试。');
  }

  static bool? _optionalBool(Object? value) {
    if (value == null) return null;
    if (value is bool) return value;
    final String? text = _optionalString(value);
    if (text == 'true') return true;
    if (text == 'false') return false;
    return null;
  }

  static AuditFailure _malformed(String message) =>
      AuditFailure(AuditFailureKind.malformedResponse, message: message);

  static final RegExp _instantPattern = RegExp(
    r'^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d{1,3})?(?:Z|[+-]\d{2}:\d{2})$',
  );

  static DateTime _instant(String raw) {
    if (!_instantPattern.hasMatch(raw)) {
      throw _malformed('服务返回的数据无法识别，请稍后重试。');
    }
    final DateTime? parsed = DateTime.tryParse(raw);
    if (parsed == null) {
      throw _malformed('服务返回的数据无法识别，请稍后重试。');
    }
    return parsed.toUtc();
  }

  static final RegExp _businessDatePattern = RegExp(
    r'^(\d{4})-(\d{2})-(\d{2})$',
  );

  static DateTime _businessDateValue(Object? raw) {
    if (raw is! String) {
      throw _malformed('服务返回的统计窗口无法识别，请稍后重试。');
    }
    final RegExpMatch? match = _businessDatePattern.firstMatch(raw.trim());
    if (match == null) {
      throw _malformed('服务返回的统计窗口无法识别，请稍后重试。');
    }
    final int year = int.parse(match.group(1)!);
    final int month = int.parse(match.group(2)!);
    final int day = int.parse(match.group(3)!);
    final DateTime date = DateTime.utc(year, month, day);
    if (date.year != year || date.month != month || date.day != day) {
      throw _malformed('服务返回的统计窗口无法识别，请稍后重试。');
    }
    return date;
  }

  static String _businessDate(DateTime date) {
    String two(int value) => value.toString().padLeft(2, '0');
    return '${date.year.toString().padLeft(4, '0')}-'
        '${two(date.month)}-${two(date.day)}';
  }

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
  String toString() => 'BackendAdminAuditRepository(${baseUrl.resolve(path)})';
}
