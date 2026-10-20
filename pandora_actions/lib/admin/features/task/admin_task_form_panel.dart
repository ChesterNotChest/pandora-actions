import 'dart:async';

import 'package:flutter/material.dart';
import 'package:pandora_actions/core/task/task_text_limits.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import 'admin_task_widgets.dart';
import 'task_form_controller.dart';
import 'task_models.dart';

/// 完整任务表单（新建 / 一般编辑 / 变更重审 / 驳回重提共用）。
///
/// - 字段：名称（必填）、详情、开始时间、截止时间（不得早于开始时间）、关联人（多对多）；
/// - 表单模型没有状态字段：页面从不提交状态，因此**无法**用通用编辑绕过上级审核；
/// - 关键内容（名称、详情、起止时间）变更会明确说明将重新判定审核，并在提交前要求确认；
/// - 仅关联人变化按一般编辑保存：不重审、不改变状态，也不要求重审确认；
/// - 校验失败给出字段文字；提交失败保留已填内容并如实提示。
class AdminTaskFormPanel extends StatefulWidget {
  const AdminTaskFormPanel({
    super.key,
    required this.controller,
    required this.onCancel,
    required this.onSubmitted,
  });

  final AdminTaskFormController controller;
  final VoidCallback onCancel;
  final void Function(TaskMutationResult result) onSubmitted;

  @override
  State<AdminTaskFormPanel> createState() => _AdminTaskFormPanelState();
}

class _AdminTaskFormPanelState extends State<AdminTaskFormPanel> {
  late final TextEditingController _name;
  late final TextEditingController _detail;
  final TextEditingController _memberSearch = TextEditingController();

