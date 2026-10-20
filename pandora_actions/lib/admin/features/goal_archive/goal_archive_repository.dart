import 'package:flutter/foundation.dart';

import 'goal_archive_models.dart';

/// 归档目标读取的失败分类。
///
/// 分类服务于**如实呈现**：权限拒绝、管理端准入拒绝、未连接、网络/服务端失败
/// 必须可区分，不得合并成一个「空结果」。
enum GoalArchiveFailureKind {
  /// `goal` 查看准则拒绝（对应 `FORBIDDEN`）。与增改权限无关。
  goalViewDenied,

  /// 管理端职位准入拒绝。准入与目标查看准则是两项独立判定，不合并。
  adminAdmissionDenied,

  /// 凭据缺失或失效（对应 `UNAUTHENTICATED`）。
  unauthenticated,

  /// 尚未连接真实数据源（具体 API 调用收在独立适配器时的默认结果）。
  backendUnavailable,

  /// 网络失败。
  network,

  /// 读取超时（共用请求层的有限超时）。
  timeout,

  /// 服务端失败（`INTERNAL_ERROR` 一类）。
  server,

  /// 其它未能识别的失败。
  unknown;

  /// 是否属于「已认证但无权 / 未认证 / 准入」这一类可识别的拒绝。
  bool get isDenied =>
      this == goalViewDenied ||
      this == adminAdmissionDenied ||
      this == unauthenticated;

  /// 是否为「真实数据源尚未连接」。
  bool get isUnavailable => this == backendUnavailable;
}

/// 一次归档目标读取的失败描述。
///
/// [message] 是如实描述，用于界面文字；不得写入「成功」「已保存」一类假结论。
@immutable
class GoalArchiveFailure {
  const GoalArchiveFailure(this.kind, {this.message});

  final GoalArchiveFailureKind kind;
  final String? message;

  /// 界面可用的失败说明：优先使用适配器给出的如实描述。
  String get description {
    final trimmed = message?.trim();
    if (trimmed != null && trimmed.isNotEmpty) return trimmed;
    return switch (kind) {
      GoalArchiveFailureKind.goalViewDenied => '没有查看归档目标的权限。',
      GoalArchiveFailureKind.adminAdmissionDenied => '当前账号无法使用管理端。',
      GoalArchiveFailureKind.unauthenticated => '登录状态已失效，请重新登录。',
      GoalArchiveFailureKind.backendUnavailable => '归档目标暂时无法读取，请稍后重试。',
      GoalArchiveFailureKind.network => '网络不可用，请稍后重试。',
      GoalArchiveFailureKind.timeout => '读取时间过长，请稍后重试。',
      GoalArchiveFailureKind.server => '服务暂时不可用，请稍后重试。',
      GoalArchiveFailureKind.unknown => '读取归档目标失败，请稍后重试。',
    };
  }

  @override
  bool operator ==(Object other) =>
      other is GoalArchiveFailure &&
      other.kind == kind &&
      other.message == message;

  @override
  int get hashCode => Object.hash(kind, message);

  @override
  String toString() => 'GoalArchiveFailure(${kind.name}, $message)';
}

/// 适配器可直接抛出的失败（可选风格）；控制器同时接受返回值失败与抛出。
class GoalArchiveException implements Exception {
  const GoalArchiveException(this.kind, {this.message});

  final GoalArchiveFailureKind kind;
  final String? message;

  @override
  String toString() => 'GoalArchiveException(${kind.name}, $message)';
}

/// 一次归档目标摘要读取的结果。
///
/// 空集合是**成功**（[GoalArchiveReadSuccess] 且 `items` 为空），失败是 [GoalArchiveReadFailure]；
/// 两者不得互相冒充（`standard--api-read-pattern`：空结果是成功，与出错相区分）。
sealed class GoalArchiveReadResult {
  const GoalArchiveReadResult();
}

final class GoalArchiveReadSuccess extends GoalArchiveReadResult {
  const GoalArchiveReadSuccess({
    required this.items,
    required this.hasMore,
    this.total,
  });

  final List<GoalSummary> items;

  /// 末页判据由服务端显式给出（`standard--api-read-pattern`），不以条数猜。
  final bool hasMore;

  /// 可选的已归档目标总数（首页计数口径由服务端给出）。
  final int? total;

  @override
  String toString() =>
      'GoalArchiveReadSuccess(${items.length}, hasMore: $hasMore, total: $total)';
}

final class GoalArchiveReadFailure extends GoalArchiveReadResult {
  const GoalArchiveReadFailure(this.kind, {this.message});

  final GoalArchiveFailureKind kind;
  final String? message;

  GoalArchiveFailure get failure => GoalArchiveFailure(kind, message: message);

  @override
  String toString() => 'GoalArchiveReadFailure(${kind.name}, $message)';
}

/// 归档目标读取端口（**应用层**，不是 API DTO）。
///
/// 语义要求（由真实适配器与服务端共同保证）：
/// - 只返回状态为「已归档」的目标摘要，支持分页与稳定排序；
/// - 按 `backend--role-permission` 的 `goal` **查看**准则判定，不以增改权限为前提；
/// - 末页由服务端显式给出结束判据；空结果是成功的空集合。
///
/// 本端口**只有读取**：没有编辑、删除、归档、恢复或任何状态写入方法。
/// 归档目标的内容变更与恢复本轮未定义，也不得借本页绕过 `backend--goal` 的两态约束。
abstract interface class GoalArchiveRepository {
  Future<GoalArchiveReadResult> readArchivedGoals(GoalArchiveQuery query);
}

/// 未连接真实数据源时的默认端口实现。
///
/// 一律返回显式的 [GoalArchiveFailureKind.backendUnavailable]，
/// **绝不**返回空集合、假数据或假成功来冒充「已读取」。
class UnavailableGoalArchiveRepository implements GoalArchiveRepository {
  const UnavailableGoalArchiveRepository();

  /// 界面直接使用这句话，说明当前真实状态。
  static const String unavailableMessage = '归档目标暂时无法读取，请稍后重试。';

  @override
  Future<GoalArchiveReadResult> readArchivedGoals(
    GoalArchiveQuery query,
  ) async {
    return const GoalArchiveReadFailure(
      GoalArchiveFailureKind.backendUnavailable,
      message: unavailableMessage,
    );
  }

  @override
  String toString() => 'UnavailableGoalArchiveRepository()';
}
