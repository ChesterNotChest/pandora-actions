import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/ui/paper_ui.dart';
import '../admin_home_models.dart';
import '../journal_wall.dart';
import 'journal_wall_grid.dart';

/// 绿墙卡片：每天保存的日志数。
///
/// 卡面只保留读图所需的简短口径、统计范围与图例；不写权限、聚合方式或
/// 个人明细说明，也不提供任何进入单条日志原文/作者的入口。
class JournalWallCard extends StatelessWidget {
  const JournalWallCard({
    super.key,
    required this.state,
    required this.onRetry,
    required this.weeks,
    this.isRefreshing = false,
  });

  final MetricState<JournalWallData> state;
  final Future<void> Function() onRetry;

  /// 请求窗口的周数（由控制器给出，卡面如实写出）。
  final int weeks;

  final bool isRefreshing;

  /// 读图口径：一格一天，深浅表示当天日志量。
  static const String basisNote = '一格一天，颜色越深表示当天日志越多。';

  @override
  Widget build(BuildContext context) {
    final AppTextStyles text = AppTheme.text(context);

    return PaperCard(
      outerBorder: true,
      padding: const EdgeInsets.all(20),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final fill =
              constraints.hasBoundedHeight && constraints.maxWidth >= 900;
          final wall = state.isReady
              ? _WallBody(data: state.requireValue, weeks: weeks)
              : null;
          final region = AsyncRegion(
            phase: _phaseOf(state.phase),
            minHeight: 200,
            padding: const EdgeInsets.symmetric(vertical: 2),
            loadingLabel: '正在读取${HomeMetricId.journalWall.label}',
            errorTitle: '暂不可用',
            errorMessage: state.failure?.message,
            onRetry: () => onRetry(),
            deniedTitle: '没有查看权限',
            deniedMessage: state.failure?.message,
            isRefreshing: isRefreshing && state.isReady,
            refreshSemanticsLabel: '重新读取',
            child: wall == null
                ? null
                : fill
                ? SizedBox.expand(
                    child: FittedBox(
                      fit: BoxFit.contain,
                      alignment: Alignment.topCenter,
                      child: SizedBox(width: 960, child: wall),
                    ),
                  )
                : wall,
          );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                HomeMetricId.journalWall.label,
                style: text.section.copyWith(fontSize: 22),
              ),
              const SizedBox(height: AppSpace.xs),
              Text(basisNote, style: text.dense.copyWith(fontSize: 16)),
              const SizedBox(height: AppSpace.sm),
              if (fill) Expanded(child: region) else region,
            ],
          );
        },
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
  const _WallBody({required this.data, required this.weeks});

  final JournalWallData data;
  final int weeks;

  @override
  Widget build(BuildContext context) {
    final AppTextStyles text = AppTheme.text(context);
    final JournalWallScale scale = JournalWallScale(data.maxCount);

    final range = Container(
      width: 320,
      padding: const EdgeInsets.all(28),
      constraints: const BoxConstraints(minHeight: 252),
      decoration: BoxDecoration(
        color: AppTheme.colors(context).mint,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('统计范围', style: text.body.copyWith(fontSize: 16)),
          const SizedBox(height: 16),
          Text(
            '${AppDate.dayShort(data.displayStart)}\n— ${AppDate.dayShort(data.displayEnd)}',
            style: text.section.copyWith(fontSize: 22, height: 1.5),
          ),
          const SizedBox(height: 20),
          Text('最近 $weeks 周，含今天', style: text.body.copyWith(fontSize: 16)),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const Divider(),
        const SizedBox(height: 4),
        LayoutBuilder(
          builder: (context, constraints) {
            final grid = JournalWallGrid(data: data, scale: scale);
            if (constraints.maxWidth < 900) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[grid, const SizedBox(height: 20), range],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                Expanded(flex: 3, child: grid),
                const SizedBox(width: 32),
                Expanded(
                  flex: 2,
                  child: Align(alignment: Alignment.center, child: range),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 4),
        if (scale.isEmptyWindow) Text('这段时间没有保存日志。', style: text.dense),
        const JournalWallLegend(),
      ],
    );
  }
}
