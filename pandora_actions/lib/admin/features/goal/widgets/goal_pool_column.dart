import 'dart:async';

import 'package:flutter/material.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import '../goal_controller.dart';
import '../goal_models.dart';
import 'goal_async_phase.dart';
import 'goal_column_frame.dart';
import 'goal_edit_dialog.dart';
import 'goal_table.dart';

/// 目标池列区。
///
/// 界面标题统一为「目标池」（不显示「未结束目标池」），只列出进行中目标；
/// 表格展示目标原文、创建者、最近编辑时间与两态状态，不新增期限、紧急度，
/// 也不借用任务的审核状态。
class GoalPoolColumn extends StatelessWidget {
  const GoalPoolColumn({
    super.key,
    required this.controller,
    required this.onOpenArchive,
  });

  final AdminGoalController controller;

  /// 进入独立归档目标页的入口（路由由外壳 owner 承担，这里只发起）。
  final VoidCallback onOpenArchive;

  @override
  Widget build(BuildContext context) {
    final List<AdminGoal> goals = controller.poolGoals;

    return GoalColumnFrame(
      title: '目标池',
      titleSuffix: controller.poolTotal == null
          ? null
          : '共 ${controller.poolTotal} 条',
      actions: <Widget>[
        PaperIconButton(
          glyph: PaperGlyph.refreshHint,
          semanticLabel: '刷新目标池',
          tooltip: '重新读取目标池',
          size: 20,
          enabled: !controller.poolWriteBusy && !controller.poolRefreshing,
          onPressed: () => controller.refreshPool(),
        ),
        if (controller.canEdit)
          PaperButton(
            label: '新建目标',
            icon: PaperGlyph.plus,
            height: 36,
            // 打开表单不是「提交中」：不要把这个 Future 交给按钮，
            // 否则对话框开着时按钮会一直转圈（也如实反映真实状态）。
            onPressed: controller.poolWriteBusy
                ? null
                : () => unawaited(_openCreate(context)),
          ),
        PaperButton(
          label: '查看归档目标',
          icon: PaperGlyph.list,
          variant: PaperButtonVariant.secondary,
          height: 36,
          onPressed: onOpenArchive,
        ),
      ],
      body: AsyncRegion(
        phase: goalAsyncPhase(
          controller.poolPhase,
          isEmpty: controller.poolIsEmpty,
        ),
        emptyTitle: '目标池为空',
        errorTitle: '目标池读取失败',
        errorMessage: controller.poolFailure?.message,
        onRetry: () => controller.refreshPool(),
        deniedTitle: '没有查看目标的权限',
        deniedMessage: controller.poolFailure?.message,
        onRefreshSemanticsAction: () => controller.refreshPool(),
        refreshSemanticsLabel: '重新读取目标池',
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            // 五列表格需要完整列宽；窄列改为紧凑行，字段与动作一个不少。
            final bool compact =
                constraints.maxWidth < GoalTableRow.compactBreakpoint;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (!compact) const GoalTableHeaderRow(),
                Expanded(
                  child: ListView.builder(
                    padding: EdgeInsets.zero,
                    itemCount: goals.length,
                    itemBuilder: (BuildContext context, int index) {
                      final AdminGoal goal = goals[index];
                      return GoalTableRow(
                        key: ValueKey<String>('goal-pool-row-${goal.id}'),
                        goal: goal,
                        keyPrefix: 'goal-pool',
                        compact: compact,
                        actions: _RowActions(
                          controller: controller,
                          goal: goal,
                          onEdit: () => unawaited(_openEdit(context, goal)),
                          onArchive: () =>
                              unawaited(_confirmArchive(context, goal)),
                        ),
                      );
                    },
                  ),
                ),
              ],
            );
          },
        ),
      ),
      footer: _PoolFooter(controller: controller),
    );
  }

  Future<void> _openCreate(BuildContext context) async {
    controller.clearActionFailure();
    await GoalEditDialog.show(
      context,
      title: '新建目标',
      confirmLabel: '创建',
      onSubmit: (String value) async {
        final bool ok = await controller.createGoal(value);
        if (ok) {
          return null;
        }
        return controller.actionFailure?.message ?? '创建未能完成，请稍后重试';
      },
    );
  }

  Future<void> _openEdit(BuildContext context, AdminGoal goal) async {
    controller.clearActionFailure();
    await GoalEditDialog.show(
      context,
      title: '编辑目标原文',
      confirmLabel: '保存',
      initialText: goal.text,
      onSubmit: (String value) async {
        final bool ok = await controller.updateGoalText(
          goalId: goal.id,
          text: value,
        );
        if (ok) {
          return null;
        }
        return controller.actionFailure?.message ?? '保存未能完成，请稍后重试';
      },
    );
  }

  Future<void> _confirmArchive(BuildContext context, AdminGoal goal) async {
    controller.clearActionFailure();
    // 归档是危险动作：明确动作文字说明后果；这不是审批，归档立即生效。
    final bool confirmed = await showPaperConfirmDialog(
      context,
      title: '归档目标',
      message:
          '确认归档「${goal.text}」？归档立即生效：该目标不再出现在目标池，'
          '也会从公司十大目标中移出。',
      confirmLabel: '归档',
      danger: true,
    );
    if (!confirmed) {
      return;
    }
    await controller.archiveGoal(goal.id);
  }
}

