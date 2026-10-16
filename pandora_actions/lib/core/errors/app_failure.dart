import 'dart:async';

import 'package:flutter/foundation.dart';

/// 两端共用的失败类别。
///
/// 页面、控制器与请求适配器一律使用 [AppFailure] 表达失败，不得各自定义
/// 异常类型，也不得用空结果、默认值或「成功」提示掩盖失败。
enum FailureKind {
  /// 后端业务契约或适配器尚未就绪：当前不能完成该操作，也绝不算成功。
  backendUnavailable,

  /// 网络不可达（DNS、连接、TLS、传输中断）。
  network,

  /// 请求超时。
  timeout,

  /// 凭据无效或已失效；服务端已判定当前会话不可用。
  unauthorized,

  /// 管理端准入被拒（含职位被降级为员工）。
  admissionDenied,

  /// 后端未给出管理端准入结论（契约未就绪）→ 失败关闭。
  admissionUnavailable,

  /// 其它权限不足。
  forbidden,

  /// 目标不存在。
  notFound,

  /// 并发冲突（数据已被他人修改）。
  conflict,

  /// 提交内容未通过校验。
  validation,

  /// 触发限流。
  rateLimited,

  /// 服务端处理失败。
  server,

  /// 操作被取消（如页面离开、请求作废）。
  cancelled,

  /// 响应无法识别（格式错误、字段缺失）。
  malformedResponse,

  /// 本机安全存储读写失败。
  storage,

  /// 已有同类操作正在处理中。
  busy,

  /// 未归类失败。
  unknown,
}

/// 统一失败类型：两端、所有页面与请求适配器共用的唯一失败表达。
///
/// 约定：
/// - [userMessage] 是可直接展示给用户的中文说明，不得包含凭据或堆栈；
/// - [cause] / [stackTrace] 只用于诊断，不写入界面；
/// - 失败不会伪装成成功：适配器未就绪时使用 [AppFailure.backendUnavailable]。
@immutable
class AppFailure implements Exception {
  const AppFailure(
    this.kind, {
    this.code,
    this.message,
    this.statusCode,
    this.fieldName,
    this.cause,
    this.stackTrace,
    this.developerDetail,
  });

  /// 后端契约或适配器尚未就绪。
  factory AppFailure.backendUnavailable({
    String? code,
    String? message,
    int? statusCode,
    Object? cause,
    StackTrace? stackTrace,
    String? developerDetail,
  }) =>
      AppFailure(
        FailureKind.backendUnavailable,
        code: code,
        message: message,
        statusCode: statusCode,
        cause: cause,
        stackTrace: stackTrace,
        developerDetail: developerDetail,
      );

  factory AppFailure.network({
    String? code,
    String? message,
    int? statusCode,
    Object? cause,
    StackTrace? stackTrace,
    String? developerDetail,
  }) =>
      AppFailure(
        FailureKind.network,
        code: code,
        message: message,
        statusCode: statusCode,
        cause: cause,
        stackTrace: stackTrace,
        developerDetail: developerDetail,
      );

  factory AppFailure.timeout({
    String? code,
    String? message,
    int? statusCode,
    Object? cause,
    StackTrace? stackTrace,
    String? developerDetail,
  }) =>
      AppFailure(
        FailureKind.timeout,
        code: code,
        message: message,
        statusCode: statusCode,
        cause: cause,
        stackTrace: stackTrace,
        developerDetail: developerDetail,
      );

  /// 凭据无效或已失效。收到该失败时应清除本机会话。
  factory AppFailure.unauthorized({
    String? code,
    String? message,
    int? statusCode,
    Object? cause,
    StackTrace? stackTrace,
    String? developerDetail,
  }) =>
      AppFailure(
        FailureKind.unauthorized,
        code: code,
        message: message,
        statusCode: statusCode,
        cause: cause,
        stackTrace: stackTrace,
        developerDetail: developerDetail,
      );

  /// 管理端准入被拒：不得进入管理端工作区，也不得据此退出员工端。
  ///
  /// 只能由知道后端准入契约的适配器构造；不得凭 403 或角色名推断。
  factory AppFailure.admissionDenied({
    String? code,
    String? message,
    int? statusCode,
    Object? cause,
    StackTrace? stackTrace,
    String? developerDetail,
  }) =>
      AppFailure(
        FailureKind.admissionDenied,
        code: code,
        message: message ?? '没有管理端登录资格。',
        statusCode: statusCode,
        cause: cause,
        stackTrace: stackTrace,
        developerDetail: developerDetail,
      );

  /// 后端未给出管理端准入结论（例如契约未就绪）：失败关闭，不进入工作区。
  ///
  /// 对外只说「暂时无法确认资格」；原因写入 [developerDetail]，不进界面。
  factory AppFailure.adminAdmissionUnavailable({
    String? code,
    String? message,
    int? statusCode,
    Object? cause,
    StackTrace? stackTrace,
    String? developerDetail,
  }) =>
      AppFailure(
        FailureKind.admissionUnavailable,
        code: code,
        message: message ?? '暂时无法确认管理端登录资格，请稍后重试。',
        statusCode: statusCode,
        cause: cause,
        stackTrace: stackTrace,
        developerDetail: developerDetail,
      );

