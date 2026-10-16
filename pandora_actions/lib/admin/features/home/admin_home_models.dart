import 'package:flutter/foundation.dart';

/// 管理端首页的指标标识。
///
/// 五项与 `openspec/specs/frontend--admin-home/spec.md` 一致：在岗人数、部门数、
/// 团队数、目标数、绿墙。这里**刻意不定义任务统计与效率指标** —— 首页不展示
/// 任务总数、进行中任务数、已关闭任务数，也不引入完成率、效率一类未确认的度量。
enum HomeMetricId {
  activeHeadcount(
    label: '在岗人数',
    sourceNote: '未标记 DISABLED 的用户记录数；离职者不计。',
  ),
  departmentCount(
    label: '部门数',
    sourceNote: '未逻辑删除的部门记录数；无部门时显示 0。',
  ),
  teamCount(
    label: '团队数',
    sourceNote: '按团队记录计数，成员关系不重复计数；已删除团队不计。',
  ),
  goalCount(
    label: '目标数',
    sourceNote: '未逻辑删除的目标记录数；已归档目标仍计入。',
  ),
  journalWall(
    label: '绿墙',
    sourceNote: '按业务日期（东八区）聚合的有效日志条数。',
  );

  const HomeMetricId({required this.label, required this.sourceNote});

  /// 指标名称（页面标题文字）。
  final String label;

  /// 该项计数的来源口径说明，直接显示在卡面上。
  final String sourceNote;

  /// 以计数卡呈现的四项；绿墙是按日聚合，单独呈现，不套用计数卡。
  static const List<HomeMetricId> countMetrics = <HomeMetricId>[
    activeHeadcount,
    departmentCount,
    teamCount,
    goalCount,
  ];
}

/// 单项指标的读取阶段。
enum MetricPhase {
  /// 读取中（尚无真实数值）。
  loading,

  /// 已取得真实数值（含真实零）。
  ready,

  /// 读取失败（未连接、超时、读数不可信）。
  failed,

  /// 服务端按权限拒绝该来源的读取。
  denied,
}

/// 失败的类别。页面据此给出不同文字，但都不冒充真实数值。
enum MetricFailureKind {
  /// 后端业务接口尚未连接。
  unavailable,

  /// 权限不足（对应服务端 `FORBIDDEN`）。
  denied,

  /// 读取超时。
  timeout,

  /// 读数存在（负值、重复业务日期、越界等）不可信问题。
  invalidRead,

  /// 页面不可见时取消，不留常驻加载态。
  cancelled,

  /// 其他未分类失败。
  unexpected,
}

/// 单项指标的失败信息 —— 必须有可读文字，绝不用 0 或占位符替代。
@immutable
class MetricFailure {
  const MetricFailure({required this.kind, required this.message, this.cause});

  /// 后端业务接口尚未连接（默认适配器的真实失败）。
  factory MetricFailure.unavailable(String message, {Object? cause}) =>
      MetricFailure(
        kind: MetricFailureKind.unavailable,
        message: message,
        cause: cause,
      );

  /// 服务端按权限拒绝。
  factory MetricFailure.denied(String message, {Object? cause}) =>
      MetricFailure(
        kind: MetricFailureKind.denied,
        message: message,
        cause: cause,
      );

  /// 读取超时。
  factory MetricFailure.timeout(Duration timeout, {required String label}) =>
      MetricFailure(
        kind: MetricFailureKind.timeout,
        message: '$label读取超过 ${timeout.inSeconds} 秒仍未返回，该指标暂不可用。',
      );

  /// 读数不可信（格式/口径问题），不把它当成 0。
  factory MetricFailure.invalidRead(String message, {Object? cause}) =>
      MetricFailure(
        kind: MetricFailureKind.invalidRead,
        message: '$message，该指标暂不可用。',
        cause: cause,
      );

  /// 页面不可见导致取消。
  factory MetricFailure.cancelled(String label) => MetricFailure(
        kind: MetricFailureKind.cancelled,
        message: '$label读取已取消：页面不可见时不留常驻加载态，返回后可重新读取。',
      );

