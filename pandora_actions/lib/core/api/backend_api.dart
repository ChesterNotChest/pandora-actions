import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:chopper/chopper.dart' as chopper;
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

import '../errors/app_failure.dart';
import '../runtime/runtime_scope.dart';
import 'generated/client_index.dart';
import 'generated/openapi.swagger.dart' show $JsonSerializableConverter;
import 'conditional_read_cache.dart';
import 'transport_client.dart';

/// 后端非 2xx / `success=false` 响应里仍然携带的业务数据。
///
/// 典型场景是日志保存的分阶段结果：原文已保存、报告生成失败，HTTP 仍是非
/// 2xx 且 `success=false`，但 `data` 里的 `saved`、`journal`、`generation`
/// 是服务端已提交的事实。适配器不能把失败改写成成功，也不能丢掉这些事实；
/// 把它们放进 [AppFailure.cause]，由知道该业务合同的适配器读取并校验。
///
/// [data] 已递归转换为普通 JSON（Map/List/primitive/null）。[toString] 不输出
/// body，避免日志泄露原文或凭据。
class BackendFailurePayload {
  const BackendFailurePayload({
    required this.data,
    this.code,
    this.message,
    this.fields = const <String, String>{},
  });

  /// 已提交阶段的数据；可能是 Map/List/primitive。
  final Object? data;

  final String? code;
  final String? message;
  final Map<String, String> fields;

  @override
  String toString() =>
      'BackendFailurePayload(code: ${code ?? '-'}, '
      'hasData: ${data != null}, '
      'fields: ${fields.keys.join(',')})';
}

/// 条件读取的已解包表示，以及该次是否得到服务端 304 确认。
class ConditionalReadResult {
  const ConditionalReadResult({required this.data, required this.notModified});
  final dynamic data;
  final bool notModified;
}

/// 两端共享的后端调用入口。
///
/// 页面模型与领域端口不直接消费 generated DTO：由各模块的适配器调用
/// [invoke]，拿回普通 JSON（Map/List/primitive/null），再转换到自己的模型。
///
/// 契约事实：
/// - 传输层由 `openapi/openapi.json` 派生的 [Openapi] 客户端生成，不手写端点；
/// - 请求 DTO 一律使用 generated 类型，响应先 `toJson()` 再递归转成 JSON；
/// - 只有 `success=true` 的 `data` 会返回；HTTP 非 2xx 与 2xx+`success=false`
///   一律抛 [AppFailure]；
/// - 非 2xx 的 JSON 在 Chopper 里位于 `response.error` / `response.bodyString`，
///   本类同时读取三者，保留稳定的 code/message/fields；
/// - 失败响应若携带非空 `data`，其普通 JSON 放在 [AppFailure.cause] 的
///   [BackendFailurePayload] 中，不丢失分阶段结果，也不把失败当成功；
/// - 401 映射 [FailureKind.unauthorized] 并触发 [onUnauthorized]；
/// - 403 映射 [FailureKind.forbidden]，**不清会话**；
/// - 带 `adminAdmission=DENIED` 字段的 403 映射 [FailureKind.admissionDenied]，
///   供管理端清理自己的登录态；
/// - 超时映射 [FailureKind.timeout]，网络异常映射 [FailureKind.network]。
class BackendApi {
  /// 创建真实调用入口。
  ///
  /// [token] 返回原始令牌（可带或不带 `Bearer `），[authorization] 统一补前缀。
  factory BackendApi({
    required Uri baseUrl,
    required String? Function() token,
    void Function()? onUnauthorized,
    http.Client? httpClient,
    Duration requestTimeout = const Duration(seconds: 30),
  }) {
    final client = httpClient ?? createTransportClient();
    return BackendApi._(
      baseUrl: baseUrl,
      token: token,
      onUnauthorized: onUnauthorized,
      httpClient: client,
      ownsHttpClient: httpClient == null,
      requestTimeout: requestTimeout,
    );
  }

