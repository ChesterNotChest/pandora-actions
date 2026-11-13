import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'field_routes.dart';

/// 记录「进入覆盖层之前用户所在的原入口位置」。
///
/// 为什么需要它：任务详情 `/task/:id`、日志只读全文 `/journal/history/:id`
/// 是**根 Navigator 上压在外壳之上的路由**（见 `field_app.dart` 路由表）。它们在
/// 组件树上是外壳所在页面的**兄弟**，不是子孙，因此详情页里读不到
/// [FieldBranchVisibilityScope] 之类由外壳提供的状态：
/// `TaskDetailReturn.locationFromShell` 在生产路径上取不到来源栏。
///
/// 只靠「当前路由栈能否 pop」判断返回落点也不够：一旦栈被清掉（深链直达，
/// 或有人改用 `go` 打开详情），详情页就是根 Navigator 里唯一的页面 —— 此时
/// 把「系统返回」交给系统，弹出的就是最后一个页面，应用直接退出。
///
/// 所以由 `FieldApp`（导航 owner，**在 Router 之上**）监听真实路由，
/// 把最近一次「能归属到底部某栏的位置」登记成原入口；详情页在进入时记下它，
/// 之后无论怎么重建都按这份记录返回。它只读路由位置，不含业务数据。
class FieldRouteOriginScope extends InheritedWidget {
  const FieldRouteOriginScope({
    super.key,
    required this.origin,
    required super.child,
  });

  /// 最近一次能归属到底部某栏的位置（原入口）；`null` 表示尚未进入任何栏。
  final ValueListenable<String?> origin;

  /// 读取当前登记值；没有导航 owner 时返回 `null`（不猜位置）。
  ///
  /// 只在进入覆盖层时取值一次，不依赖后续登记变化；本作用域的
  /// [updateShouldNotify] 也只在登记簿实例更换时通知。
  static String? maybeOriginOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<FieldRouteOriginScope>()
      ?.origin
      .value;

  /// 位置的**原入口**归位：只有能归属到底部某栏的路径才算原入口。
  ///
  /// 无栏归属的覆盖层（任务详情、通知、人员视图等）不能成为另一个覆盖层的
  /// 返回目标；`/login` 同理。日志只读全文、任务总表等路径落在栏下，仍可登记
  /// 为具体来源页，栈丢失时回到该页而不是泛泛回栏根。
  static String? normalize(String? location) {
    if (location == null || location.isEmpty) return null;
    return FieldRoutes.branchOf(location) == null ? null : location;
  }

  @override
  bool updateShouldNotify(FieldRouteOriginScope oldWidget) =>
      !identical(oldWidget.origin, origin);
}

/// 可变的原入口登记簿：路由每变一次就调用 [record]，由它决定是否更新。
///
/// 独立成一个类而不是散落在 `FieldApp` 里，是为了让「哪些位置算原入口」只有
/// 一份规则（[FieldRouteOriginScope.normalize]），测试与生产不会各自一套。
class FieldRouteOriginBook extends ValueNotifier<String?> {
  FieldRouteOriginBook() : super(null);

  /// 登记当前真实位置：能归属到某栏才覆盖；无栏归属的覆盖层不覆盖
  /// （保留更早的原入口，避免把通知、人员视图等当成来源）。
  void record(String? location) {
    final String? next = FieldRouteOriginScope.normalize(location);
    if (next == null || next == value) return;
    value = next;
  }

  /// 会话/账号变化后清空：新会话不得沿用上一账号（或上一路由实例）的原入口。
  void reset() {
    if (value != null) value = null;
  }
}