  /// 正在等待确认对话（此时按钮显示原因并停用，避免叠开第二个对话）。
  bool _confirming = false;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.controller.draft.name);
    _detail = TextEditingController(text: widget.controller.draft.detail);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(widget.controller.loadMembers());
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _detail.dispose();
    _memberSearch.dispose();
    super.dispose();
  }

  Future<void> _pickDate({required bool start}) async {
    final AdminTaskFormController controller = widget.controller;
    if (controller.isSubmitting) return;
    final TaskDraft draft = controller.draft;
    final DateTime current = start ? draft.startAt : draft.endAt;
    final DateTime? picked = await showPaperDatePicker(
      context: context,
      initialDate: AppDate.dateOnly(current),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      helpText: start ? '开始时间' : '截止时间',
    );
    // 等待期间可能已提交、切表单或失活；确认后才允许写 controller。
    if (!mounted ||
        controller.isSubmitting ||
        controller != widget.controller ||
        picked == null) {
      return;
    }
    // 界面只选日期；既有记录的隐藏时刻不应因选择同一天或改日期而被清零。
    final DateTime selected = applySelectedDate(current, picked);
    if (AppDate.isSameDay(current, selected)) return;
    if (start) {
      controller.setStartAt(selected);
    } else {
      controller.setEndAt(selected);
    }
  }

  /// 提交按钮此刻是否可用；不可用时给出可读原因（等待确认 / 提交中 / 无修改 / 无权限）。
  String? _submitBlockReason(AdminTaskFormController controller) {
    if (_confirming) return '正在等待确认…';
    if (controller.isSubmitting) return '正在提交…';
    return controller.blockedReason;
  }

  /// 提交入口保持**同步**：确认对话由本方法打开，不让按钮进入「提交中」状态。
  ///
  /// 若把对话框放进按钮等待的 Future 里，按钮会在等待用户确认期间一直显示进度，
  /// 页面就永远有帧在动（测试里 `pumpAndSettle` 也无法结束）。
  /// 等待确认与提交中各自有明确文字，且都不会重复触发同一动作。
  void _requestSubmit() {
    if (_confirming) return;
    unawaited(_submitFlow());
  }

  Future<void> _submitFlow() async {
    final AdminTaskFormController controller = widget.controller;
    if (controller.isSubmitting) return;
    if (controller.requiresConfirmation) {
      setState(() => _confirming = true);
      try {
        final bool confirmed = await showPaperConfirmDialog(
          context,
          title: controller.actionLabel,
          message: '确认提交本次修改？',
          confirmLabel: controller.actionLabel,
        );
        if (!confirmed || !mounted) return;
      } finally {
        _confirming = false;
        if (mounted) setState(() {});
      }
    }
    final bool success = await controller.submit();
    if (!mounted || !success) return;
    final TaskMutationResult? result = controller.result;
    if (result != null) widget.onSubmitted(result);
  }

  @override
  Widget build(BuildContext context) {
    final AppTextStyles text = AppTheme.text(context);
    final AdminTaskFormController controller = widget.controller;

    return ListenableBuilder(
      listenable: controller,
      builder: (BuildContext context, Widget? _) {
        final TaskDraft draft = controller.draft;
        return SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              PaperSectionTitle(
                controller.isCreate ? '新建任务' : '编辑任务',
                subtitle: controller.isCreate
                    ? null
                    : '创建者：${controller.task?.creatorName ?? ''}（${controller.task?.creatorPosition.label ?? ''}）',
              ),
              if (controller.blockedReason != null) ...<Widget>[
                const SizedBox(height: AppSpace.xs),
                AdminNotice.error(controller.blockedReason!),
              ],
              if (controller.failureMessage != null) ...<Widget>[
                const SizedBox(height: AppSpace.xs),
                AdminNotice.error(controller.failureMessage!),
              ],
              const SizedBox(height: AppSpace.sm),
              PaperTextField(
                key: const Key('admin-task-name'),
                label: '任务名称（必填）',
                hintText: '例如：完成季度复盘',
                controller: _name,
                counterText: TaskTextLimits.nameCounter(draft.name),
                errorText:
                    controller.errorOfName ??
                    TaskTextLimits.nameOverflowError(draft.name),
                onChanged: controller.setName,
              ),
              const SizedBox(height: AppSpace.formRow),
              PaperTextField(
                key: const Key('admin-task-detail'),
                label: '任务详情',
                hintText: '目标、范围、交付物等',
                controller: _detail,
                maxLines: 5,
                minLines: 3,
                counterText: TaskTextLimits.detailCounter(draft.detail),
                errorText:
                    controller.errors[TaskFormField.detail] ??
                    TaskTextLimits.detailOverflowError(draft.detail),
                onChanged: controller.setDetail,
              ),
              const SizedBox(height: AppSpace.formRow),
              Row(
                children: <Widget>[
                  Expanded(
                    child: AdminActionButton(
                      label: '开始时间：${AppDate.day(draft.startAt)}',
                      icon: PaperGlyph.calendar,
                      onPressed: controller.isSubmitting
                          ? null
                          : () {
                              unawaited(_pickDate(start: true));
                            },
                      disabledReason: controller.isSubmitting ? '正在提交…' : null,
                      semanticHint: '选择开始时间',
                    ),
                  ),
                  const SizedBox(width: AppSpace.sm),
                  Expanded(
                    child: AdminActionButton(
                      label: '截止时间：${AppDate.day(draft.endAt)}',
                      icon: PaperGlyph.calendar,
                      onPressed: controller.isSubmitting
                          ? null
                          : () {
                              unawaited(_pickDate(start: false));
                            },
                      disabledReason: controller.isSubmitting ? '正在提交…' : null,
                      semanticHint: '选择截止时间',
                    ),
                  ),
                ],
              ),
              if (controller.errorOfEndAt != null)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpace.xxs),
                  child: Text(
                    controller.errorOfEndAt!,
                    style: text.dense.copyWith(
                      color: AppTheme.colors(context).danger,
                    ),
                  ),
                ),
              const SizedBox(height: AppSpace.md),
              PaperSectionTitle(
                '关联人',
                trailing: Text(
                  '已选 ${draft.relatedUserIds.length} 人',
                  style: text.dense,
                ),
              ),
              if (controller.membersError != null) ...<Widget>[
                AdminNotice.error('关联人暂时无法读取：${controller.membersError}'),
                const SizedBox(height: AppSpace.xs),
                AdminActionButton(
                  label: '重新读取可选成员',
                  icon: PaperGlyph.refreshHint,
                  onPressed: () {
                    unawaited(controller.loadMembers());
                  },
                ),
                const SizedBox(height: AppSpace.xs),
              ],
              if (controller.membersLoading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: AppSpace.xs),
                  child: LinearProgressIndicator(minHeight: AppSpace.xxs),
                ),
              if (controller.members.isNotEmpty) ...<Widget>[
                PaperTextField(
                  label: '搜索成员',
                  hintText: '姓名或标识',
                  controller: _memberSearch,
                  onChanged: controller.setMemberKeyword,
                ),
                const SizedBox(height: AppSpace.xs),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 220),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: AppTheme.colors(context).surface,
                      borderRadius: AppRadius.fieldBorder,
                      border: Border.all(
                        color: AppTheme.colors(context).hairline,
                        width: AppStroke.hair,
                      ),
                    ),
                    child: ListView(
                      shrinkWrap: true,
                      padding: const EdgeInsets.all(AppSpace.xs),
                      children: <Widget>[
                        for (final TaskAssignee member
                            in controller.visibleMembers)
                          PaperCheckboxField(
                            value: controller.isRelated(member.userId),
                            label: '${member.name}（${member.position.label}）',
                            onChanged: (bool? _) =>
                                controller.toggleRelatedUser(member.userId),
                          ),
                        if (controller.visibleMembers.isEmpty)
                          Padding(
                            padding: const EdgeInsets.all(AppSpace.xs),
                            child: Text('没有匹配的成员', style: text.dense),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
              if (controller.errorOfRelatedUsers != null)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpace.xxs),
                  child: Text(
                    controller.errorOfRelatedUsers!,
                    style: text.dense.copyWith(
                      color: AppTheme.colors(context).danger,
                    ),
                  ),
                ),
              const SizedBox(height: AppSpace.md),
              Wrap(
                spacing: AppSpace.xs,
                runSpacing: AppSpace.xs,
                children: <Widget>[
                  AdminActionButton(
                    label: controller.isSubmitting
                        ? '提交中…'
                        : controller.actionLabel,
                    icon: controller.isCreate
                        ? PaperGlyph.plus
                        : PaperGlyph.save,
                    onPressed: _requestSubmit,
                    disabledReason: _submitBlockReason(controller),
                    semanticHint: controller.isCreate ? '创建任务' : '提交本次修改',
                  ),
                  AdminActionButton(
                    label: '取消',
                    onPressed: widget.onCancel,
                    semanticHint: '放弃本次编辑',
                  ),
                ],
              ),
              const SizedBox(height: AppSpace.sm),
            ],
          ),
        );
      },
    );
  }
}