  /// 从运行时上下文创建：基地址来自 `PANDORA_API_BASE_URL`，令牌来自当前
  /// 本机会话。基地址缺失或不是绝对 http(s) 地址时明确抛错，不退回假地址。
  ///
  /// 会话类失败（401 与带 `adminAdmission=DENIED` 的 403）交给共享会话控制器：
  /// - 普通 403 不清会话；
  /// - 只有失败请求所用凭据仍等于**当前**凭据时才清除，避免旧请求的 401
  ///   把后来成功登录的新会话清掉。
  factory BackendApi.fromRuntime(
    RuntimeHandle runtime, {
    http.Client? httpClient,
  }) {
    final baseUrl = runtime.info.apiBaseUrl;
    if (!_usableBaseUrl(baseUrl)) {
      throw StateError(
        'PANDORA_API_BASE_URL 未配置或不是绝对 http(s) 地址，无法创建 BackendApi。',
      );
    }
    final client = httpClient ?? createTransportClient();
    final api = BackendApi._(
      baseUrl: baseUrl!,
      token: () => runtime.session.session?.token,
      onUnauthorized: null,
      httpClient: client,
      ownsHttpClient: httpClient == null,
      requestTimeout: const Duration(seconds: 30),
      runtimeSessionFailure: (failure, usedAuthorization) {
        final current = runtime.session.session?.token;
        if (current == null || usedAuthorization == null) {
          return;
        }
        if (_authorizationFor(usedAuthorization) !=
            _authorizationFor(current)) {
          // 发起请求的凭据已不是当前凭据：这是旧请求的失败，不得清掉新会话。
          return;
        }
        if (failure.kind == FailureKind.unauthorized ||
            failure.kind == FailureKind.admissionDenied) {
          unawaited(runtime.session.handleFailure(failure));
        }
      },
    );
    var currentSession = runtime.session.session;
    void onSessionChanged() {
      final next = runtime.session.session;
      if (!identical(currentSession, next)) {
        currentSession = next;
        api.clearConditionalCache();
      }
    }

    runtime.session.addListener(onSessionChanged);
    api._detachSessionListener = () =>
        runtime.session.removeListener(onSessionChanged);
    return api;
  }

  BackendApi._({
    required this.baseUrl,
    required this._token,
    required this.onUnauthorized,
    required this._httpClient,
    required this._ownsHttpClient,
    required this.requestTimeout,
    this._runtimeSessionFailure,
  }) {
    client = Openapi.create(
      baseUrl: baseUrl,
      httpClient: _httpClient,
      converter: _ConditionalResponseConverter(),
    );
  }

  /// 由 OpenAPI 契约生成的客户端；调用方只通过 [invoke] 使用它。
  late final Openapi client;

  final Uri baseUrl;
  final void Function()? onUnauthorized;
  final Duration requestTimeout;

  final String? Function() _token;
  final http.Client _httpClient;
  final bool _ownsHttpClient;
  final _conditionalCache = ConditionalReadCache();
  String? _cacheAuthorization;
  void Function()? _detachSessionListener;
  final void Function(AppFailure failure, String? usedAuthorization)?
  _runtimeSessionFailure;

  /// 当前请求头值；没有令牌时为 null。原始令牌不会进入日志或异常。
  String? get authorization {
    final raw = _token()?.trim();
    if (raw == null || raw.isEmpty) {
      return null;
    }
    return _authorizationFor(raw);
  }

  /// 执行一次生成的请求并解包统一响应体。
  ///
  /// 只能在适配器内部使用；页面不得直接获得 [Openapi] 或 generated DTO。
  Future<dynamic> invoke(
    Future<chopper.Response<dynamic>> Function(
      Openapi client,
      String? authorization,
    )
    request, {
    Duration? requestTimeout,
  }) async {
    final usedAuthorization = authorization;
    try {
      final response = await request(
        client,
        usedAuthorization,
      ).timeout(requestTimeout ?? this.requestTimeout);
      return _decode(response, usedAuthorization);
    } on TimeoutException catch (error, stackTrace) {
      throw AppFailure.timeout(
        message: '请求超时，请稍后重试。',
        cause: error,
        stackTrace: stackTrace,
      );
    } on FormatException catch (error, stackTrace) {
      throw AppFailure.malformedResponse(
        cause: error,
        stackTrace: stackTrace,
        developerDetail: '响应数据不符合生成契约。',
      );
    } on TypeError catch (error, stackTrace) {
      throw AppFailure.malformedResponse(
        cause: error,
        stackTrace: stackTrace,
        developerDetail: '响应数据不符合生成契约。',
      );
    } on AppFailure {
      rethrow;
    } on Object catch (error, stackTrace) {
      throw AppFailure.from(error, stackTrace);
    }
  }

