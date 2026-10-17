import 'dart:async';

import 'package:flutter/material.dart';
import 'package:pandora_actions/admin/shell/admin_long_text.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import '../goal_controller.dart';
import '../goal_models.dart';
import 'goal_async_phase.dart';
import 'goal_column_frame.dart';
import 'goal_drag_handle.dart';
import 'goal_picker_dialog.dart';
import 'goal_remove_button.dart';

/// 公司十大目标展示配置列区（管理端）。
///
/// - 从进行中目标中**显式选取**，名单为空是合法状态，最多十条；
/// - 已入选行左侧三横线把手拖动排序（无「上移」「下移」文字按钮），
///   右侧圆形 X 只移出配置：紧凑前移、不自动补位、不删除、不归档；
/// - 修改先落在本地草稿，保存失败保留修改并明确提示未保存；
/// - 无配置修改权限时不呈现任何编辑控件（页面可见性不授予写权限）。
class GoalDisplayConfigColumn extends StatelessWidget {
  const GoalDisplayConfigColumn({super.key, required this.controller});

  final AdminGoalController controller;

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.colors(context);
    final List<AdminGoal> goals = controller.configDraftGoals;
    final bool editable = controller.canConfigure;
    final String configSummary =
        '展示配置 · 已选 ${goals.length}/${AdminGoalController.maxConfigEntries}';

    return GoalColumnFrame(
      title: '公司十大目标',
      titleSuffix: configSummary,
      subtitle: '选取与顺序独立保存，不影响目标本身。',
      actions: <Widget>[
        PaperIconButton(
          glyph: PaperGlyph.refreshHint,
          semanticLabel: '刷新公司十大目标配置',
          tooltip: '重新读取展示配置（不覆盖未保存修改）',
          size: 20,
          onPressed: () => controller.refreshConfig(),
        ),
        if (editable)
          PaperButton(
            label: '选择目标…',
            icon: PaperGlyph.check,
            variant: PaperButtonVariant.secondary,
            height: 36,
            // 打开选择器不是「提交中」：不要把 Future 交给按钮，避免常驻转圈。
            onPressed: () => unawaited(_openPicker(context)),
          ),
      ],
      body: AsyncRegion(
        phase: goalAsyncPhase(controller.configPhase, isEmpty: goals.isEmpty),
        emptyTitle: '尚未配置公司十大目标',
        emptyMessage: editable ? '从目标池显式选择最多十条进行中的目标。' : '管理员尚未配置公司十大目标。',
        errorTitle: '展示配置读取失败',
        errorMessage: controller.configFailure?.message,
        onRetry: () => controller.refreshConfig(),
        deniedTitle: '没有查看目标的权限',
        deniedMessage: controller.configFailure?.message,
        onRefreshSemanticsAction: () => controller.refreshConfig(),
        refreshSemanticsLabel: '重新读取展示配置',
        child: ReorderableListView.builder(
          padding: EdgeInsets.zero,
          physics: const ClampingScrollPhysics(),
          buildDefaultDragHandles: false,
          itemCount: goals.length,
          onReorderItem: (int oldIndex, int newIndex) {
            // onReorderItem 已按「移除 oldIndex 后」折算落点，直接用即可。
            controller.moveConfigEntry(oldIndex, newIndex);
          },
          proxyDecorator:
              (Widget child, int index, Animation<double> animation) {
                return Material(
                  type: MaterialType.transparency,
                  child: Container(
                    decoration: BoxDecoration(
                      color: colors.surface,
                      borderRadius: BorderRadius.circular(AppRadius.field),
                      border: Border.all(
                        color: colors.ink,
                        width: AppStroke.strong,
                      ),
                    ),
                    child: child,
                  ),
                );
              },
          itemBuilder: (BuildContext context, int index) {
            final AdminGoal goal = goals[index];
            return _ConfigRow(
              key: ValueKey<String>('goal-config-row-${goal.id}'),
              goal: goal,
              index: index,
              editable: editable,
              isFirst: index == 0,
              isLast: index == goals.length - 1,
              controller: controller,
            );
          },
        ),
      ),
      footer: _ConfigFooter(controller: controller),
    );
  }

  Future<void> _openPicker(BuildContext context) async {
    controller.clearConfigEditFailure();
    await GoalPickerDialog.show(
      context,
      candidates: controller.poolGoals,
      initialSelection: controller.configDraftIds,
      maxCount: AdminGoalController.maxConfigEntries,
      onConfirm: (List<String> ids) async {
        final bool ok = controller.applyConfigSelection(ids);
        if (ok) {
          return null;
        }
        return controller.configEditFailure?.message ?? '选择未被接受，请重试';
      },
    );
  }
}

