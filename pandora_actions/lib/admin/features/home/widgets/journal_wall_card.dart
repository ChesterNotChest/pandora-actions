import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/ui/paper_ui.dart';
import '../admin_home_models.dart';
import '../journal_wall.dart';
import 'journal_wall_grid.dart';

/// 绿墙卡片：每天保存的日志数。
///
/// 卡面只保留读图所需的简短口径与图例；不写权限、聚合方式或
/// 个人明细说明，也不提供任何进入单条日志原文/作者的入口。
class JournalWallCard extends StatelessWidget {
  const JournalWallCard({
    super.key,
    required this.state,
    required this.onRetry,
    this.isRefreshing = false,
  });

  final MetricState<JournalWallData> state;
  final Future<void> Function() onRetry;

  final bool isRefreshing;

  /// 读图口径：一格一天，深浅表示当天日志量。
  static const String basisNote = '一格一天，颜色越深表示当天日志越多。';

  @override
  Widget build(BuildContext context) {
    final AppTextStyles text = AppTheme.text(context);

    return PaperCard(
      outerBorder: true,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            HomeMetricId.journalWall.label,
            style: text.section.copyWith(fontSize: 18),
          ),
          const SizedBox(height: AppSpace.xs),
          Text(basisNote, style: text.dense.copyWith(fontSize: 14)),
          const SizedBox(height: AppSpace.sm),
          AsyncRegion(
            phase: _phaseOf(state.phase),
            minHeight: 128,
            padding: const EdgeInsets.symmetric(vertical: 2),
            loadingLabel: '正在读取${HomeMetricId.journalWall.label}',
            errorTitle: '暂不可用',
            errorMessage: state.failure?.message,
            onRetry: () => onRetry(),
            deniedTitle: '没有查看权限',
            deniedMessage: state.failure?.message,
            isRefreshing: isRefreshing && state.isReady,
            refreshSemanticsLabel: '重新读取',
            child: state.isReady ? _WallBody(data: state.requireValue) : null,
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

class _WallBody extends StatelessWidget {
  const _WallBody({required this.data});

  final JournalWallData data;

  @override
  Widget build(BuildContext context) {
    final AppTextStyles text = AppTheme.text(context);
    final JournalWallScale scale = JournalWallScale(data.maxCount);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const Divider(),
        const SizedBox(height: 4),
        JournalWallGrid(data: data, scale: scale),
        const SizedBox(height: 4),
        if (scale.isEmptyWindow) Text('这段时间没有保存日志。', style: text.dense),
        const JournalWallLegend(),
      ],
    );
  }
}
