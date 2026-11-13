import 'package:pandora_actions/core/people_lookup/people_lookup_repository.dart';

import 'dart:async';

import 'package:flutter/material.dart';

import 'package:pandora_actions/core/task/task_text_limits.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import 'task_detail_assignee_picker.dart';
import 'task_detail_controller.dart';
import 'task_detail_models.dart';

/// 任务编辑表单（一般编辑与已驳回任务的「修改并重新提交」共用）。
///
/// 只编辑名称、详情、起止时间与关联人：**没有状态字段**，也没有任何「设为进行中」
/// 之类的入口 —— 提交后是否再次进入待审核由服务端按提交时创建者的当前职位判定，
/// 一般编辑不冒充审核。已驳回任务只有关键内容变化才重新提交；仅改关联人按
/// 一般编辑保存，任务状态保持不变。
class TaskDetailResubmitForm extends StatefulWidget {
  const TaskDetailResubmitForm({
    super.key,
    required this.controller,
    required this.directory,
  });

  final TaskDetailController controller;

  /// 关联人候选读取端口（未接入时显式失败，不显示成「没有可选人员」）。
  final PeopleLookupRepository directory;

  @override
  State<TaskDetailResubmitForm> createState() => TaskDetailResubmitFormState();
}

class TaskDetailResubmitFormState extends State<TaskDetailResubmitForm> {
  late TextEditingController _name;
  late TextEditingController _detail;

  @override
  void initState() {
    super.initState();
    _bind();
  }

