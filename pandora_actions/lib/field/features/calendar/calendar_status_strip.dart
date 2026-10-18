import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/paper_ui.dart';
import 'calendar_controller.dart';
import 'calendar_metrics.dart';
import 'calendar_repository.dart';

/// 日历数据状态条 —— 高度固定，**不改变**下方网格/日期轴/列表的形状与位置。
///
/// 月视图在首取加载中与取数失败时仍按整月七列网格平铺：状态只用本条的
/// 固定高度位置表达，不把月份缩略成卡片，也不压缩网格高度给提示腾位置。
/// 失败在这里给出可识别的文字与**数据区重试**入口（页眉不放刷新）。
class CalendarStatusStrip extends StatelessWidget {
  const CalendarStatusStrip({
    super.key,
    required this.phase,
    this.failure,
    this.truncated = false,
    this.loadingLabel = '正在读取…',
    this.refreshingLabel = '正在刷新…',
    this.truncatedLabel = '任务较多，未全部载入，可进入周或日视图继续查看',
    this.onRetry,
  });

  final CalendarPagePhase phase;
  final CalendarFailure? failure;

  /// 达到取数上限仍未到末页 —— 如实说明，不假装完整。
  final bool truncated;

  final String loadingLabel;
  final String refreshingLabel;
  final String truncatedLabel;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);

    late final Widget content;
    switch (phase) {
      case CalendarPagePhase.idle:
        // 尚未读取或页面不可见：不呈现加载态，也不留下常驻提示。
        content = const SizedBox.shrink();
      case CalendarPagePhase.loading:
        content = _progress(colors, text, loadingLabel);
      case CalendarPagePhase.refreshing:
        content = _progress(colors, text, refreshingLabel);
      case CalendarPagePhase.failed:
      case CalendarPagePhase.denied:
        content = _failureRow(colors, text);
      case CalendarPagePhase.ready:
        content = truncated
            ? Semantics(
                liveRegion: true,
                label: truncatedLabel,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    // 提示不靠颜色单独表意：图标（形状）+ 文字同时在场。
                    PaperIcon(
                      PaperGlyph.warning,
                      size: AppSpace.md,
                      color: colors.inkMuted,
                    ),
                    const SizedBox(width: AppSpace.iconText),
                    Flexible(
                      child: Text(
                        truncatedLabel,
                        style: text.dense,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              )
            : const SizedBox.shrink();
    }

    return SizedBox(
      key: CalendarKeys.statusStrip,
      height: CalendarMetrics.statusStripHeight,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.fieldPage),
          child: content,
        ),
      ),
    );
  }

  Widget _progress(AppColors colors, AppTextStyles text, String label) {
    return Semantics(
      liveRegion: true,
      label: label,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          SizedBox(
            width: AppSpace.md,
            height: AppSpace.md,
            child: CircularProgressIndicator(
              strokeWidth: AppStroke.strong,
              color: colors.ink,
            ),
          ),
          const SizedBox(width: AppSpace.iconText),
          Text(label, style: text.dense),
        ],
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
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (onRetry != null) ...<Widget>[
            const SizedBox(width: AppSpace.xs),
            PaperButton(
              label: '重新读取',
              icon: PaperGlyph.refreshHint,
              variant: PaperButtonVariant.secondary,
              height: 32,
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
    if (denied) return '没有访问权限，无法查看这段时间的任务';
    return failure?.userMessage ?? '任务暂时读不到，请稍后重试';
  }
}
