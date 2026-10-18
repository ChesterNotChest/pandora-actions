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
  const AdminHomeView({super.key, required this.controller});

  final AdminHomeController controller;

  /// 四列 / 两列 / 单列的宽度断点（本页的响应式选择，不是设计档位）。
  static const double fourColumnBreakpoint = 960;
  static const double twoColumnBreakpoint = 560;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Align(
          alignment: Alignment.centerRight,
          child: PaperButton(
            label: '重新读取指标',
            variant: PaperButtonVariant.secondary,
            icon: PaperGlyph.refreshHint,
            semanticHint: '重新读取五项指标',
            onPressed: () => controller.refresh(),
          ),
        ),
        const SizedBox(height: AppSpace.md),
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final int columns = constraints.maxWidth >= fourColumnBreakpoint
                ? 4
                : (constraints.maxWidth >= twoColumnBreakpoint ? 2 : 1);
            const double gap = AppSpace.md;
            final double cardWidth =
                (constraints.maxWidth - gap * (columns - 1)) / columns;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: <Widget>[
                for (final HomeMetricId id in HomeMetricId.countMetrics)
                  SizedBox(
                    width: cardWidth,
                    child: MetricCard(
                      metric: id,
                      state: controller.countState(id),
                      isRefreshing: controller.isRefreshing,
                      onRetry: () => controller.retry(id),
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: AppSpace.lg),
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
