import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/paper_ui.dart';
import 'calendar_controller.dart';
import 'calendar_metrics.dart';
import 'calendar_repository.dart';

/// 日历数据状态 —— 以**浮层**呈现，不再用固定高度的空条占据版面。
///
/// 月视图在首取加载中与取数失败时仍按整月七列网格平铺：状态浮层叠在网格之上，
/// 不压缩网格高度，也不改变日期格位置；数据到达或被重试成功后浮层消失，
/// 网格不重排。失败浮层给出可识别的文字与**数据区重试**入口（页眉不放刷新）。
///
/// 没有需要呈现的状态（加载完成、未截断）时返回零尺寸，页面自然收起空位。
class CalendarStatusStrip extends StatelessWidget {
  const CalendarStatusStrip({
    super.key,
    required this.phase,
    this.failure,
    this.truncated = false,
    this.loadingLabel = '正在读取…',
    this.refreshingLabel = '正在刷新…',
    this.truncatedLabel = '任务较多，未全部载入，可进入周或日视图继续查看',
    this.failedMessage,
    this.deniedMessage,
    this.onRetry,
  });

  final CalendarPagePhase phase;
  final CalendarFailure? failure;

  /// 达到取数上限仍未到页尾 —— 如实说明，不假装完整。
  final bool truncated;

  final String loadingLabel;
  final String refreshingLabel;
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
      CalendarPagePhase.loading => _progress(
        colors,
        text,
        loadingLabel,
        compact: true,
      ),
      CalendarPagePhase.refreshing => _progress(
        colors,
        text,
        refreshingLabel,
        compact: true,
      ),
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

  Widget _progress(
    AppColors colors,
    AppTextStyles text,
    String label, {
    required bool compact,
  }) {
    return Semantics(
      liveRegion: true,
      label: label,
      child: Row(
        mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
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
          Flexible(child: Text(label, style: text.dense)),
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
