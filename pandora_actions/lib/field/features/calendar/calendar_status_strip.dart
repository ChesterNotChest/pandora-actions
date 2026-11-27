import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/paper_ui.dart';
import 'calendar_controller.dart';
import 'calendar_metrics.dart';
import 'calendar_repository.dart';

/// 日历失败、权限与截断提示；读取和刷新不叠加加载浮层。
/// 网格及已有内容保持原位，失败重试不改变日期格位置。
class CalendarStatusStrip extends StatelessWidget {
  const CalendarStatusStrip({
    super.key,
    required this.phase,
    this.failure,
    this.truncated = false,
    this.truncatedLabel = '任务较多，未全部载入，可进入周或日视图继续查看',
    this.failedMessage,
    this.deniedMessage,
    this.onRetry,
  });

  final CalendarPagePhase phase;
  final CalendarFailure? failure;

  /// 达到取数上限仍未到页尾 —— 如实说明，不假装完整。
  final bool truncated;

  final String truncatedLabel;

  /// 可选状态文案覆盖；每日事项使用自己的领域文案时不出现“任务”。
  final String? failedMessage;
  final String? deniedMessage;

  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);

    final Widget? content = switch (phase) {
      CalendarPagePhase.idle => null,
      CalendarPagePhase.loading || CalendarPagePhase.refreshing => null,
      CalendarPagePhase.failed ||
      CalendarPagePhase.denied => _failureRow(colors, text),
      CalendarPagePhase.ready =>
        truncated
            ? Semantics(
                liveRegion: true,
                label: truncatedLabel,
                child: Row(
                  children: <Widget>[
                    // 提示不靠颜色单独表意：图标（形状）+ 文字同时在场。
                    PaperIcon(
                      PaperGlyph.warning,
                      size: AppSpace.md,
                      color: colors.inkMuted,
                    ),
                    const SizedBox(width: AppSpace.iconText),
                    Expanded(
                      child: Text(
                        truncatedLabel,
                        style: text.dense,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              )
            : null,
    };
    if (content == null) return const SizedBox.shrink();

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        // 平板/桌面预览时不把失败提示拉成整行长条。
        constraints: const BoxConstraints(maxWidth: 520),
        child: Material(
          key: CalendarKeys.statusStrip,
          color: colors.surface,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: AppRadius.fieldBorder,
            side: BorderSide(color: colors.hairline, width: AppStroke.hair),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpace.sm,
              vertical: AppSpace.xs,
            ),
            child: content,
          ),
        ),
      ),
    );
  }

  Widget _failureRow(AppColors colors, AppTextStyles text) {
    final bool denied = phase == CalendarPagePhase.denied;
    final String message = _userMessage(denied: denied);

    return Semantics(
      liveRegion: true,
      label: message,
      child: Row(
        children: <Widget>[
          PaperIcon(
            denied ? PaperGlyph.lock : PaperGlyph.warning,
            size: AppSpace.md + AppSpace.xxs,
            color: colors.danger,
          ),
          const SizedBox(width: AppSpace.iconText),
          Expanded(
            child: Text(
              message,
              style: text.dense.copyWith(color: colors.danger),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (onRetry != null) ...<Widget>[
            const SizedBox(width: AppSpace.xs),
            PaperButton(
              label: '重新读取',
              icon: PaperGlyph.refreshHint,
              variant: PaperButtonVariant.secondary,
              height: 36,
              onPressed: onRetry,
              semanticHint: '相当于下拉刷新',
            ),
          ],
        ],
      ),
    );
  }

  /// 面向用户的失败说明：只说现在读不到与可以怎么办，
  /// 不讲接口、契约、适配器等实现细节（诊断原因见 `CalendarFailure.message`）。
  String _userMessage({required bool denied}) {
    if (denied) {
      return deniedMessage ?? '没有访问权限，无法查看这段时间的任务';
    }
    return failedMessage ?? failure?.userMessage ?? '任务暂时读不到，请稍后重试';
  }
}
