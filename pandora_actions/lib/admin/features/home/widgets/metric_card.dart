import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/ui/paper_ui.dart';
import '../admin_home_models.dart';

/// 单个计数指标卡：指标名称与数值。
///
/// 状态由 [AsyncRegion] 统一呈现：读取中、真实数值（含真实 0）、失败、无权限。
/// **失败与无权限不显示 0**，只说「暂不可用」并给出重试入口。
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

    return PaperCard(
      outerBorder: true,
      color: <Color>[
        AppTheme.colors(context).sky,
        AppTheme.colors(context).butter,
        AppTheme.colors(context).coral,
        AppTheme.colors(context).mint,
      ][HomeMetricId.countMetrics.indexOf(metric)],
      padding: const EdgeInsets.all(12),
      semanticLabel: '${metric.label}指标卡',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Icon(
              <IconData>[
                Icons.people_outline,
                Icons.account_tree_outlined,
                Icons.groups_outlined,
                Icons.track_changes,
              ][HomeMetricId.countMetrics.indexOf(metric)],
              size: 16,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            metric.label,
            style: text.nav,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: AppSpace.xs),
          // 刷新反馈放在 AsyncRegion 之外：AsyncRegion 的刷新分支使用
          // LayoutBuilder，放进首页用于等高的 IntrinsicHeight 会因不支持
          // intrinsic 尺寸而在刷新时崩溃。这里的进度条同样不遮挡旧值、
          // 保留 liveRegion 语义，并明确说明正在重新读取。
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
          AsyncRegion(
            phase: _phaseOf(state.phase),
            minHeight: 32,
            padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
            loadingLabel: '正在读取${metric.label}',
            errorTitle: '暂不可用',
            errorMessage: state.failure?.message,
            onRetry: () => onRetry(),
            deniedTitle: '没有查看权限',
            deniedMessage: state.failure?.message,
            isRefreshing: false,
            refreshSemanticsLabel: '重新读取',
            child: state.isReady
                ? Text(
                    '${state.requireValue}',
                    style: text.pageTitle.copyWith(fontSize: 32, height: 1.1),
                  )
                : null,
          ),
        ],
      ),
    );
  }

  static AsyncPhase _phaseOf(MetricPhase phase) {
    switch (phase) {
      case MetricPhase.loading:
        return AsyncPhase.loading;
      case MetricPhase.ready:
        return AsyncPhase.ready;
      case MetricPhase.failed:
        return AsyncPhase.failed;
      case MetricPhase.denied:
        return AsyncPhase.denied;
    }
  }
}