  /// 未分类失败；不把内部异常文字直接当作结论展示。
  factory MetricFailure.unexpected(Object error, {required String label}) =>
      MetricFailure(
        kind: MetricFailureKind.unexpected,
        message: '$label读取失败，未取得真实数值，该指标暂不可用。',
        cause: error,
      );

  final MetricFailureKind kind;

  /// 面向使用者的失败说明。
  final String message;

  /// 原始异常，供诊断与测试断言，不直接展示。
  final Object? cause;

  @override
  String toString() => 'MetricFailure($kind, $message)';
}

/// 单项指标的读取状态与真实数值。
///
/// [MetricPhase.ready] 之外一律没有可展示数值：失败与无权限**不是** 0。
@immutable
class MetricState<T> {
  const MetricState.loading()
      : phase = MetricPhase.loading,
        value = null,
        failure = null;

  /// 已取得真实数值（真实零同样是 ready）。
  const MetricState.ready(T resolvedValue)
      : phase = MetricPhase.ready,
        value = resolvedValue,
        failure = null;

  /// 读取失败；[reason] 必填，绝不退回 0。
  const MetricState.failed(MetricFailure reason)
      : phase = MetricPhase.failed,
        value = null,
        failure = reason;

  /// 服务端按权限拒绝该来源。
  const MetricState.denied(MetricFailure reason)
      : phase = MetricPhase.denied,
        value = null,
        failure = reason;

  final MetricPhase phase;
  final T? value;
  final MetricFailure? failure;

  bool get isLoading => phase == MetricPhase.loading;

  bool get isReady => phase == MetricPhase.ready;

  bool get isFailed => phase == MetricPhase.failed;

  bool get isDenied => phase == MetricPhase.denied;

  /// 是否已有可展示的真实数值（真实零同样成立）。
  bool get hasValue => phase == MetricPhase.ready && value != null;

  /// `ready` 状态下必有值；取不到说明状态构造有误，直接报错而不是用 0 冒充。
  T get requireValue {
    final T? current = value;
    if (phase != MetricPhase.ready || current == null) {
      throw StateError('MetricState 在 $phase 状态下没有可展示的真实数值。');
    }
    return current;
  }

  @override
  String toString() => 'MetricState($phase, value: $value, failure: $failure)';
}

/// 绿墙聚合读数里的一天：只有业务日期与该日有效日志条数。
///
/// 刻意不含创建人、原文或任何可定位到个人的字段 —— 绿墙只呈现按日合计。
@immutable
class JournalDayCount {
  const JournalDayCount({required this.businessDate, required this.count});

  /// 服务端东八区业务日期（只取年月日）。
  final DateTime businessDate;

  /// 该业务日期的有效日志条数（同一人同一天只计一次）。
  final int count;

  @override
  bool operator ==(Object other) =>
      other is JournalDayCount &&
      other.businessDate == businessDate &&
      other.count == count;

  @override
  int get hashCode => Object.hash(businessDate, count);

  @override
  String toString() =>
      'JournalDayCount(${businessDate.toIso8601String()}, count: $count)';
}

/// 绿墙按日聚合读数（`backend--journal` 的只读聚合）。
///
/// [from]/[to] 是服务端**声明已聚合**的业务日期范围（含两端）：范围内的日期
/// 若未出现在 [days] 中，其真实条数就是 0。因此页面只在这个范围内补零，
/// 不会对未覆盖的日期编造 0。
@immutable
class JournalWallRead {
  const JournalWallRead({
    required this.from,
    required this.to,
    required this.days,
  });

  final DateTime from;
  final DateTime to;

  /// 该范围内有有效日志的日期；其余日期按 0 条计。
  final List<JournalDayCount> days;

  @override
  String toString() =>
      'JournalWallRead(${from.toIso8601String()}..${to.toIso8601String()}, '
      'days: ${days.length})';
}

/// 绿墙聚合读数与请求窗口不一致、无法确认口径时抛出。
class JournalWallReadException implements Exception {
  const JournalWallReadException(this.message);

  final String message;

  @override
  String toString() => 'JournalWallReadException: $message';
}