  /// 首次/主动读取不发送条件头，并为相同查询播种缓存。
  Future<dynamic> invokeFull({
    required String cacheKey,
    required Future<chopper.Response<dynamic>> Function(
      Openapi client,
      String? authorization,
    )
    request,
  }) async => (await _readConditional(
    cacheKey: cacheKey,
    conditional: false,
    request: (client, authorization, _) => request(client, authorization),
  )).data;

  /// 轮询通过生成客户端发起请求；只有有效的 304 才读取同代次缓存。
  Future<ConditionalReadResult> invokeConditional({
    required String cacheKey,
    required Future<chopper.Response<dynamic>> Function(
      Openapi client,
      String? authorization,
      String? ifNoneMatch,
    )
    request,
  }) =>
      _readConditional(cacheKey: cacheKey, conditional: true, request: request);

  void clearConditionalCache() => _conditionalCache.clear();

  Future<ConditionalReadResult> _readConditional({
    required String cacheKey,
    required bool conditional,
    required Future<chopper.Response<dynamic>> Function(
      Openapi client,
      String? authorization,
      String? ifNoneMatch,
    )
    request,
  }) async {
    final usedAuthorization = authorization;
    if (_cacheAuthorization != usedAuthorization) {
      clearConditionalCache();
      _cacheAuthorization = usedAuthorization;
    }
    final key =
        '${sha256.convert(utf8.encode(usedAuthorization ?? ''))}:$cacheKey';
    final token = _conditionalCache.beginRequest(key);
    void requireCurrent() {
      if (authorization != usedAuthorization ||
          !_conditionalCache.isCurrent(key, token)) {
        throw const AppFailure(FailureKind.cancelled);
      }
    }

    try {
      final entry = conditional ? _conditionalCache.read(key, token) : null;
      var response = await request(
        client,
        usedAuthorization,
        entry?.etag,
      ).timeout(requestTimeout);
      requireCurrent();
      if (response.statusCode == 304) {
        final current = _conditionalCache.read(key, token);
        if (conditional && current != null && entry != null) {
          return ConditionalReadResult(data: current.data, notModified: true);
        }
        // 服务端错误地返回了无本地表示的 304；只用当前请求重试一次完整读取。
        response = await request(
          client,
          usedAuthorization,
          null,
        ).timeout(requestTimeout);
        requireCurrent();
        if (response.statusCode == 304) {
          throw AppFailure.malformedResponse(statusCode: 304);
        }
      }
      final data = _decode(response, usedAuthorization);
      requireCurrent();
      final etag = response.headers.entries
          .where((header) => header.key.toLowerCase() == 'etag')
          .map((header) => header.value)
          .firstOrNull;
      _conditionalCache.write(key, token, etag, data);
      return ConditionalReadResult(data: data, notModified: false);
    } on TimeoutException catch (error, stackTrace) {
      throw AppFailure.timeout(cause: error, stackTrace: stackTrace);
    } on AppFailure catch (failure) {
      if (_conditionalCache.isCurrent(key, token) &&
          (failure.kind == FailureKind.unauthorized ||
              failure.kind == FailureKind.forbidden ||
              failure.kind == FailureKind.admissionDenied)) {
        clearConditionalCache();
      }
      rethrow;
    } on Object catch (error, stackTrace) {
      throw AppFailure.from(error, stackTrace);
    } finally {
      _conditionalCache.finishRequest(key, token);
    }
  }

  /// 经同一认证/TLS 客户端读取头像字节。
  ///
  /// 头像不是 generated OpenAPI 客户端可表达的统一 JSON 响应，因此这里仍复用
  /// [BackendApi] 的 baseUrl、token、超时、失败映射与会话失效通知，不新开裸
  /// HTTP 分支。非 2xx 按统一错误结构解析后抛出 [AppFailure]。
  Future<Uint8List> fetchAvatar(String userId) async {
    if (!RegExp(r'^\d+$').hasMatch(userId)) {
      throw ArgumentError.value(userId, 'userId', '用户标识必须是数字');
    }
    return fetchBinary('/api/users/$userId/avatar', label: '头像');
  }

