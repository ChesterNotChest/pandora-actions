import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/ui/paper_ui.dart';
import '../audit_stats_controller.dart';
import '../audit_stats_models.dart';
import '../audit_texts.dart';

/// 最近 52 周操作结果热力图、图例与汇总。
///
/// 只消费统计接口的 [AuditStats]，不从列表分页遍历或推算；加载显示中性骨架，
/// 失败显示可重试错误且不显示墙，全零显示全灰墙。日格不点击、不联动列表。
class AuditStatsPanel extends StatelessWidget {
  const AuditStatsPanel({
    super.key,
    required this.controller,
    required this.onRetry,
  });

  static const Key skeletonKey = ValueKey<String>('audit-stats-skeleton');
  static const Key errorKey = ValueKey<String>('audit-stats-error');
  static const Key retryKey = ValueKey<String>('audit-stats-retry');
  static const Key summaryKey = ValueKey<String>('audit-stats-summary');

  final AuditStatsController controller;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    if (controller.isDenied) return const SizedBox.shrink();
    if (controller.isReady) {
      final AuditStats? stats = controller.stats;
      if (stats != null) return _buildReady(context, stats);
    }
    if (controller.isFailed) return _buildFailed(context);
    return _buildLoading(context);
  }

  Widget _buildLoading(BuildContext context) {
    final AppTextStyles styles = AppTheme.text(context);
    final AppColors colors = AppTheme.colors(context);
    return PaperCard(
      outerBorder: true,
      borderRadius: AppRadius.cardBorder,
      key: skeletonKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          PaperSectionTitle(AuditTexts.statsTitle),
          const SizedBox(height: AppSpace.sm),
          Container(
            height: 88,
            decoration: BoxDecoration(
              color: colors.hairline.withValues(alpha: 0.25),
              borderRadius: AppRadius.cardBorder,
            ),
          ),
          const SizedBox(height: AppSpace.xs),
          Text(
            AuditTexts.statsLoading,
            style: styles.dense.copyWith(color: colors.inkMuted),
          ),
        ],
      ),
    );
  }

  Widget _buildFailed(BuildContext context) {
    final AppTextStyles styles = AppTheme.text(context);
    final AppColors colors = AppTheme.colors(context);
    final String message = controller.failure?.description ?? '统计暂时无法读取，请稍后重试。';
    return PaperCard(
      outerBorder: true,
      borderRadius: AppRadius.cardBorder,
      key: errorKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          PaperSectionTitle(AuditTexts.statsTitle),
          const SizedBox(height: AppSpace.xs),
          Text(
            AuditTexts.statsErrorTitle,
            style: styles.body.copyWith(color: colors.danger),
          ),
          const SizedBox(height: AppSpace.xxs),
          Text(message, style: styles.dense),
          const SizedBox(height: AppSpace.sm),
          PaperButton(
            key: retryKey,
            label: AuditTexts.statsRetryLabel,
            variant: PaperButtonVariant.secondary,
            icon: PaperGlyph.refreshHint,
            onPressed: onRetry,
          ),
        ],
      ),
    );
  }

  Widget _buildReady(BuildContext context, AuditStats stats) {
    return PaperCard(
      outerBorder: true,
      borderRadius: AppRadius.cardBorder,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wall = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PaperSectionTitle(AuditTexts.statsTitle),
              const SizedBox(height: AppSpace.xs),
              Text('最近 52 周操作结果', style: AppTheme.text(context).dense),
              const SizedBox(height: AppSpace.xs),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: AuditResultWall(stats: stats),
              ),
              const SizedBox(height: AppSpace.sm),
              const AuditWallLegend(),
            ],
          );
          if (constraints.maxWidth >= 1000) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: wall),
                const SizedBox(width: 24),
                SizedBox(width: 312, child: AuditStatsSummary(stats: stats)),
              ],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              wall,
              const SizedBox(height: AppSpace.md),
              AuditStatsSummary(stats: stats),
            ],
          );
        },
      ),
    );
  }
}

/// 52 列×7 行、周一起的业务日热力图。
class AuditResultWall extends StatelessWidget {
  const AuditResultWall({super.key, required this.stats});

  static const double cellSize = 11;
  static const double gap = 3;
  static const double pitch = cellSize + gap;
  static const double weekdayColumnWidth = 32;
  static const double monthRowHeight = 14;