  @override
  void didUpdateWidget(TaskDetailResubmitForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      _disposeControllers();
      _bind();
    }
  }

  @override
  void dispose() {
    _disposeControllers();
    super.dispose();
  }

  void _bind() {
    // 表单只在存在草稿时构建；这里的兜底值只为防御性地避免空引用。
    final TaskDetailDraft draft =
        widget.controller.draft ??
        TaskDetailDraft(
          name: '',
          detail: '',
          startAt: _fallbackDate,
          deadline: _fallbackDate,
          assignees: const <TaskPerson>[],
        );
    _name = TextEditingController(text: draft.name);
    _detail = TextEditingController(text: draft.detail);
  }

  static final DateTime _fallbackDate = DateTime(2000);

  void _disposeControllers() {
    _name.dispose();
    _detail.dispose();
  }

  /// 打开关联人浮层。
  ///
  /// **不要把等待浮层的 Future 交给按钮**：`PaperButton` 会在 Future 未完成期间
  /// 一直显示「提交中」，而这里只是在等用户选择 —— 那会让按钮在浮层打开时就变成
  /// 正在提交（并留下永不结束的进度动画）。
  void _pickAssignees() {
    unawaited(_pickAssigneesAndApply());
  }

  Future<void> _pickAssigneesAndApply() async {
    final TaskDetailController controller = widget.controller;
    final TaskDetailDraft? draft = controller.draft;
    if (draft == null) return;
    final List<TaskPerson>? picked = await showTaskAssigneePicker(
      context,
      directory: widget.directory,
      selected: draft.assignees,
    );
    if (picked == null || !mounted) return; // 取消：不改动草稿
    controller.updateDraft(assignees: List<TaskPerson>.unmodifiable(picked));
  }

  /// 确认选择即写回草稿：刷新、返回确认都以草稿内容为准（不静默丢弃）。
  /// 取消时选择器不会回调，草稿保持原值。
  void _selectDate({required bool start, required DateTime date}) {
    final TaskDetailController controller = widget.controller;
    if (start) {
      controller.updateDraft(startAt: date);
    } else {
      controller.updateDraft(deadline: date);
    }
  }

  Future<void> _submit() async {
    final TaskDetailController controller = widget.controller;
    controller.updateDraft(name: _name.text, detail: _detail.text);
    // 在提交前记录本次动作：成功后草稿会被清空，届时无法再判定是重提还是
    // 只保存了关联人。
    final bool assigneeOnly = controller.hasOnlyAssigneeChanges;

    // 日期已由选择器保证存在；名称与起止顺序仍由 controller 的领域校验判定，
    // 不因换了输入控件而绕过原本的本地校验。
    final bool ok = await controller.submitResubmission();
    if (!mounted || !ok) return;

    final TaskDetailView? view = controller.view;
    final String message;
    if (assigneeOnly) {
      // 关联人也算编辑：服务端可能已把进行中的任务送回待审核，不能只说「已保存」。
      message = view == null ? '已保存关联人。' : '已保存关联人，当前状态：${view.status.label}。';
    } else {
      message = view == null ? '已提交。' : '已提交，当前状态：${view.status.label}。';
    }
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final TaskDetailController controller = widget.controller;
    final TaskDetailDraft? draft = controller.draft;
    if (draft == null) return const SizedBox.shrink();

    final AppTextStyles text = AppTheme.text(context);
    final AppColors colors = AppTheme.colors(context);
    final Map<TaskDraftField, String> errors = controller.draftErrors;
    final bool busy = controller.isSubmitting;
    // 只有关键内容变化才重提；仅改关联人时标题如实呈现为一般编辑。
    final bool resubmit = controller.willResubmitOnSubmit;

    return PaperCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          PaperSectionTitle(resubmit ? '修改并重新提交' : '编辑任务'),
          const SizedBox(height: AppSpace.sm),
          PaperTextField(
            key: const Key('task-resubmit-name'),
            label: '任务名称',
            controller: _name,
            enabled: !busy,
            counterText: TaskTextLimits.nameCounter(_name.text),
            errorText:
                errors[TaskDraftField.name] ??
                TaskTextLimits.nameOverflowError(_name.text),
            textInputAction: TextInputAction.next,
            onChanged: (String value) => controller.updateDraft(name: value),
          ),
          const SizedBox(height: AppSpace.formRow),
          PaperTextField(
            key: const Key('task-resubmit-detail'),
            label: '详情',
            controller: _detail,
            enabled: !busy,
            maxLines: 6,
            minLines: 3,
            counterText: TaskTextLimits.detailCounter(_detail.text),
            errorText:
                errors[TaskDraftField.detail] ??
                TaskTextLimits.detailOverflowError(_detail.text),
            onChanged: (String value) => controller.updateDraft(detail: value),
          ),
          const SizedBox(height: AppSpace.formRow),
          // 编辑与重提不提供「全天」开关（只在创建页可选），但全天任务必须
          // 复用日期入口并保留标记：标记随草稿原值一起提交。
          if (draft.allDay) ...<Widget>[
            PaperDateField(
              key: const Key('task-resubmit-start'),
              label: '开始日期',
              date: draft.startAt,
              enabled: !busy,
              errorText: errors[TaskDraftField.startAt],
              onChanged: (DateTime date) =>
                  _selectDate(start: true, date: date),
            ),
            const SizedBox(height: AppSpace.formRow),
            PaperDateField(
              key: const Key('task-resubmit-deadline'),
              label: '截止日期',
              date: draft.deadline,
              enabled: !busy,
              errorText: errors[TaskDraftField.deadline],
              onChanged: (DateTime date) =>
                  _selectDate(start: false, date: date),
            ),
          ] else ...<Widget>[
            PaperDateTimeField(
              key: const Key('task-resubmit-start'),
              label: '开始日期与时间',
              dateTime: draft.startAt,
              enabled: !busy,
              errorText: errors[TaskDraftField.startAt],
              onChanged: (DateTime date) =>
                  _selectDate(start: true, date: date),
            ),
            const SizedBox(height: AppSpace.formRow),
            PaperDateTimeField(
              key: const Key('task-resubmit-deadline'),
              label: '截止日期与时间',
              dateTime: draft.deadline,
              enabled: !busy,
              errorText: errors[TaskDraftField.deadline],
              onChanged: (DateTime date) =>
                  _selectDate(start: false, date: date),
            ),
          ],
          const SizedBox(height: AppSpace.md),
          Text('关联人', style: text.nav),
          const SizedBox(height: AppSpace.xs),
          if (draft.assignees.isEmpty)
            Text('暂无关联人', style: text.dense)
          else
            Wrap(
              spacing: AppSpace.xs,
              runSpacing: AppSpace.xs,
              children: <Widget>[
                for (final TaskPerson person in draft.assignees)
                  TaskPersonChip(
                    person: person,
                    enabled: !busy,
                    onRemove: () => controller.removeAssignee(person.id),
                  ),
              ],
            ),
          const SizedBox(height: AppSpace.xs),
          Align(
            alignment: Alignment.centerLeft,
            child: PaperButton(
              label: '添加关联人',
              variant: PaperButtonVariant.secondary,
              icon: PaperGlyph.plus,
              onPressed: busy ? null : _pickAssignees,
              semanticHint: '从可关联人员中选择',
            ),
          ),
          const SizedBox(height: AppSpace.md),
          Row(
            children: <Widget>[
              Expanded(
                child: PaperButton(
                  label: '取消',
                  variant: PaperButtonVariant.secondary,
                  onPressed: busy ? null : controller.cancelEdit,
                ),
              ),
              const SizedBox(width: AppSpace.xs),
              Expanded(
                child: PaperButton(
                  label: '提交',
                  icon: PaperGlyph.save,
                  onPressed: busy ? null : _submit,
                ),
              ),
            ],
          ),
          if (errors.isNotEmpty) ...<Widget>[
            const SizedBox(height: AppSpace.xs),
            Text(
              '请先修正标出的字段。',
              style: text.dense.copyWith(color: colors.danger),
            ),
          ],
        ],
      ),
    );
  }
}

/// 关联人条目：姓名 + 可选移除。
///
/// 只显示姓名：任务详情不呈现职称等本页范围外的字段。[onRemove] 为 `null` 时是
/// 只读条目（详情展示），非空时用于编辑草稿。移除后可用「添加关联人」浮层补回。
class TaskPersonChip extends StatelessWidget {
  const TaskPersonChip({
    super.key,
    required this.person,
    this.onRemove,
    this.enabled = true,
  });

  final TaskPerson person;
  final VoidCallback? onRemove;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);

    return Container(
      padding: EdgeInsets.only(
        left: AppSpace.sm,
        right: onRemove == null ? AppSpace.sm : AppSpace.xxs,
      ),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadius.pillOf(48),
        border: Border.all(color: colors.hairline, width: AppStroke.hair),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const PaperIcon(PaperGlyph.person, size: AppIconSize.action),
          const SizedBox(width: AppSpace.iconText),
          Flexible(
            child: OverflowText(
              person.name,
              style: text.nav,
              semanticsLabel: '关联人 ${person.name}',
            ),
          ),
          if (onRemove != null)
            PaperIconButton(
              glyph: PaperGlyph.close,
              semanticLabel: '移除关联人 ${person.name}',
              label: '移除',
              tooltip: '移除 ${person.name}',
              hitSize: AppIconSize.headerHit,
              enabled: enabled,
              onPressed: onRemove,
            ),
        ],
      ),
    );
  }
}