  factory AppFailure.forbidden({
    String? code,
    String? message,
    int? statusCode,
    Object? cause,
    StackTrace? stackTrace,
    String? developerDetail,
  }) =>
      AppFailure(
        FailureKind.forbidden,
        code: code,
        message: message,
        statusCode: statusCode,
        cause: cause,
        stackTrace: stackTrace,
        developerDetail: developerDetail,
      );

  factory AppFailure.notFound({
    String? code,
    String? message,
    int? statusCode,
    Object? cause,
    StackTrace? stackTrace,
  }) =>
      AppFailure(
        FailureKind.notFound,
        code: code,
        message: message,
        statusCode: statusCode,
        cause: cause,
        stackTrace: stackTrace,
      );

  factory AppFailure.conflict({
    String? code,
    String? message,
    int? statusCode,
    Object? cause,
    StackTrace? stackTrace,
  }) =>
      AppFailure(
        FailureKind.conflict,
        code: code,
        message: message,
        statusCode: statusCode,
        cause: cause,
        stackTrace: stackTrace,
      );

  factory AppFailure.validation(
    String message, {
    String? fieldName,
    String? code,
    int? statusCode,
    Object? cause,
    StackTrace? stackTrace,
  }) =>
      AppFailure(
        FailureKind.validation,
        code: code,
        message: message,
        statusCode: statusCode,
        fieldName: fieldName,
        cause: cause,
        stackTrace: stackTrace,
      );

  factory AppFailure.rateLimited({
    String? code,
    String? message,
    int? statusCode,
    Object? cause,
    StackTrace? stackTrace,
  }) =>
      AppFailure(
        FailureKind.rateLimited,
        code: code,
        message: message,
        statusCode: statusCode,
        cause: cause,
        stackTrace: stackTrace,
      );

  factory AppFailure.server({
    int? statusCode,
    String? code,
    String? message,
    Object? cause,
    StackTrace? stackTrace,
    String? developerDetail,
  }) =>
      AppFailure(
        FailureKind.server,
        statusCode: statusCode,
        code: code,
        message: message,
        cause: cause,
        stackTrace: stackTrace,
        developerDetail: developerDetail,
      );

  factory AppFailure.cancelled({String? message}) =>
      AppFailure(FailureKind.cancelled, message: message);

  factory AppFailure.malformedResponse({
    String? code,
    String? message,
    int? statusCode,
    Object? cause,
    StackTrace? stackTrace,
    String? developerDetail,
  }) =>
      AppFailure(
        FailureKind.malformedResponse,
        code: code,
        message: message,
        statusCode: statusCode,
        cause: cause,
        stackTrace: stackTrace,
        developerDetail: developerDetail,
      );

  factory AppFailure.storage({
    String? message,
    Object? cause,
    StackTrace? stackTrace,
    String? developerDetail,
  }) =>
      AppFailure(
        FailureKind.storage,
        message: message,
        cause: cause,
        stackTrace: stackTrace,
        developerDetail: developerDetail,
      );

  factory AppFailure.busy({String? message}) =>
      AppFailure(FailureKind.busy, message: message);

  factory AppFailure.unknown({
    String? message,
    Object? cause,
    StackTrace? stackTrace,
  }) =>
      AppFailure(
        FailureKind.unknown,
        message: message,
        cause: cause,
        stackTrace: stackTrace,
      );

  /// 失败类别。
  final FailureKind kind;

  /// 后端契约码。由知道契约的适配器填充，本层不推断。
  final String? code;

  /// 明确的中文说明；为空时按 [kind] 使用默认文案。
  final String? message;

  final int? statusCode;

  /// 表单字段名（校验失败时用于定位）。
  final String? fieldName;

  /// 原始错误，仅诊断用，不展示。
  final Object? cause;

  final StackTrace? stackTrace;

  /// 开发记录用细节（例如接线错误的具体原因）。
  ///
  /// **不得**展示给用户：它只出现在 [diagnostic] 与开发日志里，
  /// 用户可见文案统一走 [userMessage]。
  final String? developerDetail;

  bool get isRetryable => switch (kind) {
        FailureKind.network ||
        FailureKind.timeout ||
        FailureKind.server ||
        FailureKind.rateLimited ||
        FailureKind.backendUnavailable =>
          true,
        _ => false,
      };

  /// 服务端已判定凭据不可用：应清除本机会话。
  bool get requiresReauthentication => kind == FailureKind.unauthorized;

  /// 会阻断管理端工作区（准入被拒或未给出准入结论）。
  bool get blocksAdminWorkspace =>
      kind == FailureKind.admissionDenied ||
      kind == FailureKind.admissionUnavailable;

  bool get isStorageFailure => kind == FailureKind.storage;

  /// 可展示给用户的中文说明。
  String get userMessage => message ?? _defaultUserMessage(kind);

