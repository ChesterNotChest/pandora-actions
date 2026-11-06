import 'package:flutter/material.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import '../personnel_models.dart';

/// 一次性凭据交付浮层。
///
/// `backend--user` 与 `frontend--admin-personnel` 要求：系统生成的初始密码或
/// 重置密码只在完成动作的当次可见，用于操作者向本人交付；列表与详情此后不显示、
/// 不回显、也不能再次读出。因此这里：
/// - 只呈现一次，关闭即丢弃引用，没有「再次查看」；
/// - **不提供取消**：提交已经成功，取消会被误读为可以撤销；
/// - 不依赖邮箱或短信等外部通道，也不写入日志。
Future<void> showPersonnelCredentialDialog(
  BuildContext context, {
  required OneTimeCredential credential,
  String? subjectLabel,
  bool isReset = false,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (BuildContext context) => PopScope(
      canPop: false,
      child: _PersonnelCredentialDialog(
        credential: credential,
        subjectLabel: subjectLabel,
        isReset: isReset,
      ),
    ),
  );
}

class _PersonnelCredentialDialog extends StatelessWidget {
  const _PersonnelCredentialDialog({
    required this.credential,
    this.subjectLabel,
    this.isReset = false,
  });

  final OneTimeCredential credential;
  final String? subjectLabel;
  final bool isReset;

  @override
  Widget build(BuildContext context) {
    final AppTextStyles text = AppTheme.text(context);
    final AppColors colors = AppTheme.colors(context);
    final String subject = subjectLabel == null || subjectLabel!.trim().isEmpty
        ? credential.userId
        : subjectLabel!.trim();

    return AlertDialog(
      title: Text(isReset ? '密码已重置' : '人员已创建', style: text.section),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                isReset
                    ? '系统已为 $subject 生成新密码，旧密码立即失效。'
                    : '系统已为 $subject 生成初始密码。',
                style: text.body,
              ),
              const SizedBox(height: AppSpace.sm),
              Text(
                '密码只显示这一次，关闭后无法再次查看。请立即交付给本人。',
                style: text.dense.copyWith(color: colors.danger),
              ),
              const SizedBox(height: AppSpace.md),
              PaperCard(
                emphasized: true,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpace.md,
                  vertical: AppSpace.sm,
                ),
                child: Semantics(
                  label: '一次性密码',
                  child: ReadOnlyText(credential.password, style: text.section),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: <Widget>[
        PaperButton(
          label: '我已交付，关闭',
          icon: PaperGlyph.check,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}
