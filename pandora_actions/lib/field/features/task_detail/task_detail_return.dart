import 'package:flutter/widgets.dart';

import '../../navigation/field_root_back.dart';
import 'task_detail_models.dart';

/// 任务详情的返回动作。
///
/// 详情压在外壳之上时，返回就是弹出这一层，来源页的日期、视图、列表位置与
/// 未保存输入全部保留；没有可弹页面时（深链直达、刷新后栈丢失）交给公共导航
/// 层统一回 APP 首页，不再按登记来源或通知列表猜测落点。
class TaskDetailReturn {
  const TaskDetailReturn._();

  /// 页眉返回与系统返回共用的“当前路由是否还能正常弹栈”判定。
  static bool canPopNatively(BuildContext context) =>
      Navigator.maybeOf(context)?.canPop() ?? false;

  /// 执行返回。调用方（页面）在页眉返回动作与系统返回里都调用它。
  static void goBack(
    BuildContext context, {
    required TaskDetailSource source,
    String? origin,
    VoidCallback? onBack,
  }) {
    if (onBack != null) {
      onBack();
      return;
    }
    FieldRootBack.goBack(context);
  }
}
