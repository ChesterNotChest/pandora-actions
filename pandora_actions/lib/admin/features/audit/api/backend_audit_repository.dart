import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../../core/api/transport_client.dart';
import '../../../../core/errors/app_failure.dart';
import '../audit_models.dart';
import '../audit_repository.dart';

/// 真实 `GET /api/audit-logs` 适配器。
///
/// 生成客户端尚未包含审计端点、且本轮禁止手改生成物，因此这里使用共享的
/// 传输客户端 [createTransportClient] 发真实 HTTP；响应仍按统一
/// `ApiResponse` 包络解析。等 parent 统一生成 OpenAPI/Dart 后，只需替换本文件
/// 的调用层，页面、控制器与模型不需要变化。
///
/// 安全边界：只解析允许的字段（时刻、操作者快照、动作、目标/关联类型与 id）；
/// 其它字段一律忽略且不保存，绝不把原始 JSON 放进模型或界面。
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
    final String? usedAuthorization = authorization();
    final http.Response response;
    try {
      response = await _client
          .get(_endpoint(query), headers: _headers(usedAuthorization))
          .timeout(requestTimeout);
    } on TimeoutException catch (error, stackTrace) {
      final failure = AppFailure.timeout(
        message: '读取系统日志超时，请稍后重试。',
        cause: error,
        stackTrace: stackTrace,
      );
      throw AuditFailure(
        AuditFailureKind.timeout,
        message: failure.userMessage,
      );
    } on Object catch (error, stackTrace) {
      final failure = AppFailure.from(error, stackTrace);
      final kind = switch (failure.kind) {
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
    return _decode(response, query, usedAuthorization);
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

  AuditPage _decode(
    http.Response response,
    AuditQuery query,
    String? usedAuthorization,
  ) {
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
      throw const AuditFailure(
        AuditFailureKind.malformedResponse,
        message: '服务返回的数据无法识别，请稍后重试。',
      );
    }
    if (envelope['success'] != true) {
      throw _failureForEnvelope(envelope, usedAuthorization, status: status);
    }
    final Object? data = envelope['data'];
    if (data is! Map) {
      throw const AuditFailure(
        AuditFailureKind.malformedResponse,
        message: '服务返回的数据无法识别，请稍后重试。',
      );
    }
    final Map<String, dynamic> page = <String, dynamic>{
      for (final MapEntry<dynamic, dynamic> entry in data.entries)
        entry.key.toString(): entry.value,
    };
    final Object? rawItems = page['items'];
    if (rawItems is! List) {
      throw const AuditFailure(
        AuditFailureKind.malformedResponse,
        message: '服务返回的数据无法识别，请稍后重试。',
      );
    }
    final int responsePage = _requiredInt(page['page'], field: 'page');
    final int responseSize = _requiredInt(page['size'], field: 'size');
    final int total = _requiredInt(page['total'], field: 'total');
    final Object? rawLast = page['last'];
    if (rawLast is! bool) {
      throw const AuditFailure(
        AuditFailureKind.malformedResponse,
        message: '服务返回的数据无法识别，请稍后重试。',
      );
    }
    if (responsePage != query.page || responseSize != query.size) {
      throw const AuditFailure(
        AuditFailureKind.malformedResponse,
        message: '服务返回的分页信息与请求不一致，请稍后重试。',
      );
    }
    if (responsePage < 0 || responseSize < 1 || total < 0) {
      throw const AuditFailure(
        AuditFailureKind.malformedResponse,
        message: '服务返回的数据无法识别，请稍后重试。',
      );
    }
    if (rawItems.length > responseSize) {
      throw const AuditFailure(
        AuditFailureKind.malformedResponse,
        message: '服务返回的数据无法识别，请稍后重试。',
      );
    }
    final List<AuditEntry> items = <AuditEntry>[];
    for (final Object? raw in rawItems) {
      if (raw is! Map) {
        throw const AuditFailure(
          AuditFailureKind.malformedResponse,
          message: '服务返回的数据无法识别，请稍后重试。',
        );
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
      last: rawLast,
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
    Map<String, dynamic> envelope,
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
    final String id = _requiredId(raw['id'], field: 'id');
    final String occurredAtText = _requiredString(
      raw['occurredAt'],
      field: 'occurredAt',
    );
    final String actorUserId = _requiredId(
      _firstPresent(raw, const <String>['actorUserId', 'actorId']),
      field: 'actorUserId',
    );
    final String action = _requiredString(
      _firstPresent(raw, const <String>['action', 'actionCode']),
      field: 'action',
    );
    final String targetType = _requiredString(
      raw['targetType'],
      field: 'targetType',
    );
    final String? targetId = _optionalId(raw['targetId'], field: 'targetId');
    if (targetId == null &&
        targetType.trim() != AuditTargetType.goalHome.code) {
      throw const AuditFailure(
        AuditFailureKind.malformedResponse,
        message: '服务返回的数据无法识别，请稍后重试。',
      );
    }
    final String? relatedType = _optionalString(
      raw['relatedType'],
      field: 'relatedType',
    );
    final String? relatedId = _optionalId(raw['relatedId'], field: 'relatedId');
    if ((relatedType == null) != (relatedId == null)) {
      throw const AuditFailure(
        AuditFailureKind.malformedResponse,
        message: '服务返回的数据无法识别，请稍后重试。',
      );
    }
    return AuditEntry(
      id: id,
      occurredAt: _instant(occurredAtText),
      actorUserId: actorUserId,
      actorName: _optionalString(raw['actorName'], field: 'actorName') ?? '',
      actorPosition:
          _optionalString(raw['actorPosition'], field: 'actorPosition') ?? '',
      actionCode: action,
      targetTypeCode: targetType,
      targetId: targetId,
      relatedTypeCode: relatedType,
      relatedId: relatedId,
    );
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

  static String _requiredId(Object? value, {required String field}) {
    final String? id = _optionalId(value, field: field);
    if (id == null) throw _malformed();
    return id;
  }

  static String? _optionalId(Object? value, {required String field}) {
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

  static String _requiredString(Object? value, {required String field}) {
    final String? text = _optionalString(value, field: field);
    if (text == null) throw _malformed();
    return text;
  }

  static String? _optionalString(Object? value, {required String field}) {
    if (value == null) return null;
    if (value is! String) {
      return value.toString().trim().isEmpty ? null : value.toString().trim();
    }
    final String text = value.trim();
    return text.isEmpty ? null : text;
  }

  static int _requiredInt(Object? value, {required String field}) {
    if (value is int) return value;
    if (value is num && value == value.toInt()) return value.toInt();
    if (value is String) {
      final int? parsed = int.tryParse(value.trim());
      if (parsed != null) return parsed;
    }
    throw _malformed();
  }

  static AuditFailure _malformed() => const AuditFailure(
    AuditFailureKind.malformedResponse,
    message: '服务返回的数据无法识别，请稍后重试。',
  );

  static final RegExp _instantPattern = RegExp(
    r'^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d{1,3})?(?:Z|[+-]\d{2}:\d{2})$',
  );

  static DateTime _instant(String raw) {
    if (!_instantPattern.hasMatch(raw)) throw _malformed();
    final DateTime? parsed = DateTime.tryParse(raw);
    if (parsed == null) throw _malformed();
    return parsed.toUtc();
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
