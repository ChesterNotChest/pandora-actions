import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/paper_ui.dart';
import 'admin_home_controller.dart';
import 'admin_home_models.dart';
import 'widgets/journal_wall_card.dart';
import 'widgets/metric_card.dart';

/// 管理端首页工作区内容：五项指标的呈现与动作。
///
/// 只呈现 `frontend--admin-home` 规定的五项（在岗人数、部门数、团队数、目标数、绿墙），
/// **没有**任务统计，也没有效率或完成率一类未确认的度量。
class AdminHomeView extends StatelessWidget {
  const AdminHomeView({
    super.key,
    required this.controller,
    this.fillHeight = false,
  });

  final AdminHomeController controller;
  final bool fillHeight;

  /// 四列 / 两列 / 单列的宽度断点（本页的响应式选择，不是设计档位）。
  static const double fourColumnBreakpoint = 960;
  static const double twoColumnBreakpoint = 560;

  @override
  Widget build(BuildContext context) {
    // stretch：卡片与绿墙占满工作区宽度。否则 Column 会按子项固有宽度收缩，
    // 宽屏上绿墙卡只占一部分宽度，与指标行右侧对不齐。
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            const Expanded(
              child: Text(
                '首页',
                style: TextStyle(
                  fontSize: 36,
                  fontWeight: FontWeight.w800,
                  height: 1.1,
                ),
              ),
            ),
            PaperButton(
              label: '重新读取指标',
              variant: PaperButtonVariant.secondary,
              icon: PaperGlyph.refreshHint,
              semanticHint: '重新读取五项指标',
              onPressed: () => controller.refresh(),
            ),
          ],
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final int columns = constraints.maxWidth >= fourColumnBreakpoint
                ? 4
                : (constraints.maxWidth >= twoColumnBreakpoint ? 2 : 1);
            const double gap = AppSpace.md;
            final List<HomeMetricId> metrics = HomeMetricId.countMetrics;
            // 同一行用 stretch 统一卡片高度：单行 4 张或 2×2 时，同一行的
            // 口径说明行数不同也不会让卡片高低参差。
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (
                  int start = 0;
                  start < metrics.length;
                  start += columns
                ) ...[
                  if (start > 0) const SizedBox(height: gap),
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        for (
                          int offset = 0;
                          offset < columns;
                          offset++
                        ) ...<Widget>[
                          if (offset > 0) const SizedBox(width: gap),
                          Expanded(
                            child: MetricCard(
                              metric: metrics[start + offset],
                              state: controller.countState(
                                metrics[start + offset],
                              ),
                              isRefreshing: controller.isRefreshing,
                              onRetry: () =>
                                  controller.retry(metrics[start + offset]),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ],
            );
          },
        ),
        const SizedBox(height: AppSpace.lg),
        if (fillHeight)
          Expanded(
            child: JournalWallCard(
              state: controller.journalWall,
              weeks: controller.greenWallWeeks,
              isRefreshing: controller.isRefreshing,
              onRetry: () => controller.retry(HomeMetricId.journalWall),
            ),
          )
        else
          JournalWallCard(
            state: controller.journalWall,
            weeks: controller.greenWallWeeks,
            isRefreshing: controller.isRefreshing,
            onRetry: () => controller.retry(HomeMetricId.journalWall),
          ),
      ],
    );
  }
}
