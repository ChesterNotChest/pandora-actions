import 'package:flutter/material.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

/// 需要确认的业务动作（离职、重置密码）。
///
/// 直接复用共享的 [showPaperConfirmDialog]：胶囊按钮、明确动作文字、
/// 危险动作与普通操作区分、点击浮层外等同取消。本页不另建第二套确认浮层。
///
/// 返回 `true` 表示操作者确认；取消或浮层被关闭返回 `false`，**不产生任何请求**。
Future<bool> confirmPersonnelAction(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  bool danger = false,
  String cancelLabel = '取消',
}) {
  return showPaperConfirmDialog(
    context,
    title: title,
    message: message,
    confirmLabel: confirmLabel,
    cancelLabel: cancelLabel,
    danger: danger,
  );
}
