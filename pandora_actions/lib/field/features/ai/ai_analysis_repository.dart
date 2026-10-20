import 'dart:async';

import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/ui/load_coordinator.dart';

import 'ai_analysis_models.dart';
import 'ai_copy.dart';

/// AI 分析页的应用层端口。
///
/// **不是** API DTO、不序列化、不猜端点：真实实现由 `backend--ai-report` 与
/// `backend--task` 派生契约的生成客户端接线，具体调用收在独立适配器。
/// 未注入来源时使用 [UnavailableAiAnalysisRepository] 如实失败，不返回空结果冒充成功。
///
/// 失败一律使用两端共用的 [AppFailure] 表达（`core/errors/app_failure.dart`），
/// 页面不另立异常类型 —— 与「无报告（成功的缺席）」区分：
///
/// * 无报告 → [AiAnalysisSnapshot.report] 为 `null`，`load` **成功**返回；
/// * 本次生成失败 → [AiAnalysisSnapshot.generationFailure] 非空，`load` 仍成功返回；
/// * 访问被拦截 → 抛 `AppFailure(FailureKind.forbidden)`；
/// * 读取本身失败 → 抛其它 [AppFailure]（超时 / 服务端 / 契约未就绪等）。
///
/// 读取主体由服务端按 `backend--role-permission` 的 `airp.view` 判定：端口不接受
/// 调用方指定的用户 id，页面也不提供「查询他人」入口。
///
/// 端口只有**一个受限生成动作**：重试服务端判定可重试的本人当日最近一次失败
/// 生成。它不提供任意手动生成，也不接受 holder、date 或请求体；资格以读取结果
/// 的 [AiAnalysisSnapshot.canRetry] 为准。
abstract interface class AiAnalysisRepository {
  /// 读取 AI 分析页数据。
  ///
  /// [now] 由调用方给出，用于确定「当前自然月 / 今天」（东八区）；
  /// 实现方不得据此重新生成报告。
  Future<AiAnalysisSnapshot> load({required DateTime now});

  /// 重试本人当日最近一次失败的生成。
  ///
  /// 只在 [AiAnalysisSnapshot.canRetry] 为 `true` 时调用。服务端按认证确定当前
  /// 用户与今天，调用方**不**传 holder、date 或请求体；返回结果中的
  /// [AiRetryResult.canRetry] 仍是服务端派生资格。
  ///
  /// 服务端拒绝重试时抛带稳定 [AppFailure.kind] 的异常（如 conflict / forbidden），
  /// 供控制器重新读取资格；不得用空结果或旧报告冒充成功。
  Future<AiRetryResult> retry({required DateTime now});
}

/// 未连接真实后端时的默认实现：显式失败。
///
/// 它保证生产构建里不会出现假数据、假空态或假成功 —— 用户看到的是
/// 「读取失败 + 普通可理解的说明 + 数据区重试」。
///
/// [detail]（例如缺失的契约名）只写进 [AppFailure.developerDetail]，
/// **不**进用户可见文案：接口 / 适配器 / 契约状态属于技术细节。
class UnavailableAiAnalysisRepository implements AiAnalysisRepository {
  const UnavailableAiAnalysisRepository({this.detail});

  /// 诊断用补充说明；不会展示给用户。
  final String? detail;

  @override
  Future<AiAnalysisSnapshot> load({required DateTime now}) async {
    throw AppFailure.backendUnavailable(
      message: AiCopy.serviceUnavailableMessage,
      developerDetail: detail,
    );
  }

  @override
  Future<AiRetryResult> retry({required DateTime now}) async {
    throw AppFailure.backendUnavailable(
      message: AiCopy.serviceUnavailableMessage,
      developerDetail: detail,
    );
  }
}

/// 把读取过程中的异常归一化为 [AppFailure]。
///
/// [LoadTimeout] / [LoadCancelled] 来自共用加载协调（`core/ui/load_coordinator.dart`），
/// 分别按超时与「本轮已取消」如实映射，不让它们退化成「未知错误」。
///
/// 映射结果只带普通用户可理解的 [AppFailure.userMessage]；协调器给出的技术性
/// reason（如「本轮读取已作废」）只进 `developerDetail`，不进产品文案。
AppFailure mapAiReadFailure(Object error) {
  if (error is AppFailure) return error;
  if (error is LoadTimeout) {
    return AppFailure.timeout(
      code: 'TIMEOUT',
      message: AiCopy.readTimeoutMessage,
      cause: error,
      developerDetail: 'LoadTimeout(${error.timeout.inSeconds}s)',
    );
  }
  if (error is LoadCancelled) {
    // 用基础构造以带上 developerDetail（cancelled 工厂不接受诊断字段）；
    // 失败类别仍是共用枚举里的 cancelled。
    return AppFailure(
      FailureKind.cancelled,
      message: AiCopy.readCancelledMessage,
      developerDetail: error.reason,
    );
  }
  final AppFailure failure = AppFailure.from(error);
  if (failure.kind == FailureKind.unknown) {
    // 未归类失败也给出页面自己的普通文案，不把异常类名暴露给用户。
    return AppFailure.unknown(
      message: AiCopy.loadFailedFallbackMessage,
      cause: error,
    );
  }
  return failure;
}

/// 把重试动作的异常归一化为 [AppFailure]。
///
/// 与读取失败共用 [AppFailure] 与普通用户文案，但超时和未归类异常使用重试
/// 自己的说明，避免把「数据加载失败」误报给一个主动重试动作。
AppFailure mapAiRetryFailure(Object error) {
  if (error is TimeoutException) {
    return AppFailure.timeout(
      code: 'TIMEOUT',
      message: AiCopy.retryTimeoutMessage,
      cause: error,
      developerDetail: 'TimeoutException(${error.duration?.inSeconds ?? '?'}s)',
    );
  }
  final AppFailure failure = mapAiReadFailure(error);
  if (failure.kind == FailureKind.unknown) {
    return AppFailure.unknown(
      message: AiCopy.retryFailedFallbackMessage,
      cause: error,
    );
  }
  return failure;
}