class _RowActions extends StatelessWidget {
  const _RowActions({
    required this.controller,
    required this.goal,
    required this.onEdit,
    required this.onArchive,
  });

  final AdminGoalController controller;
  final AdminGoal goal;
  final VoidCallback onEdit;
  final VoidCallback onArchive;

  @override
  Widget build(BuildContext context) {
    final bool busy = controller.isBusy(goal.id);
    final bool writeBusy = controller.poolWriteBusy;
    final bool configBusy = controller.configWriteBusy;
    final bool inConfig = controller.configDraftIds.contains(goal.id);
    final bool atLimit = controller.configSlots == 0;

    final String tooltip = inConfig
        ? '已在公司十大目标配置中'
        : (atLimit ? '公司十大目标已满十条，需先移出一条' : '加入公司十大目标');

    // 行内动作区在窄列下不横向溢出：用 Wrap 换行，不裁切、不隐藏任何动作。
    // 命中范围 40 与 size 20 保持紧凑数据行的密度（图标本身仍为同一系列）。
    return Wrap(
      alignment: WrapAlignment.end,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppSpace.xxs,
      runSpacing: AppSpace.xxs,
      children: <Widget>[
        // 写入在途（编辑/归档）：显示进度并禁用本行动作，不重复提交。
        // 打开对话框本身不算提交，因此按钮不常驻转圈。
        if (busy)
          Semantics(
            liveRegion: true,
            label: '正在处理该目标',
            child: const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: AppStroke.strong),
            ),
          ),
        if (controller.canConfigure)
          PaperIconButton(
            key: ValueKey<String>('goal-pool-add-${goal.id}'),
            glyph: PaperGlyph.plus,
            semanticLabel: '加入公司十大目标：${goal.text}',
            tooltip: tooltip,
            size: 20,
            hitSize: 40,
            enabled: !inConfig && !atLimit && !busy && !configBusy,
            onPressed: () => controller.addToConfig(goal.id),
          ),
        if (controller.canEdit) ...<Widget>[
          PaperIconButton(
            key: ValueKey<String>('goal-pool-edit-${goal.id}'),
            glyph: PaperGlyph.edit,
            semanticLabel: '编辑目标原文：${goal.text}',
            tooltip: '编辑目标原文',
            size: 20,
            hitSize: 40,
            enabled: !writeBusy,
            onPressed: onEdit,
          ),
          PaperButton(
            key: ValueKey<String>('goal-pool-archive-${goal.id}'),
            label: '归档',
            variant: PaperButtonVariant.danger,
            height: 32,
            onPressed: writeBusy || controller.configSaving ? null : onArchive,
          ),
        ],
      ],
    );
  }
}

class _PoolFooter extends StatelessWidget {
  const _PoolFooter({required this.controller});

  final AdminGoalController controller;

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.colors(context);
    final text = AppTheme.text(context);
    final GoalFailure? moreFailure = controller.poolMoreFailure;
    final GoalFailure? reconcileFailure = controller.poolReconcileFailure;
    // 只有归档动作的失败才在目标池行内提示；表单失败由对话框自己呈现。
    final GoalFailure? archiveFailure = controller.archiveFailure;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (controller.poolRefreshing)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.xxs),
            child: Text(
              '正在重新读取目标池…',
              style: text.dense.copyWith(color: colors.inkMuted),
            ),
          ),
        if (archiveFailure != null)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.xxs),
            child: Text(
              '归档失败：${archiveFailure.message}；目标与展示配置均未改变。',
              style: text.dense.copyWith(color: colors.danger),
            ),
          ),
        if (reconcileFailure != null)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.xxs),
            child: Text(
              '修改已保存，但列表暂时无法刷新：${reconcileFailure.message}',
              style: text.dense.copyWith(color: colors.danger),
            ),
          ),
        if (moreFailure != null)
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  '加载失败：${moreFailure.message}',
                  style: text.dense.copyWith(color: colors.danger),
                ),
              ),
              PaperButton(
                label: '重新加载',
                icon: PaperGlyph.refreshHint,
                variant: PaperButtonVariant.secondary,
                height: 32,
                onPressed: controller.poolWriteBusy
                    ? null
                    : () => controller.loadMorePool(),
              ),
            ],
          )
        else if (controller.poolLoadingMore)
          Text('正在加载', style: text.dense.copyWith(color: colors.inkMuted))
        else if (controller.poolHasMore)
          Align(
            alignment: Alignment.centerLeft,
            child: PaperButton(
              label: '加载更多',
              variant: PaperButtonVariant.secondary,
              height: 32,
              onPressed: controller.poolWriteBusy
                  ? null
                  : () => controller.loadMorePool(),
            ),
          )
        else if (controller.poolPhase == GoalListPhase.ready &&
            controller.poolGoals.isNotEmpty)
          Text('没有更多了', style: text.dense.copyWith(color: colors.inkMuted)),
      ],
    );
  }
}