class _ConfigRow extends StatelessWidget {
  const _ConfigRow({
    super.key,
    required this.goal,
    required this.index,
    required this.editable,
    required this.isFirst,
    required this.isLast,
    required this.controller,
  });

  final AdminGoal goal;
  final int index;
  final bool editable;
  final bool isFirst;
  final bool isLast;
  final AdminGoalController controller;

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.colors(context);
    final text = AppTheme.text(context);

    return Material(
      type: MaterialType.transparency,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(color: colors.hairline, width: AppStroke.hair),
          ),
        ),
        child: Row(
          children: <Widget>[
            if (editable)
              GoalDragHandle(
                key: ValueKey<String>('goal-config-handle-${goal.id}'),
                index: index,
                goalText: goal.text,
                onMoveUp: isFirst
                    ? null
                    : () => controller.moveConfigEntryBy(index, -1),
                onMoveDown: isLast
                    ? null
                    : () => controller.moveConfigEntryBy(index, 1),
              ),
            SizedBox(
              width: 24,
              child: Text(
                '${index + 1}',
                style: text.nav.copyWith(color: colors.inkMuted),
              ),
            ),
            Expanded(
              child: AdminOverflowText(
                key: ValueKey<String>('goal-config-text-${goal.id}'),
                text: goal.text,
                style: text.dense,
                semanticsLabel: '展示顺序第 ${index + 1} 条：${goal.text}',
              ),
            ),
            if (editable)
              GoalRemoveButton(
                key: ValueKey<String>('goal-config-remove-${goal.id}'),
                goalText: goal.text,
                onPressed: () => controller.removeFromConfig(goal.id),
              ),
          ],
        ),
      ),
    );
  }
}

class _ConfigFooter extends StatelessWidget {
  const _ConfigFooter({required this.controller});

  final AdminGoalController controller;

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.colors(context);
    final text = AppTheme.text(context);
    final GoalFailure? editFailure = controller.configEditFailure;
    final GoalFailure? writeFailure = controller.configWriteFailure;
    final bool canRevert = controller.configDirty;
    final bool canSave = controller.configDirty && !controller.configSaving;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (!controller.canConfigure)
          Text(
            controller.accessResolved
                ? '当前职位仅可查看公司十大目标，不能修改配置。'
                : '当前无法确认修改权限，已按只读呈现。',
            style: text.dense.copyWith(color: colors.inkMuted),
          )
        else
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpace.xs,
            runSpacing: AppSpace.xxs,
            children: <Widget>[
              Text(
                controller.configDirty ? '有未保存的修改' : '配置已保存',
                style: text.dense.copyWith(color: colors.inkMuted),
              ),
              Wrap(
                spacing: AppSpace.xs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  PaperButton(
                    label: '撤销修改',
                    variant: PaperButtonVariant.secondary,
                    height: 32,
                    onPressed: canRevert
                        ? () => controller.revertConfigDraft()
                        : null,
                  ),
                  PaperButton(
                    label: '保存配置',
                    icon: PaperGlyph.save,
                    height: 32,
                    onPressed: canSave ? () => controller.saveConfig() : null,
                  ),
                ],
              ),
            ],
          ),
        if (controller.configRefreshing)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.xxs),
            child: Text(
              '正在重新读取配置…',
              style: text.dense.copyWith(color: colors.inkMuted),
            ),
          ),
        if (editFailure != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.xxs),
            child: Text(
              '无法修改：${editFailure.message}',
              style: text.dense.copyWith(color: colors.danger),
            ),
          ),
        if (writeFailure != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.xxs),
            child: Text(
              controller.configDirty
                  ? '保存失败：${writeFailure.message}；'
                        '你的修改仍保留在页面上，尚未保存。'
                  : writeFailure.message,
              style: text.dense.copyWith(color: colors.danger),
            ),
          ),
      ],
    );
  }
}
