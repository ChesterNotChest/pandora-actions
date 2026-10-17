import 'package:flutter/material.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

/// 如实提示条 —— 失败与缺席状态都用文字说清，不用颜色单独表意。
///
/// 两种用途：
///
/// * **本次生成失败**（`AiKeys.generationFailureBanner`）：只作如实呈现。
///   Q-79 已暂缓手动生成与失败重生，因此**不提供**任何重试 / 重新生成动作；
/// * **已有内容时的读取失败**（`AiKeys.refreshFailureBanner`）：旧内容继续可读，
///   失败可识别，并提供数据区重试（重新读取，不触发模型生成）。
class AiNotice extends StatelessWidget {
  const AiNotice({
    super.key,
    required this.title,
    required this.message,
    this.action,
  });

  final String title;
  final String message;

  /// 仅用于「读取」类失败的重试入口；生成失败不传。
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final AppTextStyles styles = AppTheme.text(context);
    final AppColors colors = AppTheme.colors(context);

    return PaperCard(
      emphasized: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              PaperIcon(PaperGlyph.warning, color: colors.danger),
              const SizedBox(width: AppSpace.iconText),
              Expanded(
                child: Text(
                  title,
                  style: styles.nav.copyWith(color: colors.danger),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.xs),
          Text(message, style: styles.body),
          if (action != null) ...<Widget>[
            const SizedBox(height: AppSpace.sm),
            Align(alignment: Alignment.centerLeft, child: action),
          ],
        ],
      ),
    );
  }
}
