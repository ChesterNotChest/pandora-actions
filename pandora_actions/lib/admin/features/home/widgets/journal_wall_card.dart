import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/ui/paper_ui.dart';
import '../admin_home_models.dart';
import '../journal_wall.dart';
import 'journal_wall_grid.dart';

/// 绿墙卡片：每天保存的日志数。
///
/// 卡面**必须**写出按日日志量口径、可见范围与「不含个人明细」的边界，
/// 深浅只表达当天日志数，不引入等级名或评价，也不提供任何进入
/// 单条日志原文/作者的入口。文案面向普通管理用户，实现术语（聚合、
/// 逻辑删除、东八区等）留在端口契约里。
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

  /// 口径说明：一格一天、同人同日只计一次。
  static const String basisNote =
      '每天保存的日志数：一格代表一天，颜色越深表示当天保存的日志越多。'
      '同一个人同一天只计一次，当天重写不会重复计数。';

  /// 边界说明：只有每天合计，深浅不代表等级或评价。
  static const String boundaryNote =
      '只显示每天的总数，不含任何人的日志原文或作者信息；'
      '颜色深浅只表示当天日志数量，不代表考核或评价。';

  /// 权限说明：只统计当前账号有权查看的范围。
  static const String scopeNote = '只统计你有权查看的范围。';

  @override
  Widget build(BuildContext context) {
    final AppTextStyles text = AppTheme.text(context);

    return PaperCard(
      padding: const EdgeInsets.all(AppSpace.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(HomeMetricId.journalWall.label, style: text.section),
          const SizedBox(height: AppSpace.xs),
          Text(basisNote, style: text.dense),
          const SizedBox(height: AppSpace.xxs),
          Text(boundaryNote, style: text.dense),
          const SizedBox(height: AppSpace.xxs),
          Text(scopeNote, style: text.dense),
          const SizedBox(height: AppSpace.sm),
          AsyncRegion(
            phase: _phaseOf(state.phase),
            minHeight: 200,
            padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
            loadingLabel: '正在读取${HomeMetricId.journalWall.label}',
            errorTitle: '暂不可用',
            errorMessage: state.failure?.message,
            onRetry: () => onRetry(),
            deniedTitle: '没有查看权限',
            deniedMessage: state.failure?.message,
            isRefreshing: isRefreshing && state.isReady,
            refreshSemanticsLabel: '重新读取',
            child: state.isReady
                ? _WallBody(data: state.requireValue, weeks: weeks)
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

class _WallBody extends StatelessWidget {
  const _WallBody({required this.data, required this.weeks});

  final JournalWallData data;
  final int weeks;

  @override
  Widget build(BuildContext context) {
    final AppTextStyles text = AppTheme.text(context);
    final JournalWallScale scale = JournalWallScale(data.maxCount);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          '统计范围：${AppDate.dayShort(data.displayStart)}–'
          '${AppDate.dayShort(data.displayEnd)}（最近 $weeks 周，含今天）。',
          style: text.dense,
        ),
        if (data.hasCoverageGap) ...<Widget>[
          const SizedBox(height: AppSpace.xxs),
          Text('数据只覆盖了部分日期：未覆盖的日期不显示为 0，也不计入统计。', style: text.dense),
        ],
        const SizedBox(height: AppSpace.sm),
        JournalWallGrid(data: data, scale: scale),
        const SizedBox(height: AppSpace.sm),
        if (scale.isEmptyWindow) ...<Widget>[
          Text('这段时间没有保存日志：以上各天的日志数都是 0。', style: text.dense),
          const SizedBox(height: AppSpace.xs),
        ],
        const JournalWallLegend(),
      ],
    );
  }
}
