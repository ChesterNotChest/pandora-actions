import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/task/task_text_limits.dart';
import '../../core/theme/app_theme.dart';
import '../../core/time/business_time.dart';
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
    this.businessTime,
  });

  final TaskDetailRepository repository;
  final TaskAssigneeDirectory assigneeDirectory;
  final ValueChanged<TaskDetailView>? onCreated;
  final VoidCallback? onBack;
  final DateTime? initialDate;

  /// 业务时区；省略时读取构建配置 `PANDORA_TIME_ZONE`。
  final BusinessTime? businessTime;

  @override
  State<FieldTaskCreatePage> createState() => _FieldTaskCreatePageState();
}

class _FieldTaskCreatePageState extends State<FieldTaskCreatePage> {
  late final TextEditingController _name = TextEditingController();
  late final TextEditingController _detail = TextEditingController();
  late DateTime _startAt;
  late DateTime _deadline;
  final List<TaskPerson> _assignees = <TaskPerson>[];
  Map<TaskDraftField, String> _errors = const <TaskDraftField, String>{};
  String? _failureMessage;
  bool _submitting = false;

  DateTime get _today {
    final DateTime? injected = widget.initialDate;
    if (injected != null) {
      return AppDate.dateOnly(injected);
    }
    // 默认日期按构建配置的业务时区取，不依赖设备时区。
    final BusinessTime time =
        widget.businessTime ?? BusinessTime.fromEnvironment();
    return time.today();
  }

  @override
  void initState() {
    super.initState();
    _startAt = _today;
    _deadline = _today;
  }

  @override
  void dispose() {
    _name.dispose();
    _detail.dispose();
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
    // 日期由选择器保证存在；仍走同一份领域校验（名称必填、截止不得早于开始），
    // 不从选择器路径绕过业务约束。
    final TaskDetailDraft draft = TaskDetailDraft(
      name: _name.text,
      detail: _detail.text,
      startAt: _startAt,
      deadline: _deadline,
      assignees: List<TaskPerson>.unmodifiable(_assignees),
    );
    final Map<TaskDraftField, String> errors = draft.validate();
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
      final TaskDetailView view = await widget.repository.createTask(draft);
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

  void _selectDate({required bool start, required DateTime date}) {
    setState(() {
      if (start) {
        _startAt = date;
      } else {
        _deadline = date;
      }
      _errors = Map<TaskDraftField, String>.of(_errors)
        ..remove(start ? TaskDraftField.startAt : TaskDraftField.deadline);
      _failureMessage = null;
    });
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
                  counterText: TaskTextLimits.nameCounter(_name.text),
                  errorText:
                      _errors[TaskDraftField.name] ??
                      TaskTextLimits.nameOverflowError(_name.text),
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
                  counterText: TaskTextLimits.detailCounter(_detail.text),
                  errorText:
                      _errors[TaskDraftField.detail] ??
                      TaskTextLimits.detailOverflowError(_detail.text),
                  onChanged: (_) => setState(() {
                    _errors = Map<TaskDraftField, String>.of(_errors)
                      ..remove(TaskDraftField.detail);
                    _failureMessage = null;
                  }),
                ),
                const SizedBox(height: AppSpace.formRow),
                PaperDateField(
                  key: const Key('task-create-start'),
                  label: '开始时间',
                  date: _startAt,
                  enabled: !_submitting,
                  errorText: _errors[TaskDraftField.startAt],
                  onChanged: (DateTime date) =>
                      _selectDate(start: true, date: date),
                ),
                const SizedBox(height: AppSpace.formRow),
                PaperDateField(
                  key: const Key('task-create-deadline'),
                  label: '截止时间',
                  date: _deadline,
                  enabled: !_submitting,
                  errorText: _errors[TaskDraftField.deadline],
                  onChanged: (DateTime date) =>
                      _selectDate(start: false, date: date),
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
