import 'package:flutter/material.dart';

/// 一次写操作的结果提示。
///
/// 失败用错误色、成功用普通色 —— 不是为了好看，而是因为「离职成功」与
/// 「无权删除人员」用的是同一个入口，用户得一眼分出哪个是哪个。
void showNotice(BuildContext context, String message, {bool isError = false}) {
  final scheme = Theme.of(context).colorScheme;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: TextStyle(color: isError ? scheme.onErrorContainer : null),
        ),
        backgroundColor: isError ? scheme.errorContainer : null,
        behavior: SnackBarBehavior.floating,
      ),
    );
}

/// 破坏性动作的二次确认。
///
/// 这里删的其实都不是真删 —— 全是逻辑删除（`DISABLED`），记录留在库里。
/// 仍然要确认：对使用者而言，停用与删除没有区别，误点的代价一样。
/// 见 openspec/specs/data-model 的「所有实体只做逻辑删除」。
Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String message,
  String confirmText = '确定',
  bool destructive = true,
}) async {
  final scheme = Theme.of(context).colorScheme;
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          style: destructive
              ? FilledButton.styleFrom(
                  backgroundColor: scheme.error,
                  foregroundColor: scheme.onError,
                )
              : null,
          child: Text(confirmText),
        ),
      ],
    ),
  );
  return ok ?? false;
}
