import 'dart:async';

import 'package:flutter/material.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import 'admin_task_form_panel.dart';
import 'admin_task_widgets.dart';
import 'task_detail_controller.dart';
import 'task_failures.dart';
import 'task_form_controller.dart';
import 'task_models.dart';
import 'task_repository.dart';
import 'task_rules.dart';

/// 管理端任务详情页（`/tasks/:id`）。
///
/// - 呈现名称、来源、进度（真实状态，不换算百分比）、详情（完整可读）、关联人、
///   起止时间、完成时间与创建者；
/// - 审核（接受/驳回）只对待审核任务、且操作者职位严格高于创建者；终止只由
///   创建者对进行中任务执行；删除为逻辑删除；一般编辑不得改写状态；
/// - 每个动作的不可用都给出文字原因，失败与冲突如实呈现，不伪装成功。
class AdminTaskDetailPage extends StatefulWidget {
  const AdminTaskDetailPage({
    super.key,
    required this.taskId,
    this.repository,
    this.actor,
    this.onBack,
  });

  /// 任务标识（主类必须 `required String taskId`）。
  final String taskId;

  /// 未注入时使用未连接默认实现：显式失败，不返回假数据。
  final AdminTaskRepository? repository;

  final TaskActor? actor;

  /// 由外壳提供的返回动作；为空时使用 Navigator。
  final VoidCallback? onBack;

  @override
  State<AdminTaskDetailPage> createState() => _AdminTaskDetailPageState();
}

class _AdminTaskDetailPageState extends State<AdminTaskDetailPage> {
  static const AdminTaskPolicy _policy = AdminTaskPolicy.instance;

  late final AdminTaskRepository _repository;
  late final AdminTaskDetailController _controller;

  AdminTaskFormController? _form;
  String? _pageNotice;

