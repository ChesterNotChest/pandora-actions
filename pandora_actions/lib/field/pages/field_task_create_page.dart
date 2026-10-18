import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/ui/paper_ui.dart';
import '../features/task_detail/task_detail_assignee_picker.dart';
import '../features/task_detail/task_detail_models.dart';
import '../features/task_detail/task_detail_repository.dart';
import '../features/task_detail/task_detail_resubmit_form.dart'
    show TaskPersonChip;

/// 新建任务页（`/task/new`）。
///
/// 创建者与初始状态由服务端按当前凭据和审核策略决定；页面只提交名称、详情、
/// 起止时间与关联人。请求体使用生成 DTO（在 API 适配器内），本页不接触
/// HTTP/OpenAPI。失败保留输入并显示领域失败，不伪造成已创建。
class FieldTaskCreatePage extends StatefulWidget {
  const FieldTaskCreatePage({
    super.key,
    required this.repository,
    required this.assigneeDirectory,
    this.onCreated,
    this.onBack,
    this.initialDate,
  });

  final TaskDetailRepository repository;
  final TaskAssigneeDirectory assigneeDirectory;
  final ValueChanged<TaskDetailView>? onCreated;
  final VoidCallback? onBack;
  final DateTime? initialDate;

  @override
  State<FieldTaskCreatePage> createState() => _FieldTaskCreatePageState();
}

class _FieldTaskCreatePageState extends State<FieldTaskCreatePage> {
  late final TextEditingController _name = TextEditingController();
  late final TextEditingController _detail = TextEditingController();
  late final TextEditingController _startAt;
  late final TextEditingController _deadline;
  final List<TaskPerson> _assignees = <TaskPerson>[];
  Map<TaskDraftField, String> _errors = const <TaskDraftField, String>{};
  String? _failureMessage;
  bool _submitting = false;

  DateTime get _today {
    final DateTime? injected = widget.initialDate;
    if (injected != null) {
      return DateTime(injected.year, injected.month, injected.day);
    }
    // 默认日期也按业务东八区取，不依赖设备时区。
    final DateTime shifted = DateTime.now().toUtc().add(
      const Duration(hours: 8),
    );
    return DateTime(shifted.year, shifted.month, shifted.day);
  }

  @override
  void initState() {
    super.initState();
    final String today = TaskDetailDraft.formatDate(_today);
    _startAt = TextEditingController(text: today);
    _deadline = TextEditingController(text: today);
  }

  @override
  void dispose() {
    _name.dispose();
    _detail.dispose();
    _startAt.dispose();
    _deadline.dispose();
    super.dispose();
  }

  void _back() {
    final VoidCallback? onBack = widget.onBack;
    if (onBack != null) {
      onBack();
      return;
    }
    Navigator.of(context).maybePop();
  }