  final AuditStats stats;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final Map<DateTime, AuditDayCount> byDate = stats.byDate;
    final int maxSuccess = stats.maxSuccessCount;
    final int maxFailed = stats.maxFailedCount;
    final List<Widget> weekColumns = <Widget>[];
    final List<Widget> monthCells = <Widget>[];
    DateTime? previousMonday;
    for (int week = 0; week < AuditStats.windowWeeks; week++) {
      final DateTime monday = stats.windowStart.add(Duration(days: week * 7));
      final String? monthLabel =
          week == 0 ||
              previousMonday == null ||
              previousMonday.month != monday.month
          ? '${monday.month}月'
          : null;
      previousMonday = monday;
      monthCells.add(
        SizedBox(
          width: pitch,
          height: monthRowHeight,
          child: monthLabel == null
              ? const SizedBox.shrink()
              : Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    monthLabel,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.visible,
                    style: TextStyle(
                      fontSize: 10,
                      color: colors.inkMuted,
                      height: 1,
                    ),
                  ),
                ),
        ),
      );

      final List<Widget> cells = <Widget>[];
      for (int row = 0; row < 7; row++) {
        final DateTime date = monday.add(Duration(days: row));
        final AuditDayCount? day = byDate[date];
        Widget cell;
        if (day == null || day.future) {
          cell = const SizedBox(width: cellSize, height: cellSize);
        } else {
          final AuditWallCellStyle style = AuditWallCellStyle.forDay(
            day,
            maxSuccess: maxSuccess,
            maxFailed: maxFailed,
          );
          cell = AuditWallCell(
            key: ValueKey<String>(
              'audit-wall-cell-${AuditStats.dateKey(date)}',
            ),
            day: day,
            color: style.color,
            gradient: style.gradient,
          );
        }
        cells.add(
          Padding(
            padding: const EdgeInsets.only(bottom: gap),
            child: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(width: cellSize, child: cell),
            ),
          ),
        );
      }
      weekColumns.add(
        Padding(
          padding: const EdgeInsets.only(right: gap),
          child: SizedBox(
            width: cellSize,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: cells,
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const SizedBox(width: weekdayColumnWidth),
            ...monthCells,
          ],
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            SizedBox(
              width: weekdayColumnWidth,
              child: Column(
                children: <Widget>[
                  for (int row = 0; row < 7; row++)
                    SizedBox(
                      height: pitch,
                      child: Align(
                        alignment: Alignment.topLeft,
                        child: Text(
                          _weekdayLabel(row),
                          maxLines: 1,
                          softWrap: false,
                          style: TextStyle(
                            fontSize: 10,
                            color: colors.inkMuted,
                            height: 1,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            ...weekColumns,
          ],
        ),
      ],
    );
  }

  static String _weekdayLabel(int row) => switch (row) {
    0 => '周一',
    2 => '周三',
    4 => '周五',
    _ => '',
  };
}

/// 单个热力图格子。
class AuditWallCell extends StatelessWidget {
  const AuditWallCell({
    super.key,
    required this.day,
    required this.color,
    this.gradient,
  });

  final AuditDayCount day;
  final Color color;
  final Gradient? gradient;

  @override
  Widget build(BuildContext context) {
    final String date = AppDate.dayShort(day.date);
    final String semantics = AuditTexts.wallCellText(
      date: date,
      success: day.success,
      failed: day.failed,
      total: day.total,
      status: day.status.label,
    );
    return Tooltip(
      message: semantics,
      child: Semantics(
        container: true,
        label: semantics,
        child: ExcludeSemantics(
          child: Container(
            width: AuditResultWall.cellSize,
            height: AuditResultWall.cellSize,
            decoration: BoxDecoration(
              color: gradient == null ? color : null,
              gradient: gradient,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
      ),
    );
  }
}

/// 由日计数计算四级色阶或混合斜线。
@immutable
class AuditWallCellStyle {
  const AuditWallCellStyle({required this.color, this.gradient});

  static const Color empty = Color(0xFFF0F0F0);
  static const List<Color> successColors = <Color>[
    Color(0xFFB7EB8F),
    Color(0xFF73D13D),
    Color(0xFF389E0D),
    Color(0xFF237804),
  ];
  static const List<Color> failureColors = <Color>[
    Color(0xFFFFCCC7),
    Color(0xFFFF7875),
    Color(0xFFF5222D),
    Color(0xFFA8071A),
  ];

  final Color color;
  final Gradient? gradient;

  factory AuditWallCellStyle.forDay(
    AuditDayCount day, {
    required int maxSuccess,
    required int maxFailed,
  }) {
    if (day.success > 0 && day.failed > 0) {
      final Color red = failureColors[_level(day.failed, maxFailed) - 1];
      final Color green = successColors[_level(day.success, maxSuccess) - 1];
      return AuditWallCellStyle(
        color: empty,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[red, red, green, green],
          stops: const <double>[0, 0.49, 0.51, 1],
        ),
      );
    }
    if (day.success > 0) {
      return AuditWallCellStyle(
        color: successColors[_level(day.success, maxSuccess) - 1],
      );
    }
    if (day.failed > 0) {
      return AuditWallCellStyle(
        color: failureColors[_level(day.failed, maxFailed) - 1],
      );
    }
    return const AuditWallCellStyle(color: empty);
  }

  static int _level(int count, int max) {
    if (count <= 0) return 0;
    final double ratio = count / (max <= 0 ? 1 : max);
    if (ratio <= 0.25) return 1;
    if (ratio <= 0.5) return 2;
    if (ratio <= 0.75) return 3;
    return 4;
  }
}

/// 图例：文字与色块同时存在。
class AuditWallLegend extends StatelessWidget {
  const AuditWallLegend({super.key});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSpace.md,
      runSpacing: AppSpace.xs,
      children: <Widget>[
        const _LegendItem(
          label: AuditTexts.legendNone,
          color: AuditWallCellStyle.empty,
        ),
        const _LegendItem(
          label: AuditTexts.legendSuccess,
          color: Color(0xFF73D13D),
        ),
        const _LegendItem(
          label: AuditTexts.legendFailure,
          color: Color(0xFFF5222D),
        ),
        _LegendItem(
          label: AuditTexts.legendMixed,
          color: AuditWallCellStyle.empty,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[
              AuditWallCellStyle.failureColors[1],
              AuditWallCellStyle.failureColors[1],
              AuditWallCellStyle.successColors[1],
              AuditWallCellStyle.successColors[1],
            ],
            stops: const <double>[0, 0.49, 0.51, 1],
          ),
        ),
      ],
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({required this.label, required this.color, this.gradient});

  final String label;
  final Color color;
  final Gradient? gradient;

  @override
  Widget build(BuildContext context) {
    final AppTextStyles styles = AppTheme.text(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: AuditResultWall.cellSize,
          height: AuditResultWall.cellSize,
          decoration: BoxDecoration(
            color: gradient == null ? color : null,
            gradient: gradient,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: AppSpace.xxs),
        Text(label, style: styles.dense),
      ],
    );
  }
}

/// 最近 52 周汇总；与列表当前筛选总数分开标注。
class AuditStatsSummary extends StatelessWidget {
  const AuditStatsSummary({super.key, required this.stats});

  final AuditStats stats;

  @override
  Widget build(BuildContext context) {
    final AppTextStyles styles = AppTheme.text(context);
    final AppColors colors = AppTheme.colors(context);
    return Container(
      key: AuditStatsPanel.summaryKey,
      padding: const EdgeInsets.all(24),
      constraints: const BoxConstraints(minHeight: 208),
      decoration: BoxDecoration(
        color: colors.paper,
        borderRadius: AppRadius.cardBorder,
        border: Border.all(color: colors.hairline, width: AppStroke.hair),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Text(
            AuditTexts.statsSummaryTitle,
            style: styles.body.copyWith(
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppSpace.sm),
          _SummaryLine(
            label: AuditTexts.statsTotalLabel,
            value: stats.total,
            emphasize: true,
          ),
          Divider(height: AppSpace.xs, color: colors.hairline),
          _SummaryLine(
            label: AuditTexts.statsSuccessLabel,
            value: stats.succeeded,
          ),
          Divider(height: AppSpace.xs, color: colors.hairline),
          _SummaryLine(
            label: AuditTexts.statsFailureLabel,
            value: stats.failed,
          ),
        ],
      ),
    );
  }
}

class _SummaryLine extends StatelessWidget {
  const _SummaryLine({
    required this.label,
    required this.value,
    this.emphasize = false,
  });

  final String label;
  final int value;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    final AppTextStyles styles = AppTheme.text(context);
    final AppColors colors = AppTheme.colors(context);
    return Row(
      children: <Widget>[
        Expanded(
          child: Text(
            label,
            style: styles.dense.copyWith(fontSize: 16, color: colors.inkMuted),
          ),
        ),
        Text(
          '$value',
          style: (emphasize ? styles.body : styles.dense).copyWith(
            fontSize: emphasize ? 20 : 18,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}
