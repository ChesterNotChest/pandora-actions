import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/ui/paper_ui.dart';
import '../admin_home_models.dart';

/// 单个计数指标卡：指标名称、真实数值、来源口径说明。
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

    return PaperCard(
      padding: const EdgeInsets.all(AppSpace.md),
      semanticLabel: '${metric.label}指标卡',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            metric.label,
            style: text.nav,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: AppSpace.xs),
          AsyncRegion(
            phase: _phaseOf(state.phase),
            minHeight: 72,
            padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
            loadingLabel: '正在读取${metric.label}',
            errorTitle: '暂不可用',
            errorMessage: state.failure?.message,
            onRetry: () => onRetry(),
            deniedTitle: '没有查看权限',
            deniedMessage: state.failure?.message,
            isRefreshing: isRefreshing && state.isReady,
            refreshSemanticsLabel: '重新读取',
            child: state.isReady
                ? Text('${state.requireValue}', style: text.pageTitle)
                : null,
          ),
          const SizedBox(height: AppSpace.xs),
          Text(metric.sourceNote, style: text.dense),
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