  /// 正在等待确认对话（此时动作按钮显示原因并停用，避免叠开第二个对话）。
  bool _dialogOpen = false;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? const UnavailableAdminTaskRepository();
    _controller = AdminTaskDetailController(
      repository: _repository,
      taskId: widget.taskId,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_controller.load());
    });
  }

  @override
  void dispose() {
    _form?.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _back() {
    final VoidCallback? handler = widget.onBack;
    if (handler != null) {
      handler();
      return;
    }
    Navigator.of(context).maybePop();
  }

  void _startEdit(TaskView task) {
    setState(() {
      _pageNotice = null;
      _form = AdminTaskFormController(
        repository: _repository,
        actor: widget.actor,
        task: task,
      );
    });
  }

  void _cancelEdit() {
    _form?.dispose();
    setState(() {
      _form = null;
    });
  }

  /// 打开一次确认对话并执行 [flow]，按钮回调保持**同步**。
  ///
  /// 若让按钮等待一个「先弹对话、再写入」的 Future，按钮会在等待用户确认期间一直
  /// 显示进度（页面永远有帧在动，测试里 `pumpAndSettle` 也无法结束）。这里把等待
  /// 确认、提交中分别用文字表达，并用 [_dialogOpen] 保证不会叠开第二个对话。
  void _openConfirm(Future<void> Function() flow) {
    if (_dialogOpen) return;
    setState(() => _dialogOpen = true);
    unawaited(
      flow().whenComplete(() {
        if (!mounted) {
          _dialogOpen = false;
          return;
        }
        setState(() => _dialogOpen = false);
      }),
    );
  }

  /// 动作按钮此刻是否可用；不可用时给出可读原因。
  String? get _busyReason {
    if (_dialogOpen) return '正在等待确认…';
    if (_controller.isBusy) return '正在提交…';
    return null;
  }

  Future<void> _confirmReview(TaskReviewDecision decision) async {
    final TaskView? task = _controller.task;
    if (task == null) return;
    final bool confirmed = await showPaperConfirmDialog(
      context,
      title: '${decision.label}任务',
      message: decision == TaskReviewDecision.accept
          ? '接受「${task.name}」后任务原子转为进行中，已有任务—用户关系保持不变。'
          : '驳回「${task.name}」后任务转为已驳回：原文及关联保留，且不记录完成时间；'
                '创建者修改后可重新提交。',
      confirmLabel: decision.label,
      danger: decision == TaskReviewDecision.reject,
    );
    if (!confirmed || !mounted) return;
    await _controller.review(decision);
  }

  Future<void> _confirmTerminate() async {
    final TaskView? task = _controller.task;
    if (task == null) return;
    final bool confirmed = await showPaperConfirmDialog(
      context,
      title: '终止任务',
      message:
          '终止「${task.name}」后状态转为已关闭，并记录完成时间（既有标记完成动作）。'
          '已关闭任务不再提交审核。',
      confirmLabel: '终止并标记完成',
    );
    if (!confirmed || !mounted) return;
    await _controller.terminate();
  }

  Future<void> _confirmDelete() async {
    final TaskView? task = _controller.task;
    if (task == null) return;
    final bool confirmed = await showPaperConfirmDialog(
      context,
      title: '删除任务',
      message:
          '将逻辑删除「${task.name}」：资源被标记为已删除而不是从存储中移除。'
          '若该任务在公司十大任务名单中，它会从主页展示中消失，后续条目整体前移且不自动补位。',
      confirmLabel: '删除',
      danger: true,
    );
    if (!confirmed || !mounted) return;
    final bool success = await _controller.delete();
    if (!mounted || !success) return;
    setState(() {
      _pageNotice = '已逻辑删除该任务。';
    });
    if (Navigator.of(context).canPop()) {
      _back();
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AdminTaskFormController? form = _form;

    return Scaffold(
      backgroundColor: colors.paper,
      body: SafeArea(
        child: ListenableBuilder(
          listenable: _controller,
          builder: (BuildContext context, Widget? _) {
            final TaskView? task = _controller.task;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                PageHeader(
                  contextLabel: task?.name,
                  showBack: true,
                  onBack: _back,
                  actions: <HeaderAction>[
                    if (task != null && form == null)
                      HeaderAction(
                        glyph: PaperGlyph.edit,
                        semanticLabel: '编辑任务：${task.name}',
                        tooltip:
                            taskRowEditBlockReason(
                              widget.actor,
                              task,
                              policy: _policy,
                            ) ??
                            '编辑任务',
                        enabled:
                            taskRowEditBlockReason(
                              widget.actor,
                              task,
                              policy: _policy,
                            ) ==
                            null,
                        onPressed: () => _startEdit(task),
                      ),
                    if (task != null && form == null)
                      HeaderAction(
                        glyph: PaperGlyph.remove,
                        semanticLabel: '删除任务：${task.name}',
                        tooltip: _policy.canDeleteTask(widget.actor, task)
                            ? '逻辑删除任务'
                            : '没有删除该任务的权限',
                        enabled:
                            _policy.canDeleteTask(widget.actor, task) &&
                            _busyReason == null,
                        onPressed: () {
                          _openConfirm(_confirmDelete);
                        },
                      ),
                  ],
                ),
                Expanded(
                  child: form != null
                      ? Padding(
                          padding: const EdgeInsets.all(AppSpace.adminWork),
                          child: AdminTaskFormPanel(
                            controller: form,
                            onCancel: _cancelEdit,
                            onSubmitted: (TaskMutationResult result) {
                              _cancelEdit();
                              setState(() {
                                _pageNotice =
                                    '已提交「${result.task.name}」，当前状态：${result.task.status.label}。'
                                    '${result.notice ?? ''}';
                              });
                              unawaited(_controller.load());
                            },
                          ),
                        )
                      : _detailBody(context),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _detailBody(BuildContext context) {
    final AppTextStyles text = AppTheme.text(context);

    if (_controller.phase == AsyncPhase.failed) {
      return AsyncRegion(
        phase: AsyncPhase.failed,
        errorTitle: taskErrorTitle(_controller.errorObject),
        errorMessage: _controller.errorMessage,
        onRetry: () {
          unawaited(_controller.load());
        },
      );
    }
    if (_controller.phase == AsyncPhase.loading && _controller.task == null) {
      return const AsyncRegion(
        phase: AsyncPhase.loading,
        loadingLabel: '正在读取任务',
      );
    }

    final TaskView? task = _controller.task;
    if (task == null) {
      return AsyncRegion(
        phase: AsyncPhase.empty,
        emptyTitle: '任务不可用',
        emptyMessage: '没有可呈现的任务内容。',
      );
    }

    final String? viewerId = widget.actor?.userId;
    final String? reviewReason = _policy.reviewBlockReason(widget.actor, task);
    final String? terminateReason = _policy.terminateBlockReason(
      widget.actor,
      task,
    );
    final String? editReason = taskRowEditBlockReason(
      widget.actor,
      task,
      policy: _policy,
    );
    final String? deleteReason = _policy.canDeleteTask(widget.actor, task)
        ? null
        : _policy.editBlockReason(widget.actor, task);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpace.adminWork),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (_pageNotice != null) ...<Widget>[
            AdminNotice.info(_pageNotice!),
            const SizedBox(height: AppSpace.xs),
          ],
          if (_controller.notice != null) ...<Widget>[
            AdminNotice.info(_controller.notice!),
            const SizedBox(height: AppSpace.xs),
          ],
          if (_controller.hasOperationError) ...<Widget>[
            AdminNotice.error(_controller.errorMessage!),
            const SizedBox(height: AppSpace.xs),
          ],
          PaperCard(
            emphasized: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(task.name, style: text.pageTitle),
                const SizedBox(height: AppSpace.xs),
                Row(
                  children: <Widget>[
                    TaskStatusChip(status: task.status),
                    const SizedBox(width: AppSpace.xs),
                    Text(
                      '来源：${taskSourceText(task, viewerId)}',
                      style: text.dense,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpace.xs),
                Text(
                  '进度以状态表达：已关闭表示完成；进行中只表示正在执行，不推算完成程度，'
                  '待审核与已驳回分别如实显示（不生成百分比）。',
                  style: text.dense,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.md),
          PaperCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                PaperSectionTitle('任务属性'),
                AdminKeyValue(
                  label: '创建者',
                  value: '${task.creatorName}（${task.creatorPosition.label}）',
                ),
                AdminKeyValue(label: '开始时间', value: AppDate.day(task.startAt)),
                AdminKeyValue(label: '截止时间', value: AppDate.day(task.endAt)),
                AdminKeyValue(
                  label: '完成时间',
                  value: task.completedAt == null
                      ? '未记录（仅由进行中终止为已关闭时记录；审核驳回不记录）'
                      : AppDate.day(task.completedAt!),
                ),
                AdminKeyValue(
                  label: '创建时间',
                  value: AppDate.day(task.createdAt),
                ),
                AdminKeyValue(
                  label: '关联人',
                  value: task.relatedUsers.isEmpty
                      ? '无关联人'
                      : task.relatedUsers
                            .map(
                              (TaskAssignee u) =>
                                  '${u.name}（${u.position.label}）',
                            )
                            .join('、'),
                ),
                AdminKeyValue(label: '任务标识', value: task.id),
                if (task.logicallyDeleted)
                  const AdminNotice.error('该任务已被逻辑删除，不再出现在列表与主页展示中。'),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.md),
          PaperCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                PaperSectionTitle('任务详情', subtitle: '完整可读：段落可在区域内滚动到末尾，不截断'),
                AdminKeyValue(
                  label: '详情原文',
                  value: task.detail.isEmpty ? '（无详情）' : task.detail,
                  paragraph: true,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.md),
          PaperCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                PaperSectionTitle('任务动作', subtitle: '审核与终止按职位层级与任务状态判定'),
                if (task.status == TaskStatus.pendingReview)
                  AdminNotice.info(
                    reviewReason == null
                        ? '该任务待审核：接受转为进行中，驳回转为已驳回。'
                        : '审核不可用：$reviewReason',
                  ),
                if (task.status == TaskStatus.ongoing)
                  AdminNotice.info(
                    terminateReason == null
                        ? '该任务进行中：创建者可终止（标记完成）并记录完成时间。'
                        : '终止不可用：$terminateReason',
                  ),
                if (task.status == TaskStatus.rejected)
                  AdminNotice.info('该任务已驳回：创建者修改后可重新提交，按提交时的职位与审核起始层重新判定。'),
                if (task.status == TaskStatus.closed)
                  AdminNotice.info('该任务已关闭：不再提交、不再终止；如需新工作请另行创建任务。'),
                const SizedBox(height: AppSpace.xs),
                Wrap(
                  spacing: AppSpace.xs,
                  runSpacing: AppSpace.xs,
                  children: <Widget>[
                    AdminActionButton(
                      label: '接受',
                      icon: PaperGlyph.check,
                      onPressed: () {
                        _openConfirm(
                          () => _confirmReview(TaskReviewDecision.accept),
                        );
                      },
                      disabledReason:
                          _busyReason ??
                          (_policy.canReviewTask(widget.actor, task)
                              ? null
                              : reviewReason),
                    ),
                    AdminActionButton(
                      label: '驳回',
                      danger: true,
                      onPressed: () {
                        _openConfirm(
                          () => _confirmReview(TaskReviewDecision.reject),
                        );
                      },
                      disabledReason:
                          _busyReason ??
                          (_policy.canReviewTask(widget.actor, task)
                              ? null
                              : reviewReason),
                    ),
                    AdminActionButton(
                      label: '终止（标记完成）',
                      onPressed: () {
                        _openConfirm(_confirmTerminate);
                      },
                      disabledReason:
                          _busyReason ??
                          (_policy.canTerminateTask(widget.actor, task)
                              ? null
                              : terminateReason),
                    ),
                    AdminActionButton(
                      label: '编辑任务',
                      icon: PaperGlyph.edit,
                      onPressed: () => _startEdit(task),
                      disabledReason: editReason,
                    ),
                    AdminActionButton(
                      label: '删除',
                      danger: true,
                      onPressed: () {
                        _openConfirm(_confirmDelete);
                      },
                      disabledReason: _busyReason ?? deleteReason,
                    ),
                    AdminActionButton(
                      label: '重新读取',
                      icon: PaperGlyph.refreshHint,
                      onPressed: () {
                        unawaited(_controller.load());
                      },
                      semanticHint: '重新读取该任务（页眉不提供刷新）',
                    ),
                  ],
                ),
                if (_controller.isBusy) ...<Widget>[
                  const SizedBox(height: AppSpace.xs),
                  Text('正在提交…', style: text.dense),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