  Future<void> _pickAssignees() async {
    final List<TaskPerson>? picked = await showTaskAssigneePicker(
      context,
      directory: widget.assigneeDirectory,
      selected: _assignees,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _assignees
        ..clear()
        ..addAll(picked);
      _errors = Map<TaskDraftField, String>.of(_errors)
        ..remove(TaskDraftField.assignees);
    });
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final DateTime? startAt = TaskDetailDraft.parseDate(_startAt.text);
    final DateTime? deadline = TaskDetailDraft.parseDate(_deadline.text);
    final Map<TaskDraftField, String> errors = <TaskDraftField, String>{
      if (_name.text.trim().isEmpty) TaskDraftField.name: '请填写任务名称',
      if (startAt == null) TaskDraftField.startAt: '日期格式应为 YYYY.MM.DD',
      if (deadline == null) TaskDraftField.deadline: '日期格式应为 YYYY.MM.DD',
    };
    if (startAt != null && deadline != null && deadline.isBefore(startAt)) {
      errors[TaskDraftField.deadline] = '截止时间不能早于开始时间';
    }
    if (errors.isNotEmpty) {
      setState(() {
        _errors = errors;
        _failureMessage = null;
      });
      return;
    }
    setState(() {
      _errors = const <TaskDraftField, String>{};
      _failureMessage = null;
      _submitting = true;
    });
    try {
      final TaskDetailView view = await widget.repository.createTask(
        TaskDetailDraft(
          name: _name.text,
          detail: _detail.text,
          startAt: startAt!,
          deadline: deadline!,
          assignees: List<TaskPerson>.unmodifiable(_assignees),
        ),
      );
      if (!mounted) return;
      final ValueChanged<TaskDetailView>? onCreated = widget.onCreated;
      if (onCreated != null) {
        onCreated(view);
      }
    } on TaskDetailFailure catch (failure) {
      if (!mounted) return;
      setState(() {
        _failureMessage = failure.userMessage;
        _errors = failure.fieldErrors;
        _submitting = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _failureMessage = '创建失败，请重试。';
        _submitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppTextStyles text = AppTheme.text(context);
    return FieldPageFrame(
      header: PageHeader(showBack: true, onBack: _back),
      onVisibilityChanged: (_) {},
      child: ListView(
        padding: const EdgeInsets.all(AppSpace.fieldPage),
        children: <Widget>[
          const PaperSectionTitle('新建任务'),
          Text('创建成功后是否进入待审核由服务端按审核起始层判定；创建成功不等于审核通过。', style: text.dense),
          const SizedBox(height: AppSpace.md),
          PaperCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                PaperTextField(
                  key: const Key('task-create-name'),
                  label: '任务名称',
                  controller: _name,
                  enabled: !_submitting,
                  errorText: _errors[TaskDraftField.name],
                  onChanged: (_) => setState(() {
                    _errors = Map<TaskDraftField, String>.of(_errors)
                      ..remove(TaskDraftField.name);
                    _failureMessage = null;
                  }),
                ),
                const SizedBox(height: AppSpace.formRow),
                PaperTextField(
                  key: const Key('task-create-detail'),
                  label: '详情',
                  controller: _detail,
                  enabled: !_submitting,
                  minLines: 3,
                  maxLines: 8,
                  errorText: _errors[TaskDraftField.detail],
                ),
                const SizedBox(height: AppSpace.formRow),
                PaperTextField(
                  key: const Key('task-create-start'),
                  label: '开始时间',
                  controller: _startAt,
                  enabled: !_submitting,
                  hintText: 'YYYY.MM.DD',
                  errorText: _errors[TaskDraftField.startAt],
                ),
                const SizedBox(height: AppSpace.formRow),
                PaperTextField(
                  key: const Key('task-create-deadline'),
                  label: '截止时间',
                  controller: _deadline,
                  enabled: !_submitting,
                  hintText: 'YYYY.MM.DD',
                  errorText: _errors[TaskDraftField.deadline],
                ),
                const SizedBox(height: AppSpace.md),
                Text('关联人', style: text.nav),
                const SizedBox(height: AppSpace.xs),
                if (_assignees.isEmpty)
                  Text('暂无关联人', style: text.dense)
                else
                  Wrap(
                    spacing: AppSpace.xs,
                    runSpacing: AppSpace.xs,
                    children: <Widget>[
                      for (final TaskPerson person in _assignees)
                        TaskPersonChip(
                          person: person,
                          enabled: !_submitting,
                          onRemove: () => setState(() {
                            _assignees.removeWhere(
                              (TaskPerson item) => item.id == person.id,
                            );
                          }),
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
                    onPressed: _submitting ? null : _pickAssignees,
                  ),
                ),
                const SizedBox(height: AppSpace.md),
                if (_failureMessage != null) ...<Widget>[
                  Text(
                    _failureMessage!,
                    key: const Key('task-create-error'),
                    style: text.body.copyWith(
                      color: AppTheme.colors(context).danger,
                    ),
                  ),
                  const SizedBox(height: AppSpace.sm),
                ],
                Row(
                  children: <Widget>[
                    Expanded(
                      child: PaperButton(
                        label: '取消',
                        variant: PaperButtonVariant.secondary,
                        onPressed: _submitting ? null : _back,
                      ),
                    ),
                    const SizedBox(width: AppSpace.xs),
                    Expanded(
                      child: PaperButton(
                        key: const Key('task-create-submit'),
                        label: _submitting ? '正在创建…' : '创建任务',
                        icon: PaperGlyph.save,
                        onPressed: _submitting ? null : _submit,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
