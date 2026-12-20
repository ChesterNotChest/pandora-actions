import 'package:flutter/material.dart';

import '../../../core/ui/paper_ui.dart';
import '../home/admin_home_controller.dart';
import '../home/admin_home_models.dart';
import '../home/widgets/metric_card.dart';

class CustomerImportMetrics extends StatelessWidget {
  const CustomerImportMetrics({super.key, required this.controller});
  final AdminHomeController controller;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) => LayoutBuilder(
      builder: (context, box) {
        final scale = MediaQuery.textScalerOf(context).scale(1);
        final columns = box.maxWidth >= 720 * scale
            ? 4
            : box.maxWidth >= 320 * scale
            ? 2
            : 1;
        final time = controller.lastSuccess?.toLocal();
        final refreshing = controller.isRefreshing;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final id in HomeMetricId.countMetrics)
                  SizedBox(
                    width: (box.maxWidth - 12 * (columns - 1)) / columns,
                    child: MetricCard(
                      metric: id,
                      state: controller.countState(id),
                      isRefreshing: refreshing,
                      onRetry: () => controller.retry(id),
                    ),
                  ),
              ],
            ),
            Wrap(
              spacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                PaperButton(
                  label: '重新读取指标',
                  icon: PaperGlyph.refreshHint,
                  variant: PaperButtonVariant.secondary,
                  onPressed: refreshing ? null : controller.refresh,
                ),
                if (refreshing) const Text('刷新中…'),
                if (controller.hasUnavailableMetrics)
                  Text(time == null ? '指标暂不可用' : '部分指标暂不可用'),
                if (time != null)
                  Text('更新时间 ${time.toString().substring(11, 19)}'),
              ],
            ),
            const SizedBox(height: 12),
          ],
        );
      },
    ),
  );
}
