import 'package:pandora_actions/core/people_lookup/people_lookup_repository.dart';

import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/task/task_text_limits.dart';
import '../../core/theme/app_theme.dart';
import '../../core/time/business_time.dart';
import '../../core/ui/paper_ui.dart';
import '../features/annotations/annotation_repository.dart';
import '../features/annotations/initial_tag_selector.dart';
import '../features/customer/customer_models.dart';
import '../features/customer/customer_repository.dart';
import '../features/customer/customer_route_pages.dart';
import '../features/customer/widgets/task_customer_picker.dart';
import '../features/task_detail/task_detail_assignee_picker.dart';
import '../features/task_detail/task_detail_models.dart';
import '../features/task_detail/task_detail_repository.dart';
import '../features/task_detail/task_detail_resubmit_form.dart'
    show TaskPersonChip;
import '../navigation/field_page_dependencies.dart';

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
    this.tagRepository,
    this.customerRepository,
    this.onCreated,
    this.onBack,
    this.initialDate,
    this.initialCreationContext,
    this.businessTime,
    this.clock,
  });

  final TaskDetailRepository repository;
  final PeopleLookupRepository assigneeDirectory;

  /// 已有标签目录；省略时从页面依赖读取，独立测试可显式注入。
  final AnnotationRepository? tagRepository;

  /// 客户候选源；省略时读取 [CustomerRepositoryScope]。
  final CustomerRepository? customerRepository;

  final ValueChanged<TaskDetailView>? onCreated;
  final VoidCallback? onBack;

  /// 入口/路由门已读取的创建上下文；提供时不再重复读取。
  final TaskCreationContext? initialCreationContext;

  /// 固定业务墙钟起点（保留完整时分秒，不按设备时区重新解释）。
  ///
  /// 提供时优先于 [clock]，用于测试/预览；省略时按 [businessTime] 与 [clock]
  /// 计算当前业务墙钟。
  final DateTime? initialDate;

  /// 注入当前绝对时刻（测试/预览用）；省略时读取 `DateTime.now`。
  final DateTime Function()? clock;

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
  final List<TagLabel> _initialTags = <TagLabel>[];
  final List<CustomerView> _selectedCustomers = <CustomerView>[];
  Map<TaskDraftField, String> _errors = const <TaskDraftField, String>{};
  String? _failureMessage;
  bool _submitting = false;
  bool _contextLoading = false;
  TaskCreationContext? _creationContext;
  int? _departmentId;
  String? _contextError;
  int _contextEpoch = 0;

  Future<void> _loadCreationContext() async {
    final epoch = ++_contextEpoch;
    setState(() {
      _contextLoading = true;
      _contextError = null;
      _creationContext = null;
    });
    try {
      final repository = widget.repository;
      if (repository is! TaskCreationContextRepository) {
        throw TaskDetailFailure.unavailable;
      }
      final context = await (repository as TaskCreationContextRepository)
          .loadCreationContext();
      if (!mounted || epoch != _contextEpoch) {
        return;
      }
      setState(() {
        _creationContext = context;
        _departmentId = context.chooseDepartment ? null : context.departmentId;
        _contextError = null;
        _contextLoading = false;
      });
    } catch (_) {
      if (mounted && epoch == _contextEpoch) {
        setState(() {
          _contextError = '所属部门读取失败，请重试。';
          _contextLoading = false;
        });
      }
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  /// 生产路由的依赖包里已有共享标签目录；独立 Widget 测试可直接注入。
  AnnotationRepository? get _tagRepository =>
      widget.tagRepository ??
      FieldPageDependencies.of(context).dataSources?.annotationRepository;

  CustomerRepository? get _customerRepository =>
      widget.customerRepository ?? CustomerRepositoryScope.maybeOf(context);

  void _setSelectedCustomers(List<CustomerView> customers) {
    setState(() {
      _selectedCustomers
        ..clear()
        ..addAll(customers);
      _errors = Map<TaskDraftField, String>.of(_errors)
        ..remove(TaskDraftField.customers);
      _failureMessage = null;
    });
  }

  /// 是否全天任务：只切换入口控件与校验口径，不清零草稿中已有的时分。
  bool _allDay = false;

  /// 默认开始：业务当前时刻向上取整到下一个 30 分钟边界。
  ///
  /// 已落在边界上（秒/毫秒/微秒均为 0）则保持原值。返回值用 `DateTime.utc`
  /// 承载业务墙钟组件，绝不把设备本地时区带进草稿。
  DateTime get _defaultStart {
    final DateTime? injected = widget.initialDate;
    final DateTime nowWall;
    if (injected != null) {
      nowWall = DateTime.utc(
        injected.year,
        injected.month,
        injected.day,
        injected.hour,
        injected.minute,
        injected.second,
        injected.millisecond,
        injected.microsecond,
      );
    } else {
      final BusinessTime businessTime =
          widget.businessTime ?? BusinessTime.fromEnvironment();
      nowWall = businessTime.nowWall(widget.clock);
    }
    final DateTime minute = DateTime.utc(
      nowWall.year,
      nowWall.month,
      nowWall.day,
      nowWall.hour,
      nowWall.minute,
    );
    final bool onBoundary =
        nowWall.minute % 30 == 0 &&
        nowWall.second == 0 &&
        nowWall.millisecond == 0 &&
        nowWall.microsecond == 0;
    if (onBoundary) return minute;
    final int minutesToAdd = 30 - nowWall.minute % 30;
    return DateTime.utc(
      minute.year,
      minute.month,
      minute.day,
      minute.hour,
      minute.minute + minutesToAdd,
    );
  }

  @override
  void initState() {
    super.initState();
    _startAt = _defaultStart;
    _deadline = _startAt.add(const Duration(hours: 1));
    final TaskCreationContext? initial = widget.initialCreationContext;
    if (initial != null) {
      _creationContext = initial;
      _departmentId = initial.chooseDepartment ? null : initial.departmentId;
      return;
    }
    _loadCreationContext();
  }

  @override
  void didUpdateWidget(covariant FieldTaskCreatePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.repository, widget.repository) ||
        !identical(
          oldWidget.initialCreationContext,
          widget.initialCreationContext,
        )) {
      final TaskCreationContext? initial = widget.initialCreationContext;
      if (initial != null) {
        _creationContext = initial;
        _departmentId = initial.chooseDepartment ? null : initial.departmentId;
        _contextError = null;
        _contextLoading = false;
        return;
      }
      _creationContext = null;
      _departmentId = null;
      _contextError = null;
      _loadCreationContext();
    }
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

  void _setInitialTags(List<TagLabel> tags) {
    setState(() {
      _initialTags
        ..clear()
        ..addAll(tags);
      _errors = Map<TaskDraftField, String>.of(_errors)
        ..remove(TaskDraftField.initialTags);
      _failureMessage = null;
    });
  }

  Future<void> _submit() async {
    if (_submitting) return;
    if (_contextLoading) return;
    if (_contextError != null) {
      _showMessage('所属部门读取失败，请重试。');
      return;
    }
    final TaskCreationContext? context = _creationContext;
    if (context == null) {
      _showMessage('所属部门读取失败，请重试。');
      return;
    }
    if (_departmentId == null) {
      setState(() {
        _errors = {..._errors, TaskDraftField.department: '请选择所属部门'};
      });
      return;
    }
    // 日期由选择器保证存在；仍走同一份领域校验（名称必填、截止不得早于开始），
    // 不从选择器路径绕过业务约束。
    final TaskDetailDraft draft = TaskDetailDraft(
      departmentId: _departmentId,
      name: _name.text,
      detail: _detail.text,
      startAt: _startAt,
      deadline: _deadline,
      assignees: List<TaskPerson>.unmodifiable(_assignees),
      allDay: _allDay,
      initialTags: List<TagLabel>.unmodifiable(_initialTags),
      customerIds: _selectedCustomers
          .map((customer) => customer.id)
          .toList(growable: false),
    );
    final Map<TaskDraftField, String> errors = draft.validate(
      requireAssignees: true,
    );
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

  /// 切换全天：只改入口控件与校验口径，草稿中的时、分、秒原样保留。
  void _toggleAllDay(bool? value) {
    setState(() {
      _allDay = value ?? false;
      // 两种口径的错误文案不同，切换后清掉旧的起止错误，提交时重新校验。
      _errors = Map<TaskDraftField, String>.of(_errors)
        ..remove(TaskDraftField.startAt)
        ..remove(TaskDraftField.deadline);
      _failureMessage = null;
    });
  }

  /// 同一个日期时间弹窗确认后一次写回日期与时分；开始变化不自动改写截止。
  void _selectDateTime({required bool start, required DateTime dateTime}) {
    setState(() {
      if (start) {
        _startAt = dateTime;
      } else {
        _deadline = dateTime;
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
      artMotif: CheerfulMotif.checklist,
      header: PageHeader(showBack: true, onBack: _back),
      onVisibilityChanged: (_) {},
      child: ListView(
        padding: const EdgeInsets.all(AppSpace.fieldPage),
        children: <Widget>[
          const PaperSectionTitle('新建任务'),
          const SizedBox(height: AppSpace.md),
          CheerfulPanel(
            style: CheerfulPanelStyle.taskCreate,
            child: PaperCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  if (_contextLoading)
                    Text(
                      '正在读取所属部门……',
                      key: const Key('task-create-context-loading'),
                    )
                  else if (_contextError != null) ...[
                    Text(
                      _contextError!,
                      key: const Key('task-create-context-error'),
                    ),
                    TextButton(
                      onPressed: _loadCreationContext,
                      child: const Text('重新读取所属部门'),
                    ),
                  ] else if (_creationContext != null) ...[
                    if (_creationContext!.chooseDepartment)
                      DropdownButtonFormField<int>(
                        key: const Key('task-create-department'),
                        initialValue: _departmentId,
                        decoration: InputDecoration(
                          labelText: '所属部门',
                          errorText: _errors[TaskDraftField.department],
                        ),
                        items: [
                          for (final entry
                              in _creationContext!.departments.entries)
                            DropdownMenuItem(
                              value: entry.key,
                              child: Text(entry.value),
                            ),
                        ],
                        onChanged: _submitting
                            ? null
                            : (value) => setState(() {
                                _departmentId = value;
                                _errors = {..._errors}
                                  ..remove(TaskDraftField.department);
                              }),
                      )
                    else ...[
                      Text(
                        '所属部门：'
                        '${_departmentId == null ? '未分配' : _creationContext!.departments[_departmentId] ?? ''}',
                      ),
                      if (_errors[TaskDraftField.department] != null)
                        Text(
                          _errors[TaskDraftField.department]!,
                          key: const Key('task-create-department-error'),
                          style: text.body.copyWith(
                            color: AppTheme.colors(context).danger,
                          ),
                        ),
                    ],
                  ],
                  const SizedBox(height: AppSpace.formRow),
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
                  const SizedBox(height: AppSpace.sm),
                  PaperCheckboxField(
                    key: const Key('task-create-all-day'),
                    value: _allDay,
                    label: '全天任务',
                    enabled: !_submitting,
                    onChanged: _toggleAllDay,
                  ),
                  const SizedBox(height: AppSpace.formRow),
                  if (_allDay) ...<Widget>[
                    PaperDateField(
                      key: const Key('task-create-start'),
                      label: '开始日期',
                      date: _startAt,
                      enabled: !_submitting,
                      errorText: _errors[TaskDraftField.startAt],
                      onChanged: (DateTime dateTime) =>
                          _selectDateTime(start: true, dateTime: dateTime),
                    ),
                    const SizedBox(height: AppSpace.formRow),
                    PaperDateField(
                      key: const Key('task-create-deadline'),
                      label: '截止日期',
                      date: _deadline,
                      enabled: !_submitting,
                      errorText: _errors[TaskDraftField.deadline],
                      onChanged: (DateTime dateTime) =>
                          _selectDateTime(start: false, dateTime: dateTime),
                    ),
                  ] else ...<Widget>[
                    PaperDateTimeField(
                      key: const Key('task-create-start'),
                      label: '开始日期与时间',
                      dateTime: _startAt,
                      enabled: !_submitting,
                      errorText: _errors[TaskDraftField.startAt],
                      onChanged: (DateTime dateTime) =>
                          _selectDateTime(start: true, dateTime: dateTime),
                    ),
                    const SizedBox(height: AppSpace.formRow),
                    PaperDateTimeField(
                      key: const Key('task-create-deadline'),
                      label: '截止日期与时间',
                      dateTime: _deadline,
                      enabled: !_submitting,
                      errorText: _errors[TaskDraftField.deadline],
                      onChanged: (DateTime dateTime) =>
                          _selectDateTime(start: false, dateTime: dateTime),
                    ),
                  ],
                  const SizedBox(height: AppSpace.md),
                  Column(
                    key: const Key('task-create-tags'),
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Text('标签', style: text.nav),
                      const SizedBox(height: AppSpace.xs),
                      InitialTagSelector(
                        repository: _tagRepository,
                        selected: _initialTags,
                        onChanged: _setInitialTags,
                        keyPrefix: 'task-create',
                        enabled: !_submitting,
                        errorText: _errors[TaskDraftField.initialTags],
                        emptyHint: '未选择标签',
                        unavailableHint: '标签目录暂不可用，仍可创建任务。',
                        dialogTitle: '选择标签',
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpace.md),
                  TaskCustomerSelection(
                    repository: _customerRepository,
                    selected: _selectedCustomers,
                    onChanged: _setSelectedCustomers,
                    enabled: !_submitting,
                    errorText: _errors[TaskDraftField.customers],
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
                  if (_errors[TaskDraftField.assignees] != null) ...<Widget>[
                    const SizedBox(height: AppSpace.xs),
                    Text(
                      _errors[TaskDraftField.assignees]!,
                      key: const Key('task-create-assignees-error'),
                      style: text.body.copyWith(
                        color: AppTheme.colors(context).danger,
                      ),
                    ),
                  ],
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
                          onPressed: _submitting || _contextLoading
                              ? null
                              : _submit,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
