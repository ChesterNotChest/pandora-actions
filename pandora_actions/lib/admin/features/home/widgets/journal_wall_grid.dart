import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../journal_wall.dart';

/// 某一深浅值在当前主题下的最终颜色。
///
/// 深浅只用当前主题的角色色插值（内容表面 → 浅绿），页面不自建配色：
/// `0` 表示该日没有有效日志，用内容表面色（配合轻轮廓）；其余在
/// [AppColors.surface] 与 [AppColors.mint] 之间插值。
Color journalWallShadeColor(BuildContext context, double shade) {
  final AppColors colors = AppTheme.colors(context);
  if (shade <= 0) {
    return colors.surface;
  }
  return Color.lerp(
        colors.surface,
        colors.isAdminLight ? const Color(0xFF7FB96F) : colors.mint,
        shade,
      ) ??
      colors.mint;
}

/// 绿墙网格：列 = 周（周一起算），行 = 周一至周日，一格对应一个业务日期。
///
/// 只呈现每日合计：每格的提示文字是「业务日期 · N 条」，不含原文、作者或任何
/// 可定位到个人的明细；格与格之间只以深浅区分真实条数。
class JournalWallGrid extends StatelessWidget {
  const JournalWallGrid({super.key, required this.data, required this.scale});

  final JournalWallData data;
  final JournalWallScale scale;

  /// 放大的日格边长，保留桌面绿墙的完整可视高度。
  static const double cellSize = 27;

  /// 日格之间的留白。
  static const double cellGap = 8;

  /// 月份标签行高（密集文字一行）。
  static const double monthLabelHeight = AppSpace.md + 2;

  /// 单列宽度（格 + 间距）。
  static const double columnWidth = cellSize + cellGap;

