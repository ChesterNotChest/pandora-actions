import 'dart:async';

import 'package:flutter/material.dart';

import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import 'task_detail_assignee_picker.dart';
import 'task_detail_controller.dart';
import 'task_detail_models.dart';
import 'task_detail_repository.dart';

/// 「修改并重新提交」表单（已驳回任务的创建者）。
///
/// 只编辑名称、详情、起止时间与关联人：**没有状态字段**，也没有任何「设为进行中」
/// 之类的入口 —— 提交后是否再次进入待审核由服务端按提交时的职位与审核起始层判定，
/// 一般编辑不冒充审核。
class TaskDetailResubmitForm extends StatefulWidget {
  const TaskDetailResubmitForm({
    super.key,
    required this.controller,
    required this.directory,
  });

  final TaskDetailController controller;

  /// 关联人候选读取端口（未接入时显式失败，不显示成「没有可选人员」）。
  final TaskAssigneeDirectory directory;

  @override
  State<TaskDetailResubmitForm> createState() => TaskDetailResubmitFormState();
}

class TaskDetailResubmitFormState extends State<TaskDetailResubmitForm> {
  late TextEditingController _name;
  late TextEditingController _detail;
  late TextEditingController _startAt;
  late TextEditingController _deadline;

  /// 本地可判定的字段错误（例如日期格式），与服务端字段错误合并呈现。
  Map<TaskDraftField, String> _localErrors = const <TaskDraftField, String>{};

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
    _startAt = TextEditingController(
      text: TaskDetailDraft.formatDate(draft.startAt),
    );
    _deadline = TextEditingController(
      text: TaskDetailDraft.formatDate(draft.deadline),
    );
    _localErrors = const <TaskDraftField, String>{};
  }

  static final DateTime _fallbackDate = DateTime(2000);

  void _disposeControllers() {
    _name.dispose();
    _detail.dispose();
    _startAt.dispose();
    _deadline.dispose();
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

  /// 输入即写回草稿：刷新、返回确认都以草稿内容为准（不静默丢弃）。
  void _onDateChanged(TaskDraftField field, String value) {
    final DateTime? parsed = TaskDetailDraft.parseDate(value);
    if (parsed == null) return; // 非法输入保留到提交时给出格式错误文字
    if (field == TaskDraftField.startAt) {
      widget.controller.updateDraft(startAt: parsed);
    } else {
      widget.controller.updateDraft(deadline: parsed);
    }
    if (_localErrors.containsKey(field)) {
      setState(() {
        _localErrors = Map<TaskDraftField, String>.of(_localErrors)
          ..remove(field);
      });
    }
  }

  Future<void> _submit() async {
    final TaskDetailController controller = widget.controller;

    final DateTime? startAt = TaskDetailDraft.parseDate(_startAt.text);
    final DateTime? deadline = TaskDetailDraft.parseDate(_deadline.text);

    if (startAt == null || deadline == null) {
      setState(() {
        _localErrors = <TaskDraftField, String>{
          if (startAt == null)
            TaskDraftField.startAt: '日期格式应为 YYYY.MM.DD，例：2026.09.01',
          if (deadline == null)
            TaskDraftField.deadline: '日期格式应为 YYYY.MM.DD，例：2026.09.01',
        };
      });
      return; // 格式不合法：不发请求
    }

    setState(() => _localErrors = const <TaskDraftField, String>{});
    controller.updateDraft(
      name: _name.text,
      detail: _detail.text,
      startAt: startAt,
      deadline: deadline,
    );

    final bool ok = await controller.submitResubmission();
    if (!mounted || !ok) return;

    final TaskDetailView? view = controller.view;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          view == null ? '已提交，任务状态以服务端判定为准。' : '已提交，当前状态：${view.status.label}。',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final TaskDetailController controller = widget.controller;
    final TaskDetailDraft? draft = controller.draft;
    if (draft == null) return const SizedBox.shrink();

    final AppTextStyles text = AppTheme.text(context);
    final AppColors colors = AppTheme.colors(context);
    final Map<TaskDraftField, String> errors = <TaskDraftField, String>{
      ...controller.draftErrors,
      ..._localErrors,
    };
    final bool busy = controller.isSubmitting;
    final bool resubmit = controller.view?.status == TaskStatus.rejected;

    return PaperCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          PaperSectionTitle(resubmit ? '修改并重新提交' : '编辑任务'),
          Text(
            resubmit
                ? '提交后是否再次进入待审核，由提交时的职位与审核起始层决定。'
                : '编辑不会直接改写任务状态；已通过任务的内容变更由服务端重新判定是否送审。',
            style: text.dense,
          ),
          const SizedBox(height: AppSpace.sm),
          PaperTextField(
            label: '任务名称',
            controller: _name,
            enabled: !busy,
            errorText: errors[TaskDraftField.name],
            textInputAction: TextInputAction.next,
            onChanged: (String value) => controller.updateDraft(name: value),
          ),
          const SizedBox(height: AppSpace.formRow),
          PaperTextField(
            label: '详情',
            controller: _detail,
            enabled: !busy,
            maxLines: 6,
            minLines: 3,
            errorText: errors[TaskDraftField.detail],
            onChanged: (String value) => controller.updateDraft(detail: value),
          ),
          const SizedBox(height: AppSpace.formRow),
          PaperTextField(
            label: '开始时间',
            controller: _startAt,
            enabled: !busy,
            hintText: 'YYYY.MM.DD',
            helperText: '例：2026.09.01',
            errorText: errors[TaskDraftField.startAt],
            onChanged: (String value) =>
                _onDateChanged(TaskDraftField.startAt, value),
          ),
          const SizedBox(height: AppSpace.formRow),
          PaperTextField(
            label: '截止时间',
            controller: _deadline,
            enabled: !busy,
            hintText: 'YYYY.MM.DD',
            helperText: '例：2026.09.15',
            errorText: errors[TaskDraftField.deadline],
            onChanged: (String value) =>
                _onDateChanged(TaskDraftField.deadline, value),
          ),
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
