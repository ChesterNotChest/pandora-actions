import 'package:flutter/material.dart';
import 'package:pandora_actions/core/ui/editorial_icon.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/ui/paper_ui.dart';
import '../admin_home_models.dart';

/// 单个计数指标卡：指标名称与数值。
class MetricCard extends StatelessWidget {
  const MetricCard({
    super.key,
    required this.metric,
    required this.state,
    required this.onRetry,
    this.isRefreshing = false,
  });

  final HomeMetricId metric;
  final MetricState<int> state;

  /// 失败重试：只重读本项指标。
  final Future<void> Function() onRetry;

  /// 已有数值时的刷新提示（不遮挡旧值）。
  final bool isRefreshing;

  @override
  Widget build(BuildContext context) {
    final AppTextStyles text = AppTheme.text(context);
    final colors = AppTheme.colors(context);
    final bool refreshing = isRefreshing && state.isReady;

    final (symbol, accent) = switch (metric) {
      HomeMetricId.activeHeadcount => (EditorialGlyph.people, colors.blueMark),
      HomeMetricId.departmentCount => (
        EditorialGlyph.organization,
        colors.violetMark,
      ),
      HomeMetricId.teamCount => (EditorialGlyph.people, colors.ochreMark),
      HomeMetricId.goalCount => (EditorialGlyph.target, colors.greenMark),
      HomeMetricId.journalWall => (EditorialGlyph.document, colors.ink),
    };
    return PaperCard(
      outerBorder: true,
      color: colors.surface,
      padding: const EdgeInsets.all(12),
      semanticLabel: '${metric.label}指标卡',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: [
              if (colors.isAdminLight) ...[
                EditorialIcon(symbol, color: accent, size: 17),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Text(
                  metric.label,
                  style: text.nav.copyWith(color: colors.inkMuted),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.xs),
          if (refreshing) ...<Widget>[
            Semantics(
              liveRegion: true,
              label: '正在重新读取${metric.label}，已保留上次读取的数值',
              child: Row(
                children: <Widget>[
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: AppStroke.strong,
                    ),
                  ),
                  const SizedBox(width: AppSpace.iconText),
                  Expanded(
                    child: Text(
                      '正在重新读取…',
                      style: text.dense,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpace.xxs),
          ],
          if (state.isReady)
            Text(
              '${state.requireValue}',
              style: text.pageTitle.copyWith(fontSize: 32, height: 1.1),
            )
          else if (state.isLoading)
            const LinearProgressIndicator()
          else
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              children: [
                Text(state.isDenied ? '没有查看权限' : '暂不可用'),
                PaperButton(
                  label: '重试',
                  semanticHint: '重新读取${metric.label}',
                  variant: PaperButtonVariant.secondary,
                  onPressed: onRetry,
                ),
              ],
            ),
        ],
      ),
    );
  }
}