  /// 经同一认证/TLS 客户端读取非 JSON（原始字节）响应。
  ///
  /// [path] 必须是服务端下发的受控路径（不得由客户端拼 OSS 地址或密钥）；
  /// 仍复用 [BackendApi] 的 baseUrl、token、超时、失败映射与会话失效通知。
  /// 非 2xx 按统一错误结构解析后抛出 [AppFailure]；空 2xx 视为响应损坏。
  Future<Uint8List> fetchBinary(String path, {String label = '文件'}) async {
    final usedAuthorization = authorization;
    final request = http.Request('GET', baseUrl.resolve(path));
    if (usedAuthorization != null) {
      request.headers['Authorization'] = usedAuthorization;
    }
    try {
      final response = await _send(request).timeout(requestTimeout);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (response.bodyBytes.isEmpty) {
          throw AppFailure.malformedResponse(
            statusCode: response.statusCode,
            developerDetail: '$label响应为空。',
          );
        }
        return Uint8List.fromList(response.bodyBytes);
      }
      throw _failure(
        response.statusCode,
        _jsonEnvelope(response.body),
        usedAuthorization,
      );
    } on TimeoutException catch (error, stackTrace) {
      throw AppFailure.timeout(
        message: '$label读取超时，请稍后重试。',
        cause: error,
        stackTrace: stackTrace,
      );
    } on AppFailure {
      rethrow;
    } on Object catch (error, stackTrace) {
      throw AppFailure.from(error, stackTrace);
    }
  }

  /// 经同一认证/TLS 客户端上传本人头像，返回服务端受控的 `avatarUrl`。
  Future<String> uploadOwnAvatar({
    required Uint8List bytes,
    required String filename,
    required String contentType,
  }) async {
    final usedAuthorization = authorization;
    final request = http.MultipartRequest(
      'POST',
      baseUrl.resolve('/api/profile/avatar'),
    );
    if (usedAuthorization != null) {
      request.headers['Authorization'] = usedAuthorization;
    }
    // 服务端忽略客户端文件名/MIME，只按真实字节识别；这里保留参数是为了
    // 让传输层语义完整，不在客户端做安全判断。
    request.files.add(
      http.MultipartFile.fromBytes('file', bytes, filename: filename),
    );
    try {
      final response = await _send(request).timeout(requestTimeout);
      final envelope = _jsonEnvelope(response.body);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw _failure(response.statusCode, envelope, usedAuthorization);
      }
      if (envelope == null || envelope['success'] != true) {
        throw _failure(response.statusCode, envelope, usedAuthorization);
      }
      final data = envelope['data'];
      if (data is Map && data['avatarUrl'] is String) {
        return data['avatarUrl'] as String;
      }
      throw AppFailure.malformedResponse(
        statusCode: response.statusCode,
        developerDetail: '头像上传响应缺少 avatarUrl。',
      );
    } on TimeoutException catch (error, stackTrace) {
      throw AppFailure.timeout(
        message: '头像上传超时，请稍后重试。',
        cause: error,
        stackTrace: stackTrace,
      );
    } on AppFailure {
      rethrow;
    } on Object catch (error, stackTrace) {
      throw AppFailure.from(error, stackTrace);
    }
  }

  Future<http.Response> _send(http.BaseRequest request) async =>
      http.Response.fromStream(await _httpClient.send(request));

  Map<String, dynamic>? _jsonEnvelope(String body) {
    final text = body.trim();
    if (text.isEmpty) return null;
    try {
      final decoded = jsonDecode(text);
      if (decoded is Map) {
        return <String, dynamic>{
          for (final entry in decoded.entries)
            entry.key.toString(): _asJson(entry.value),
        };
      }
    } on FormatException {
      return null;
    }
    return null;
  }

  /// 释放本类自行创建的底层 HTTP 客户端；注入的客户端由调用方管理。
  void close() {
    _detachSessionListener?.call();
    _detachSessionListener = null;
    clearConditionalCache();
    if (_ownsHttpClient) {
      _httpClient.close();
    }
  }

  dynamic _decode(
    chopper.Response<dynamic> response,
    String? usedAuthorization,
  ) {
    final status = response.statusCode;
    dynamic body;
    try {
      // 2xx 优先解析原始 JSON 字符串：generated DTO 会把日期字段先转成
      // DateTime（非法日期被归一化、带时区串丢失原始字面量），而手写领域
      // 模型要求按协议原始 `yyyy-MM-dd` 严格解析并拒绝非法日期/时区漂移。
      final rawText = response.bodyString.trim();
      if (status >= 200 && status < 300 && rawText.isNotEmpty) {
        try {
          body = _asJson(jsonDecode(rawText));
        } on FormatException {
          final raw = response.body ?? response.error;
          body = _asResponseBody(raw, parseString: false);
        }
      } else {
        // Chopper 对非 2xx 把转换后的错误放在 response.error，body 为 null；
        // 未提供 errorConverter 时 error 是原始字符串，bodyString 同样可读。
        final raw = response.body ?? response.error;
        body = raw != null
            ? _asResponseBody(raw, parseString: status < 200 || status >= 300)
            : _asResponseBody(
                response.bodyString,
                parseString: status < 200 || status >= 300,
              );
      }
    } on Object {
      if (status >= 200 && status < 300) {
        throw AppFailure.malformedResponse(
          statusCode: status,
          developerDetail: '响应体不是可识别的 JSON 对象或 generated DTO。',
        );
      }
      throw _attachFailure(_failure(status, null, usedAuthorization), null);
    }

    final envelope = body is Map
        ? <String, dynamic>{
            for (final entry in body.entries)
              entry.key.toString(): _asJson(entry.value),
          }
        : null;

    if (status < 200 || status >= 300) {
      throw _failure(status, envelope, usedAuthorization);
    }
    if (status == 204 && body == null) {
      return null;
    }
    if (envelope == null) {
      throw AppFailure.malformedResponse(
        statusCode: status,
        developerDetail: '成功响应缺少统一 ApiResponse 对象。',
      );
    }
    if (envelope['success'] != true) {
      throw _failure(status, envelope, usedAuthorization);
    }
    return _asJson(envelope['data']);
  }

  AppFailure _failure(
    int status,
    Map<String, dynamic>? envelope,
    String? usedAuthorization,
  ) {
    final rawError = envelope?['error'];
    final error = rawError is Map
        ? <String, dynamic>{
            for (final entry in rawError.entries)
              entry.key.toString(): entry.value,
          }
        : null;
    final code = error?['code']?.toString();
    final message = error?['message']?.toString();
    final fields = _stringFields(error?['fields']);
    final adminDenied =
        fields['adminAdmission']?.toUpperCase() == 'DENIED' ||
        fields['adminadmission']?.toUpperCase() == 'DENIED';
    final statusCode = status >= 400 ? status : null;
    final validationField = _firstField(fields);

    late final AppFailure failure;
    if (status == 401 || code == 'UNAUTHENTICATED') {
      failure = AppFailure.unauthorized(
        code: code,
        message: message,
        statusCode: statusCode,
        developerDetail: 'HTTP $status ${code ?? ''}'.trim(),
      );
    } else if (status == 403 || code == 'FORBIDDEN') {
      failure = adminDenied
          ? AppFailure.admissionDenied(
              code: code,
              message: message,
              statusCode: statusCode,
              developerDetail: 'HTTP $status ${code ?? ''}'.trim(),
            )
          : AppFailure.forbidden(
              code: code,
              message: message,
              statusCode: statusCode,
              developerDetail: 'HTTP $status ${code ?? ''}'.trim(),
            );
    } else if (status == 400 || status == 422 || code == 'VALIDATION_FAILED') {
      failure = AppFailure.validation(
        message ?? '提交的内容未通过校验。',
        fieldName: validationField,
        code: code,
        statusCode: statusCode,
      );
    } else if (status == 404 || code == 'NOT_FOUND') {
      failure = AppFailure.notFound(
        code: code,
        message: message,
        statusCode: statusCode,
      );
    } else if (status == 409 || code == 'STATE_CONFLICT') {
      failure = AppFailure.conflict(
        code: code,
        message: message,
        statusCode: statusCode,
      );
    } else if (status == 429 || code == 'RATE_LIMITED') {
      failure = AppFailure.rateLimited(
        code: code,
        message: message,
        statusCode: statusCode,
      );
    } else if (status >= 500 ||
        code == 'INTERNAL_ERROR' ||
        code == 'AI_UPSTREAM_FAILED') {
      failure = AppFailure.server(
        statusCode: statusCode,
        code: code,
        message: message,
        developerDetail: 'HTTP $status ${code ?? ''}'.trim(),
      );
    } else if (code != null || status >= 400) {
      failure = AppFailure.server(
        statusCode: statusCode,
        code: code,
        message: message,
        developerDetail: '无法归类的失败：HTTP $status ${code ?? ''}'.trim(),
      );
    } else {
      failure = AppFailure.malformedResponse(
        statusCode: statusCode,
        developerDetail: '响应既不是成功载荷，也没有可识别的错误对象。',
      );
    }

    if (failure.kind == FailureKind.unauthorized) {
      _notifyUnauthorized();
    }
    if (failure.kind == FailureKind.unauthorized ||
        failure.kind == FailureKind.admissionDenied) {
      _notifyRuntimeSessionFailure(failure, usedAuthorization);
    }
    return _attachFailure(failure, envelope);
  }

  /// 保留失败响应里已提交阶段的数据与全部字段级错误，但**不**把失败改成成功。
  AppFailure _attachFailure(
    AppFailure failure,
    Map<String, dynamic>? envelope,
  ) {
    final rawError = envelope?['error'];
    final error = rawError is Map ? rawError : null;
    final fields = _stringFields(error?['fields']);
    final data = envelope?['data'];
    if (data == null && fields.isEmpty) {
      return failure;
    }
    final payload = data == null
        ? null
        : BackendFailurePayload(
            code: failure.code,
            message: failure.message,
            fields: fields,
            data: _asJson(data),
          );
    return AppFailure(
      failure.kind,
      code: failure.code,
      message: failure.message,
      statusCode: failure.statusCode,
      fieldName: failure.fieldName,
      fields: fields,
      cause: payload ?? failure.cause,
      stackTrace: failure.stackTrace,
      developerDetail: failure.developerDetail,
    );
  }

  void _notifyUnauthorized() {
    try {
      onUnauthorized?.call();
    } on Object {
      // 会话失效回调本身失败不改变已确定的认证失败分类。
    }
  }

  void _notifyRuntimeSessionFailure(
    AppFailure failure,
    String? usedAuthorization,
  ) {
    try {
      _runtimeSessionFailure?.call(failure, usedAuthorization);
    } on Object {
      // 回调失败不改变已确定的认证失败分类。
    }
  }

  static bool _usableBaseUrl(Uri? value) =>
      value != null &&
      (value.scheme == 'http' || value.scheme == 'https') &&
      value.host.isNotEmpty;

  static String _authorizationFor(String raw) {
    final token = raw.trim();
    if (token.toLowerCase().startsWith('bearer ')) {
      return token;
    }
    return 'Bearer $token';
  }

  static dynamic _asResponseBody(dynamic value, {required bool parseString}) {
    if (value == null) {
      return null;
    }
    if (value is String) {
      final text = value.trim();
      if (text.isEmpty) {
        return null;
      }
      if (parseString) {
        try {
          return _asJson(jsonDecode(text));
        } on FormatException {
          // 纯文本错误体保留为字符串，交给状态码映射。
          return value;
        }
      }
    }
    return _asJson(value);
  }

  static dynamic _asJson(dynamic value) {
    if (value == null || value is num || value is bool || value is String) {
      return value;
    }
    if (value is DateTime) {
      return value.toUtc().toIso8601String();
    }
    if (value is Map) {
      return <String, dynamic>{
        for (final entry in value.entries)
          entry.key.toString(): _asJson(entry.value),
      };
    }
    if (value is Iterable) {
      return <dynamic>[for (final item in value) _asJson(item)];
    }
    try {
      final dynamic generated = value;
      final dynamic encoded = generated.toJson();
      if (identical(encoded, value)) {
        throw const FormatException('toJson() 未返回可转换的数据');
      }
      return _asJson(encoded);
    } on NoSuchMethodError {
      throw const FormatException('响应对象不是可序列化的 generated DTO');
    } on FormatException {
      rethrow;
    } on Object catch (error) {
      throw FormatException('响应对象无法转换为 JSON：$error');
    }
  }

  static Map<String, String> _stringFields(dynamic value) {
    if (value is! Map) {
      return const <String, String>{};
    }
    return <String, String>{
      for (final entry in value.entries)
        if (entry.value != null) entry.key.toString(): entry.value.toString(),
    };
  }

  static String? _firstField(Map<String, String> fields) =>
      fields.keys.isEmpty ? null : fields.keys.first;
}

/// 304 没有 JSON 正文，不送入 DTO 解码；其它响应沿用生成转换器。
class _ConditionalResponseConverter extends $JsonSerializableConverter {
  @override
  FutureOr<chopper.Response<ResultType>> convertResponse<ResultType, Item>(
    chopper.Response response,
  ) {
    if (response.statusCode == 304) {
      return chopper.Response<ResultType>(response.base, null);
    }
    return super.convertResponse<ResultType, Item>(response);
  }
}
