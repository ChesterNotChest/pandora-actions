import 'package:pandora_actions/core/errors/app_failure.dart';

/// 首页待审核入口的轻量资格探针。
///
/// 只回答“服务端授权集合里是否存在待审核任务”，不携带任务列表、不提供审核
/// 资格，也不把“可见”改写成“可审核”。首页只用它决定铃铛是否可点。
abstract interface class PendingReviewProbe {
  /// 读取当前用户授权范围内的待审核任务总数。
  Future<int> pendingReviewTotal();
}

/// 未连接真实数据源时的显式失败实现。
///
/// 返回失败而不是 0：首页必须把“无法确认”与“确实没有待审核任务”分开，
/// 失败时铃铛保持禁用并提示可刷新重试，不能伪装成空。
class UnavailablePendingReviewProbe implements PendingReviewProbe {
  const UnavailablePendingReviewProbe();

  @override
  Future<int> pendingReviewTotal() => Future<int>.error(
    AppFailure.backendUnavailable(message: '待审核任务暂时无法检查，请稍后重试。'),
  );
}