  @override
  Widget build(BuildContext context) {
    final AppTextStyles text = AppTheme.text(context);
    final TextStyle labelStyle = text.dense.copyWith(fontSize: 16);

    // 窄屏或放大字号下横向可滚动：不挤压、不裁切、不为塞下内容缩字。
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            // 与网格首行对齐（月份标签行 + 其下间距）。
            padding: const EdgeInsets.only(
              top: monthLabelHeight + AppSpace.xxs,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                for (int row = 0; row < 7; row++) ...<Widget>[
                  SizedBox(
                    height: cellSize,
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Text(
                        AppDate.weekdayLabel(row + 1),
                        style: labelStyle,
                        maxLines: 1,
                        softWrap: false,
                      ),
                    ),
                  ),
                  if (row != 6) const SizedBox(height: cellGap),
                ],
              ],
            ),
          ),
          const SizedBox(width: AppSpace.xs),
          Padding(
            // 末列月份标签需要一点余量，避免被横向滚动裁掉。
            padding: const EdgeInsets.only(right: AppSpace.xl),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                SizedBox(
                  height: monthLabelHeight,
                  child: _MonthLabelBand(data: data, style: labelStyle),
                ),
                const SizedBox(height: AppSpace.xxs),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    for (
                      int index = 0;
                      index < data.weeks.length;
                      index++
                    ) ...<Widget>[
                      _weekColumn(data.weeks[index]),
                      if (index != data.weeks.length - 1)
                        const SizedBox(width: cellGap),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _weekColumn(JournalWallWeek week) {
    return Column(
      children: <Widget>[
        for (int row = 0; row < week.cells.length; row++) ...<Widget>[
          JournalWallDayTile(
            // key 只标在真实业务日期上：按周对齐多出来的空位不冒充数据。
            key: week.cells[row].isData
                ? JournalWallDayTile.keyFor(week.cells[row].date)
                : null,
            cell: week.cells[row],
            shade: scale.shadeFor(week.cells[row].count),
          ),
          if (row != week.cells.length - 1) const SizedBox(height: cellGap),
        ],
      ],
    );
  }
}

/// 月份标签带：按周列的实际跨度分组，而不是把整段月份文字塞进 20 宽的单列。
///
/// - 每组宽度 = 该月包含的周列数 × 单列宽度；
/// - 标签用短月份（如「6月」），完整年份与范围由卡片上的统计范围行给出；
/// - 跨月分组不足一行标签宽度时省略该标签（稀疏显示），不缩小字号、不裁切。
class _MonthLabelBand extends StatelessWidget {
  const _MonthLabelBand({required this.data, required this.style});

  final JournalWallData data;
  final TextStyle style;

  List<_MonthSpan> _spans() {
    final List<_MonthSpan> spans = <_MonthSpan>[];
    for (final JournalWallWeek week in data.weeks) {
      final DateTime monday = week.monday;
      if (spans.isEmpty ||
          spans.last.year != monday.year ||
          spans.last.month != monday.month) {
        spans.add(_MonthSpan(year: monday.year, month: monday.month));
      }
      spans.last.weekCount += 1;
    }
    return spans;
  }

  @override
  Widget build(BuildContext context) {
    final TextScaler scaler = MediaQuery.textScalerOf(context);
    return Row(
      children: <Widget>[
        for (final _MonthSpan span in _spans())
          SizedBox(
            width: span.weekCount * JournalWallGrid.columnWidth,
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                final String label = '${span.month}月';
                final TextPainter painter = TextPainter(
                  text: TextSpan(text: label, style: style),
                  textDirection: Directionality.of(context),
                  textScaler: scaler,
                  maxLines: 1,
                )..layout();
                final bool fits = painter.width <= constraints.maxWidth;
                painter.dispose();
                if (!fits) return const SizedBox.shrink();
                return Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    label,
                    key: ValueKey<String>(
                      'journal-month-${span.year}-${span.month}',
                    ),
                    style: style,
                    maxLines: 1,
                    softWrap: false,
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}

class _MonthSpan {
  _MonthSpan({required this.year, required this.month});

  final int year;
  final int month;
  int weekCount = 0;
}

/// 绿墙里的一格：一个业务日期与该日真实条数。
class JournalWallDayTile extends StatelessWidget {
  const JournalWallDayTile({
    super.key,
    required this.cell,
    required this.shade,
  });

  final JournalWallCell cell;

  /// 该格深浅（`0` = 该日 0 条）。
  final double shade;

  /// 稳定 key，供测试与定位按业务日期取格。
  static ValueKey<String> keyFor(DateTime date) => ValueKey<String>(
    'journal-wall-cell-'
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}',
  );

  @override
  Widget build(BuildContext context) {
    // 网格为按周对齐多出来的日期：不呈现、不计入、不冒充 0。
    if (!cell.isData) {
      return const SizedBox(
        width: JournalWallGrid.cellSize,
        height: JournalWallGrid.cellSize,
      );
    }

    final AppColors colors = AppTheme.colors(context);
    final Color color = journalWallShadeColor(context, shade);

    return Tooltip(
      message: '${AppDate.day(cell.date)} · ${cell.count} 条',
      child: Container(
        width: JournalWallGrid.cellSize,
        height: JournalWallGrid.cellSize,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(AppRadius.chip / 2),
          border: Border.all(color: colors.hairline, width: AppStroke.hair),
        ),
      ),
    );
  }
}

/// 绿墙图例：只有「少 / 多」与「0 条＝空白格」，不引入等级名或效率评价。
class JournalWallLegend extends StatelessWidget {
  const JournalWallLegend({super.key});

  /// 图例取样深浅（覆盖最浅到最深）。
  static const List<double> sampleShades = <double>[0, 0.25, 0.5, 0.75, 1];

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);

    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppSpace.xs,
      runSpacing: AppSpace.xxs,
      children: <Widget>[
        Text('条数少', style: text.dense),
        for (final double shade in sampleShades)
          Container(
            width: AppSpace.sm,
            height: AppSpace.sm,
            decoration: BoxDecoration(
              color: journalWallShadeColor(context, shade),
              borderRadius: BorderRadius.circular(AppRadius.chip / 2),
              border: Border.all(color: colors.hairline, width: AppStroke.hair),
            ),
          ),
        Text('条数多', style: text.dense),
        Text('0 条＝空白格', style: text.dense),
      ],
    );
  }
}
