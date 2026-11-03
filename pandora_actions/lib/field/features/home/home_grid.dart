/// 首页顶部两个公司摘要的固定版式与格内状态。
///
/// 两区共享一个内容面，左右等宽；通知铃铛位于右侧独立列，不覆盖卡片。
/// 任何加载、空、失败、权限状态都不改变顶部高度，也不挤掉另一区。
library;

import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/paper_ui.dart';
import 'home_controller.dart';
import 'home_models.dart';
import 'home_tiles.dart';
import 'home_preview.dart';

/// 顶部公司摘要条：公司目标 | 公司十大重要事项 | 通知列。
class HomeSummaryStrip extends StatelessWidget {
  const HomeSummaryStrip({
    super.key,
    required this.controller,
    this.onExpand,
    this.trailing,
  });

  static const Key goalsDividerKey = Key('field-home-goals-company-divider');

  final FieldHomeController controller;
  final ValueChanged<HomeSectionId>? onExpand;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadius.cardBorder,
        border: Border.all(color: colors.hairline, width: AppStroke.hair),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Expanded(child: _cell(context, HomeSectionId.companyGoals)),
          Container(
            key: goalsDividerKey,
            width: AppStroke.hair,
            color: colors.hairline,
          ),
          Expanded(child: _cell(context, HomeSectionId.companyTasks)),
          if (trailing != null)
            SizedBox(
              width: 56,
              child: Align(alignment: Alignment.topCenter, child: trailing),
            ),
        ],
      ),
    );
  }

  Widget _cell(BuildContext context, HomeSectionId id) => HomeSectionCard(
    key: HomeSectionCard.keyFor(id),
    section: id,
    state: controller.stateOf(id),
    items: _itemsOf(id),
    onOpen: onExpand == null ? null : () => onExpand!(id),
    onRetry: () => controller.retry(id),
    onRefreshAll: () => unawaited(controller.refreshAll()),
    compact: true,
  );

  List<Widget> _itemsOf(HomeSectionId id) {
    switch (id) {
      case HomeSectionId.companyGoals:
        return <Widget>[
          for (final HomeGoalSummary goal in controller.companyGoals.items)
            HomeGoalTile(goal: goal),
        ];
      case HomeSectionId.companyTasks:
        return <Widget>[
          for (final HomeTaskSummary task in controller.companyTasks.items)
            HomeTaskTile(
              task: task,
              onOpen: () {},
              preview: true,
              compactPreview: true,
            ),
        ];
    }
  }
}

/// 一个固定公司摘要格：标题 + 该区读取状态 + 不可滚动预览。
class HomeSectionCard extends StatelessWidget {
  const HomeSectionCard({
    super.key,
    required this.section,
    required this.state,
    required this.items,
    required this.onRetry,
    this.onRefreshAll,
    this.onOpen,
    this.compact = false,
  });

  final HomeSectionId section;
  final VoidCallback? onOpen;
  final HomeSectionState<Object?> state;
  final List<Widget> items;
  final Future<void> Function() onRetry;
  final VoidCallback? onRefreshAll;
  final bool compact;

  static ValueKey<String> keyFor(HomeSectionId id) =>
      ValueKey<String>('field-home-section-${id.name}');

  @override
  Widget build(BuildContext context) {
    final AppTextStyles text = AppTheme.text(context);
    return Semantics(
      label: '展开${section.title}',
      button: onOpen != null,
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.xs,
            AppSpace.xxs,
            AppSpace.xs,
            AppSpace.xxs,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Semantics(
                header: true,
                child: Text(
                  section.title,
                  style: text.body.copyWith(fontWeight: FontWeight.w600),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(height: AppSpace.xxs),
              Expanded(child: _body(context)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _body(BuildContext context) {
    if (compact) return _compactBody(context);
    switch (state.status) {
      case HomeSectionStatus.idle:
      case HomeSectionStatus.loading:
        return const AsyncRegion(
          phase: AsyncPhase.loading,
          loadingLabel: '正在读取',
          padding: EdgeInsets.zero,
          minHeight: 0,
        );
      case HomeSectionStatus.empty:
        return AsyncRegion(
          phase: AsyncPhase.empty,
          emptyTitle: section.emptyTitle,
          emptyMessage: section.emptyMessage,
          padding: EdgeInsets.zero,
          minHeight: 0,
        );
      case HomeSectionStatus.denied:
        return AsyncRegion(
          phase: AsyncPhase.denied,
          deniedMessage: state.errorMessage,
          padding: EdgeInsets.zero,
          minHeight: 0,
        );
      case HomeSectionStatus.failed:
        return _failedBody(context);
      case HomeSectionStatus.ready:
        return _readyBody(context);
    }
  }

  /// 1/6 高的顶部格子使用紧凑状态，避免 AsyncRegion 的图标/文案/按钮
  /// 在窄屏大字号下撑破固定高度。
  Widget _compactBody(BuildContext context) {
    final AppTextStyles text = AppTheme.text(context);
    final AppColors colors = AppTheme.colors(context);
    switch (state.status) {
      case HomeSectionStatus.idle:
      case HomeSectionStatus.loading:
        return Align(
          alignment: Alignment.centerLeft,
          child: Row(
            children: <Widget>[
              SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: colors.inkMuted,
                ),
              ),
              const SizedBox(width: AppSpace.xxs),
              Expanded(
                child: Text(
                  '正在读取',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.dense,
                ),
              ),
            ],
          ),
        );
      case HomeSectionStatus.empty:
        return Align(
          alignment: Alignment.topLeft,
          child: Text(
            section.emptyMessage,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: text.dense,
          ),
        );
      case HomeSectionStatus.denied:
        return Align(
          alignment: Alignment.topLeft,
          child: Text(
            state.errorMessage ?? '没有查看权限。',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: text.dense,
          ),
        );
      case HomeSectionStatus.failed:
        return _failedBody(context);
      case HomeSectionStatus.ready:
        return _readyBody(context);
    }
  }

  Widget _failedBody(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        Expanded(
          child: Text(
            '${section.failureTitle}：${state.errorMessage ?? '请稍后重试。'}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: text.dense.copyWith(color: colors.danger),
          ),
        ),
        TextButton(
          style: TextButton.styleFrom(
            minimumSize: const Size(0, 28),
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxs),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            visualDensity: VisualDensity.compact,
          ),
          onPressed: () => unawaited(onRetry()),
          child: const Text('重新读取'),
        ),
      ],
    );
  }

  Widget _readyBody(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (state.refreshFailed)
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  '本次刷新失败：${state.errorMessage ?? '请稍后重试。'}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.text(context).dense
                      .copyWith(color: AppTheme.colors(context).danger),
                ),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 28),
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxs),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  visualDensity: VisualDensity.compact,
                ),
                onPressed: () => unawaited(onRetry()),
                child: const Text('重试'),
              ),
            ],
          ),
        Expanded(child: HomePreview(items: items)),
      ],
    );
  }
}
