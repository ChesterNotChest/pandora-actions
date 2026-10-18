import 'package:pandora_actions/core/errors/app_failure.dart';

/// 组织架构模块与**共享失败类型**（`core/errors/app_failure.dart`，
/// `frontend--client-entrypoints` 的 `AppFailure` / `FailureKind`）的对齐点。
///
/// 本模块不定义自己的异常类型：读取与维护失败一律用 [AppFailure] 表达，
/// 页面直接展示 `userMessage`、按 `isRetryable` 决定是否给重试，绝不把失败
/// 伪装成空组织树、假负责人或成功提示。
///
/// 这里只承载组织模块特有的两件事：
/// 1. 未连接后端时的统一失败（生产入口已接入真实适配器；独立控件未注入时）；
/// 2. 供真实适配器使用的「组织模块后端稳定错误码 → 共享失败类别」映射，
///    错误表见 `backend--department` / `backend--team` / `backend--user-team` /
///    `backend--user-department` / `standard--backend-server-foundation`。
class OrganizationFailures {
  const OrganizationFailures._();

  /// 面向用户的失败说明：普通说法——组织数据暂时不可用、稍后重试。
  ///
  /// 不写内部异常、接口契约、端点、适配器或接入方式（那些只进
  /// [backendUnavailableDeveloperDetail] 与 coverage，不回显给用户）。
  static const String backendUnavailableMessage = '组织数据暂时不可用，请稍后重试。';

  /// 未连接的真实原因：**只用于诊断与覆盖记录，不进入界面文案**。
  static const String backendUnavailableDeveloperDetail =
      '未注入真实组织适配器（无 RuntimeScope 或未配置 PANDORA_API_BASE_URL）。';

  /// 未连接真实后端的统一失败（`FailureKind.backendUnavailable`）。
  ///
  /// [AppFailure.message] 是用户可见文案；真实原因只放在 `developerDetail`。
  static const AppFailure backendUnavailable = AppFailure(
    FailureKind.backendUnavailable,
    message: backendUnavailableMessage,
    developerDetail: backendUnavailableDeveloperDetail,
  );

  /// 供适配器使用：组织模块稳定错误码 → 共享失败类别。
  ///
  /// 无法识别返回 [FailureKind.unknown]：不猜测、也不当作成功。
  static FailureKind kindOfBackendCode(Object? code) {
    return switch (code) {
      'VALIDATION_FAILED' => FailureKind.validation,
      'UNAUTHENTICATED' => FailureKind.unauthorized,
      'FORBIDDEN' => FailureKind.forbidden,
      'NOT_FOUND' => FailureKind.notFound,
      'STATE_CONFLICT' => FailureKind.conflict,
      'RATE_LIMITED' => FailureKind.rateLimited,
      'INTERNAL_ERROR' => FailureKind.server,
      _ => FailureKind.unknown,
    };
  }

  /// 供适配器使用：按稳定错误码构造共享失败（本层不序列化、不猜端点）。
  static AppFailure fromBackendCode(
    Object? code, {
    String? message,
    String? fieldName,
  }) {
    final FailureKind kind = kindOfBackendCode(code);
    return AppFailure(
      kind,
      code: code is String ? code : null,
      message: message,
      fieldName: fieldName,
    );
  }

  /// 读取失败是否应呈现为「没有访问权限」而不是普通失败。
  ///
  /// `forbidden` 是已认证但无权限；`admissionDenied` 是管理端准入被拒
  /// （外壳会清除管理端登录态并回到登录页，页面仍如实显示失败）。
  static bool isAccessDenied(AppFailure failure) =>
      failure.kind == FailureKind.forbidden ||
      failure.kind == FailureKind.admissionDenied;

  /// 是否需要上报给会话控制器（`AuthSessionController.handleFailure`）：
  /// 仅凭据失效与管理端准入被拒。其它失败只由页面展示，不登出。
  static bool requiresSessionHandling(AppFailure failure) =>
      failure.requiresReauthentication || failure.blocksAdminWorkspace;

  /// 把单个字段错误（[AppFailure.fieldName]）还原为页面表单需要的字段错误表。
  static Map<String, String> fieldErrorsOf(AppFailure failure) {
    final String? field = failure.fieldName;
    if (field == null || field.isEmpty) return const <String, String>{};
    return <String, String>{field: failure.userMessage};
  }
}