  /// 诊断用字符串，不含凭据、不含堆栈。
  String get diagnostic =>
      'AppFailure(${kind.name}'
      '${code == null ? '' : ', code: $code'}'
      '${statusCode == null ? '' : ', status: $statusCode'}'
      '${developerDetail == null ? '' : ', detail: $developerDetail'})';

  @override
  String toString() => diagnostic;

  /// 按 HTTP 状态码分类，并**保留原始状态码**供调用方判断。
  ///
  /// `403` 一律映射为 [FailureKind.forbidden]；管理端准入拒绝必须由适配器
  /// 显式构造 [AppFailure.admissionDenied]，不得凭状态码或角色名推断。
  static AppFailure fromHttpStatus(
    int status, {
    String? code,
    String? message,
    String? fieldName,
    Object? cause,
    StackTrace? stackTrace,
    String? developerDetail,
  }) {
    return switch (status) {
      400 || 422 => AppFailure.validation(
          message ?? '提交的内容未通过校验。',
          fieldName: fieldName,
          code: code,
          statusCode: status,
          cause: cause,
          stackTrace: stackTrace,
        ),
      401 => AppFailure.unauthorized(
          code: code,
          message: message,
          statusCode: status,
          cause: cause,
          stackTrace: stackTrace,
          developerDetail: developerDetail,
        ),
      403 => AppFailure.forbidden(
          code: code,
          message: message,
          statusCode: status,
          cause: cause,
          stackTrace: stackTrace,
          developerDetail: developerDetail,
        ),
      404 => AppFailure.notFound(
          code: code,
          message: message,
          statusCode: status,
          cause: cause,
          stackTrace: stackTrace,
        ),
      409 => AppFailure.conflict(
          code: code,
          message: message,
          statusCode: status,
          cause: cause,
          stackTrace: stackTrace,
        ),
      429 => AppFailure.rateLimited(
          code: code,
          message: message,
          statusCode: status,
          cause: cause,
          stackTrace: stackTrace,
        ),
      >= 500 => AppFailure.server(
          statusCode: status,
          code: code,
          message: message,
          cause: cause,
          stackTrace: stackTrace,
          developerDetail: developerDetail,
        ),
      _ => AppFailure(
          FailureKind.unknown,
          statusCode: status,
          code: code,
          message: message,
          cause: cause,
          stackTrace: stackTrace,
        ),
    };
  }

  /// 把任意异常归一化为 [AppFailure]。
  ///
  /// 通过类型名识别 `dart:io` / `http` 的异常，避免在共享层 import
  /// `dart:io`（Web 入口无法编译）。
  static AppFailure from(Object error, [StackTrace? stackTrace]) {
    if (error is AppFailure) {
      return error;
    }
    if (error is TimeoutException) {
      return AppFailure.timeout(cause: error, stackTrace: stackTrace);
    }
    if (error is FormatException) {
      return AppFailure.malformedResponse(cause: error, stackTrace: stackTrace);
    }
    switch (error.runtimeType.toString()) {
      case 'SocketException':
      case 'HttpException':
      case 'WebSocketException':
      case 'ClientException':
      case 'HandshakeException':
        return AppFailure.network(cause: error, stackTrace: stackTrace);
      case 'MissingPluginException':
        return AppFailure.storage(
          cause: error,
          stackTrace: stackTrace,
          developerDetail: 'MissingPluginException：本机安全存储插件不可用。',
        );
    }
    return AppFailure.unknown(cause: error, stackTrace: stackTrace);
  }

  static String _defaultUserMessage(FailureKind kind) => switch (kind) {
        // 用户可见文案只说明「现在不行、可以怎么办」，
        // 不暴露契约状态、适配器、运行时上下文等实现细节。
        FailureKind.backendUnavailable => '服务暂时不可用，请稍后重试。',
        FailureKind.network => '网络不可达，请检查连接后重试。',
        FailureKind.timeout => '请求超时，请稍后重试。',
        FailureKind.unauthorized => '登录状态已失效，请重新登录。',
        FailureKind.admissionDenied => '没有管理端登录资格。',
        FailureKind.admissionUnavailable => '暂时无法确认管理端登录资格，请稍后重试。',
        FailureKind.forbidden => '当前账号没有执行该操作的权限。',
        FailureKind.notFound => '请求的内容不存在。',
        FailureKind.conflict => '数据已被其他操作修改，请刷新后重试。',
        FailureKind.validation => '提交的内容未通过校验。',
        FailureKind.rateLimited => '操作过于频繁，请稍后再试。',
        FailureKind.server => '服务端处理失败，请稍后重试。',
        FailureKind.cancelled => '操作已取消。',
        FailureKind.malformedResponse => '服务返回的数据无法识别，请联系管理员。',
        FailureKind.storage => '无法保存或读取本机登录状态，请稍后重试。',
        FailureKind.busy => '操作正在处理中，请稍候。',
        FailureKind.unknown => '操作失败，请重试。',
      };
}
