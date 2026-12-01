import 'package:pandora_actions/core/people_lookup/people_lookup_repository.dart';
import 'package:pandora_actions/core/people_lookup/people_lookup_page.dart';

import 'dart:async';

import 'package:flutter/material.dart';

import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/navigation/field_page_dependencies.dart';
import 'package:pandora_actions/field/navigation/field_page_visibility.dart';

import 'task_detail_controller.dart';
import 'task_detail_models.dart';
import 'task_detail_repository.dart';
import 'task_detail_resubmit_form.dart';
import 'task_detail_return.dart';
import '../annotations/annotation_repository.dart';
import '../annotations/annotation_sections.dart';
import '../customer/customer_route_pages.dart';
import '../customer/widgets/task_customer_section.dart';

/// 收窄共享人员目录到任务所属部门；资格仍由服务端最终判定。
class HandoverDepartmentDirectory implements PeopleLookupRepository {
  HandoverDepartmentDirectory(
    this.delegate,
    this.departmentId,
    this.responsibleId,
  );
  final PeopleLookupRepository delegate;
  final int departmentId;
  final String? responsibleId;
  @override
  Future<List<PeopleLookupRow>> load(
    PeopleLookupLocation location, {
    required String keyword,
    required PeopleLookupScope scope,
  }) async {
    final rows = await delegate.load(
      PeopleLookupLocation(
        level: PeopleLookupLevel.departmentPeople,
        id: '$departmentId',
        label: '本部门',
      ),
      keyword: keyword,
      scope: scope,
    );
    return rows
        .where((row) => row.person != null && row.person!.id != responsibleId)
        .toList();
  }

  @override
  void invalidate() => delegate.invalidate();
}

/// 任务详情页主体（`field_task_detail_page.dart` 的实现层）。
///
/// 呈现 SPEC Requirement 1 的可见属性（名称、进度、详情、关联人、截止时间），
/// 进度区域直接显示真实五状态而**不换算百分比**，且不出现优先级、紧急程度或职称。
/// 状态与业务动作严格按 `backend--task` 的状态机：
/// 待审核只由严格上级审核、已驳回只由创建者修改重提、进行中只由创建者申请验收、待验收只由严格上级审核、
/// 已完成不再编辑、重提、审核或终止，也不提供独立删除动作；一般编辑不改写状态，
/// 已驳回任务仅改关联人时保存关系而不重新提交。
class TaskDetailBody extends StatefulWidget {
  const TaskDetailBody({
    super.key,
    required this.taskId,
    required this.repository,
    required this.assigneeDirectory,
    this.source = TaskDetailSource.unknown,
    this.onBack,
    this.notificationNotice,
    this.focusCommentId,
    this.initialMoveDay,
  });

  /// 任务标识（路由 `/task/:id`）。必填；空串会如实报「不存在」，不发请求。
  final String taskId;

  final TaskDetailRepository repository;

  final PeopleLookupRepository assigneeDirectory;

  /// 进入详情的来源（返回落点）。
  final TaskDetailSource source;

  /// 路由 owner 若要接管返回动作，可注入；否则由 [TaskDetailReturn] 决定。
  final VoidCallback? onBack;
  final Widget? notificationNotice;
  final int? focusCommentId;
  final DateTime? initialMoveDay;

  @override
  State<TaskDetailBody> createState() => TaskDetailBodyState();
}

class TaskDetailBodyState extends State<TaskDetailBody> {
  late TaskDetailController _controller;

  /// 页面自己声明的可见性（来自 `FieldPageVisibilityScope`）——这是交给
  /// [FieldPageFrame] 的**输入**，绝不回填它报回来的组合值，否则「路由被遮挡」
  /// 会被写成「页面声明不可见」并永久锁死内容交互（曾导致整页点不动）。
  bool _declaredVisible = true;

  /// 外壳报告的「路由/应用是否可见」（已含页面声明值）。
  bool _routeVisible = true;

  /// 最近一次同步给控制器的组合可见性；`null` = 新控制器尚未同步过。
  bool? _syncedVisible;

  bool _visibilityScheduled = false;
  bool _moveAttempted = false;
  bool _handoverBusy = false;
  bool _handoverDialogOpen = false;
  String? _handoverKey;
  String? _handoverTarget;

  /// 进入详情时登记的原入口；页面重建（状态变更、可见性回调）不得改写它。
  ///
  /// 典型来源是 `FieldRouteOriginScope` 的登记簿：任务详情是根 Navigator 上的
  /// 覆盖层，读不到外壳栏状态；原入口在**进入时**取一次，之后无论审核、驳回、
  /// 申请验收还是编辑重建页面，都按同一份记录返回。
  String? _origin;

  /// 页面此刻是否真的可见（声明值 ∧ 路由值），用于加载与空态判断。
  bool get _effectiveVisible => _declaredVisible && _routeVisible;

  @override
  void initState() {
    super.initState();
    _controller = _createController();
  }

  @override
  void didUpdateWidget(TaskDetailBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.taskId != widget.taskId ||
        oldWidget.repository != widget.repository) {
      // 换了任务或数据源：重建控制器，旧任务的迟到响应不会写进新任务。
      _controller.removeListener(_onControllerChanged);
      _controller.dispose();
      _controller = _createController();
      _moveAttempted = false;
      _syncedVisible = null; // 新控制器必须重新同步一次（同值也要）
      _syncControllerVisibility();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 只补一次；已有值后不再被重建改写（状态变更后返回目标保持不变）。
    _origin ??= TaskDetailReturn.originLocation(context, source: widget.source);
    final bool visible = FieldPageVisibilityScope.isPageVisible(context);
    if (_declaredVisible != visible) {
      setState(() => _declaredVisible = visible);
    }
    _syncControllerVisibility();
  }

  @override
  void dispose() {
    _controller.removeListener(_onControllerChanged);
    _controller.dispose();
    super.dispose();
  }

  TaskDetailController _createController() {
    final TaskDetailController controller = TaskDetailController(
      taskId: widget.taskId,
      repository: widget.repository,
    );
    controller.addListener(_onControllerChanged);
    return controller;
  }

  void _onControllerChanged() {
    final target = widget.initialMoveDay;
    if (target != null && !_moveAttempted && _controller.isReady) {
      _moveAttempted = true;
      scheduleMicrotask(() {
        if (!mounted) return;
        if (!_controller.beginMoveToDay(target)) {
          ScaffoldMessenger.maybeOf(context)
              ?.showSnackBar(const SnackBar(content: Text('当前任务不允许修改日期。')));
        }
      });
    }
    if (mounted) setState(() {});
  }

  /// [FieldPageFrame] 报告的可见性变化（路由被遮挡等）。
  void _onFrameVisibility(bool visible) {
    if (_routeVisible == visible) return;
    _routeVisible = visible;
    _syncControllerVisibility();
  }

  /// 把「页面声明 ∧ 路由」的可见性同步给控制器，推到帧末执行。
  ///
  /// **同值不重复触发读取**：外壳挂载时会主动上报一次，页面自身的依赖回调也会
  /// 拿到同一个值；两处叠加曾让首屏请求发出两次（失败态下 `ensureLoaded` 会
  /// 重新读取，因此重复上报 = 重复请求）。
  void _syncControllerVisibility() {
    if (_syncedVisible == _effectiveVisible || _visibilityScheduled) return;
    _visibilityScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _visibilityScheduled = false;
      if (!mounted) return;
      final bool visible = _effectiveVisible;
      if (_syncedVisible == visible) return; // 帧内已被同值覆盖
      _syncedVisible = visible;
      _controller.setVisible(visible);
      if (visible) unawaited(_controller.ensureLoaded());
    });
  }

  // ------------------------------------------------------------------ 返回

  Future<void> _handleBack() async {
    // 先处理本页的未保存草稿：不静默丢弃用户的输入。
    if (_controller.hasUnsavedDraft) {
      final bool leave = await showPaperConfirmDialog(
        context,
        title: '放弃未提交的修改？',
        message: '你有尚未提交的修改；返回后这些修改不会保存。',
        confirmLabel: '放弃并返回',
        cancelLabel: '继续编辑',
        danger: true,
      );
      if (!leave || !mounted) return;
      _controller.cancelEdit();
    }
    final VoidCallback? injected = widget.onBack;
    if (injected != null) {
      injected();
      return;
    }
    if (!mounted) return;
    TaskDetailReturn.goBack(context, source: widget.source, origin: _origin);
  }

  // ------------------------------------------------------------------ 动作

  Future<void> _run(
    Future<bool> Function() action,
    String successMessage,
  ) async {
    final bool ok = await action();
    if (!mounted || !ok) return; // 失败文字由页面内失败提示条呈现，不假装成功
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(successMessage)));
  }

  /// 申请验收前先确认。
  ///
  /// **不要把这个 Future 交给按钮**：`PaperButton` 的 `onPressed` 返回 Future 时
  /// 会一直显示「提交中」，而这里的第一步只是让用户确认 —— 那会让按钮在用户还在
  /// 犹豫时就显示成正在提交（并留下一个永不结束的进度动画）。确认之后的真实提交
  /// 由 [TaskDetailController.isSubmitting] 给出 `正在提交…` 文字与禁用态。
  void _confirmTerminate() {
    unawaited(_confirmAndTerminate());
  }

  Future<void> _confirmAndTerminate() async {
    final bool confirmed = await showPaperConfirmDialog(
      context,
      title: '申请验收任务？',
      message: '管理员和创始人提交后直接完成；其他创建者等待上级验收，通过后完成，驳回后恢复进行中。',
      confirmLabel: '申请验收',
      danger: true,
    );
    if (!confirmed || !mounted) return;
    final ok = await _controller.terminate();
    if (!mounted || !ok) return;
    final status = _controller.view?.status;
    final message = status == TaskStatus.closed
        ? '任务已完成。'
        : status == TaskStatus.toBeClosed
        ? '已申请验收，等待上级审核。'
        : '任务已更新，请查看当前状态。';
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  // ------------------------------------------------------------------ 构建

  @override
  Widget build(BuildContext context) {
    // 系统返回与页眉返回走同一判定：承载本页的 Navigator 还能弹才允许系统
    // 直接弹栈；否则由 `_handleBack` 确认草稿或按登记的原入口离开。
    // 不能只看 `ModalRoute.isFirst`：原生覆盖层与 go_router overlay 的栈层级
    // 不同，二者必须给出同一个答案，且最后一份页面不能被弹成「退出应用」。
    return PopScope<Object?>(
      canPop:
          !_controller.hasUnsavedDraft &&
          TaskDetailReturn.canPopNatively(context),
      onPopInvokedWithResult: (bool didPop, Object? _) {
        if (didPop) return;
        unawaited(_handleBack());
      },
      child: FieldPageFrame(
        artMotif: CheerfulMotif.checklist,
        // 页眉只保留必要返回导航：不显示「任务详情」这类页面类型标题，也不放刷新入口。
        header: PageHeader(
          showBack: true,
          onBack: _handleBack,
          showActionLabels: true,
          // 无权限状态下正文已有文字「返回」；页眉用「上一页」避免同屏重名。
          backLabel: '上一页',
        ),
        isVisible: _declaredVisible,
        onRefresh: _controller.refresh,
        onVisibilityChanged: _onFrameVisibility,
        child: _buildRegion(context),
      ),
    );
  }

  Widget _buildRegion(BuildContext context) {
    final TaskDetailController controller = _controller;
    final TaskDetailView? view = controller.view;
    final TaskDetailFailure? failure = controller.readFailure;

    // 不可见且尚无内容：不呈现常驻加载态。
    if (controller.phase == TaskDetailPhase.idle && !_effectiveVisible) {
      return const SizedBox.shrink();
    }

    final bool notFound = controller.phase == TaskDetailPhase.notFound;
    final bool retryable =
        controller.phase == TaskDetailPhase.failed &&
        (failure?.canRetry ?? true);

    return AsyncRegion(
      phase: _asyncPhase(),
      isRefreshing: controller.isRefreshing,
      loadingLabel: '正在读取任务',
      errorTitle: notFound ? '任务不存在' : '加载失败',
      errorMessage: failure?.userMessage,
      deniedTitle: '没有查看权限',
      deniedMessage: failure?.userMessage,
      deniedAction: PaperButton(
        label: '返回',
        variant: PaperButtonVariant.secondary,
        cartoon: true,
        icon: PaperGlyph.back,
        onPressed: _handleBack,
      ),
      // 不存在不是「空任务」，也不提供无意义的重试；返回入口在页眉与本按钮。
      onRetry: retryable ? controller.retry : null,
      onRefreshSemanticsAction: controller.refresh,
      child: view == null ? null : _buildContent(context, view),
    );
  }

  AsyncPhase _asyncPhase() {
    switch (_controller.phase) {
      case TaskDetailPhase.idle:
      case TaskDetailPhase.loading:
        return AsyncPhase.loading;
      case TaskDetailPhase.ready:
        return AsyncPhase.ready;
      case TaskDetailPhase.denied:
        return AsyncPhase.denied;
      case TaskDetailPhase.failed:
      case TaskDetailPhase.notFound:
        return AsyncPhase.failed;
    }
  }

  Widget _buildContent(BuildContext context, TaskDetailView view) {
    final int? tagTargetId = int.tryParse(view.id);
    final customerRepository = CustomerRepositoryScope.maybeOf(context);
    final bool hasAnnotations =
        tagTargetId != null &&
        FieldPageDependencies.of(context).dataSources?.annotationRepository !=
            null;
    final bool hasActions = view.availableActions.isNotEmpty;
    final List<Widget> sections = <Widget>[
      if (widget.notificationNotice != null) widget.notificationNotice!,
      if (_controller.readFailure != null)
        _FailureBanner(
          title: '读取失败',
          message: _controller.readFailure!.userMessage,
          onRetry: _controller.retry,
        ),
      if (_controller.actionFailure != null)
        _FailureBanner(
          title: _controller.actionFailure!.partialSaved ? '部分操作已完成' : '操作未完成',
          message: _controller.actionFailure!.userMessage,
          onDismiss: _controller.clearActionFailure,
        ),
      _nameCard(context, view),
      _progressCard(context, view),
      if (_controller.isEditing) ...<Widget>[
        _timelineCard(context, view),
        TaskDetailResubmitForm(
          controller: _controller,
          directory: widget.assigneeDirectory,
        ),
        if (tagTargetId != null)
          TargetTagSection(
            key: ValueKey('task-tags-$tagTargetId'),
            refreshToken: view,
            onChanged: () => unawaited(_controller.refresh()),
            type: AnnotationTarget.task,
            targetId: tagTargetId,
            allowEditing: _canEditTags(view),
          ),
      ] else ...<Widget>[
        _detailCard(context, view),
        _identityCards(context, view),
        if (customerRepository != null && tagTargetId != null)
          TaskCustomerSection(
            key: ValueKey((customerRepository, tagTargetId)),
            repository: customerRepository,
            taskId: tagTargetId,
            canEdit:
                view.availableActions.contains(TaskDetailAction.edit) ||
                view.availableActions.contains(
                  TaskDetailAction.editAndResubmit,
                ),
          ),
        _assigneesCard(context, view),
        _timelineCard(context, view),
        if (hasAnnotations || hasActions)
          _tagsAndActionsCard(
            context,
            view,
            tagTargetId: tagTargetId,
            hasAnnotations: hasAnnotations,
          ),
      ],
      if (tagTargetId case final int id)
        CommentSection(
          key: ValueKey('task-comments-$id'),
          focusCommentId: widget.focusCommentId,
          refreshToken: view,
          type: AnnotationTarget.task,
          targetId: id,
        ),
    ];

    final children = <Widget>[
      for (int index = 0; index < sections.length; index++) ...<Widget>[
        if (index > 0) const SizedBox(height: AppSpace.sm),
        sections[index],
      ],
    ];
    const padding = EdgeInsets.fromLTRB(
      AppSpace.fieldPage,
      AppSpace.xs,
      AppSpace.fieldPage,
      AppSpace.xl,
    );
    if (widget.focusCommentId != null) {
      return SingleChildScrollView(
        padding: padding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      );
    }
    return ListView(padding: padding, children: children);
  }

  // ------------------------------------------------------------------ 区块

  Widget _handoverStatus(TaskHandover pending) {
    final colors = AppTheme.colors(context);
    final style = AppTheme.text(context).nav
        .copyWith(fontWeight: FontWeight.w600);
    return Container(
      key: const Key('handover-status'),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.sm,
        vertical: AppSpace.xxs + 2,
      ),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadius.chipBorder,
        border: Border.all(
          color: colors.taskBorder.withValues(alpha: 0.35),
          width: AppStroke.hair,
        ),
      ),
      child: Row(
        children: [
          Text('交接审核中', style: style, maxLines: 1),
          const SizedBox(width: AppSpace.xs),
          Expanded(
            child: Text(
              '接交人：${pending.target.name}',
              style: style,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _handoverActions(TaskDetailView view, TaskHandover pending) {
    return Wrap(
      spacing: 8,
      children: [
        PaperButton(
          label: '同意交接',
          cartoon: true,
          onPressed: _handoverBusy
              ? null
              : () {
                  unawaited(_reviewHandover(view, pending, true));
                },
        ),
        PaperButton(
          label: '驳回交接',
          cartoon: true,
          variant: PaperButtonVariant.secondary,
          onPressed: _handoverBusy
              ? null
              : () {
                  unawaited(_reviewHandover(view, pending, false));
                },
        ),
      ],
    );
  }

  Future<bool> _confirmHandover(String text) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('确认交接'),
          content: Text(text),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('取消'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('确认'),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> _requestHandover(TaskDetailView view) async {
    if (_handoverDialogOpen || _handoverBusy) return;
    _handoverDialogOpen = true;
    try {
      final department = view.departmentId;
      if (department == null) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('任务部门信息不可用，请刷新后重试。')));
        return;
      }
      widget.assigneeDirectory.invalidate();
      final people = await showPeoplePicker(
        context,
        repository: HandoverDepartmentDirectory(
          widget.assigneeDirectory,
          department,
          view.responsible?.id,
        ),
        selected: const [],
        multiple: false,
        title: '选择交接负责人',
      );
      if (!mounted || people == null || people.length != 1) {
        if (mounted && people != null) {
          ScaffoldMessenger.of(context)
              .showSnackBar(const SnackBar(content: Text('请选择一位负责人。')));
        }
        return;
      }
      final person = people.single;
      if (!await _confirmHandover('向 ${person.name} 申请交接任务？') || !mounted) {
        return;
      }
      if (_handoverTarget != person.id) {
        _handoverTarget = person.id;
        _handoverKey = '${DateTime.now().microsecondsSinceEpoch}-${person.id}';
      }
      await _runHandover(
        () => (widget.repository as TaskHandoverRepository).requestHandover(
          view.id,
          person.id,
          _handoverKey!,
        ),
      );
    } finally {
      _handoverDialogOpen = false;
    }
  }

  Future<void> _reviewHandover(
    TaskDetailView view,
    TaskHandover pending,
    bool accept,
  ) async {
    if (_handoverDialogOpen || _handoverBusy) return;
    _handoverDialogOpen = true;
    try {
      if (!await _confirmHandover(
            accept ? '确认同意交接给 ${pending.target.name}？' : '确认驳回交接申请？',
          ) ||
          !mounted) {
        return;
      }
      await _runHandover(
        () => (widget.repository as TaskHandoverRepository).reviewHandover(
          view.id,
          pending.id,
          accept,
        ),
      );
    } finally {
      _handoverDialogOpen = false;
    }
  }

  Future<void> _runHandover(Future<void> Function() command) async {
    if (_handoverBusy) return;
    setState(() => _handoverBusy = true);
    try {
      await command();
      _handoverKey = null;
      _handoverTarget = null;
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e is TaskDetailFailure ? e.userMessage : '操作失败，请稍后重试。',
            ),
          ),
        );
      }
    } finally {
      await _controller.refresh();
      if (mounted) setState(() => _handoverBusy = false);
    }
  }

  Widget _nameCard(BuildContext context, TaskDetailView view) {
    final AppTextStyles text = AppTheme.text(context);
    final AppColors colors = AppTheme.colors(context);
    final Color fill = colors.tagTint(view.tagColorHex);
    final Color ink = AppColors.readableInk(fill, colors.ink);
    final Color mutedInk = AppColors.readableInk(fill, colors.inkMuted);
    return PaperCard(
      color: fill,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          // 任务名称是本页的可见属性；单行放不下时由公共控件自动滚动 + 手动拖动读全。
          OverflowText(
            view.name,
            style: text.pageTitle.copyWith(color: ink),
            semanticsLabel: '任务名称 ${view.name}',
          ),
          const SizedBox(height: AppSpace.xs),
          TaskStatusChip(status: view.status),
          const SizedBox(height: AppSpace.xxs),
          OverflowText(
            '所属部门：${view.departmentId ?? '未读取'}',
            style: text.dense.copyWith(color: mutedInk),
          ),
        ],
      ),
    );
  }

  /// 创建人与负责人的只读身份卡：同一行、左创建人、右负责人，放在关联人前。
  Widget _identityCards(BuildContext context, TaskDetailView view) {
    final AppTextStyles text = AppTheme.text(context);
    final canHandover =
        widget.repository is TaskHandoverRepository &&
        view.isResponsible &&
        view.status != TaskStatus.closed &&
        view.handover == null;

    Widget identityCard({
      required Key key,
      required String label,
      required String name,
      Widget? action,
    }) {
      return PaperCard(
        key: key,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.sm,
          vertical: AppSpace.xs,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(label, style: text.dense),
            const SizedBox(height: AppSpace.xxs),
            SizedBox(
              height: canHandover
                  ? MediaQuery.textScalerOf(context).scale(48)
                  : null,
              child: Row(
                children: [
                  Expanded(
                    child: OverflowText(
                      name,
                      style: text.nav,
                      semanticsLabel: '$label $name',
                      autoScroll: false,
                      showEdgeHint: false,
                    ),
                  ),
                  if (action != null) ...[
                    const SizedBox(width: AppSpace.xxs),
                    action,
                  ],
                ],
              ),
            ),
          ],
        ),
      );
    }

    return SizedBox(
      height: MediaQuery.textScalerOf(context).scale(canHandover ? 100 : 72),
      child: Row(
        key: const Key('task-identity-cards'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Expanded(
            child: identityCard(
              key: const Key('task-identity-creator'),
              label: '创建人',
              name: view.creator.name,
            ),
          ),
          const SizedBox(width: AppSpace.xs),
          Expanded(
            child: identityCard(
              key: const Key('task-identity-responsible'),
              label: '负责人',
              name: view.responsible?.name ?? '未读取',
              action: canHandover
                  ? PaperButton(
                      label: '申请交接',
                      cartoon: true,
                      variant: PaperButtonVariant.secondary,
                      onPressed: _handoverBusy
                          ? null
                          : () {
                              unawaited(_requestHandover(view));
                            },
                    )
                  : null,
            ),
          ),
        ],
      ),
    );
  }

  Widget _progressCard(BuildContext context, TaskDetailView view) {
    return CheerfulPanel(
      style: CheerfulPanelStyle.taskProgress,
      child: PaperCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const PaperSectionTitle('进度', illustrated: true),
            Row(
              children: [
                TaskStatusChip(status: view.status),
                if (view.handover != null) ...[
                  const SizedBox(width: AppSpace.xs),
                  Expanded(child: _handoverStatus(view.handover!)),
                ],
              ],
            ),
            if (view.handover?.reviewEligible ?? false) ...[
              const SizedBox(height: AppSpace.xs),
              _handoverActions(view, view.handover!),
            ],
          ],
        ),
      ),
    );
  }

  Widget _detailCard(BuildContext context, TaskDetailView view) {
    final AppTextStyles text = AppTheme.text(context);
    return CheerfulPanel(
      style: CheerfulPanelStyle.taskDescription,
      child: PaperCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const PaperSectionTitle('详情', illustrated: true),
            if (!view.hasDetail)
              Text('未填写', style: text.dense)
            else
              // 多行文本块：独立纵向可滚动、不截断、可选中阅读。
              ReadOnlyText(
                view.detail,
                style: text.body,
                maxHeight: 240,
                semanticsLabel: '任务详情全文',
              ),
          ],
        ),
      ),
    );
  }

  Widget _assigneesCard(BuildContext context, TaskDetailView view) {
    final AppTextStyles text = AppTheme.text(context);
    return CheerfulPanel(
      style: CheerfulPanelStyle.taskPeople,
      child: PaperCard(
        key: const Key('task-assignees-card'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const PaperSectionTitle('关联人', illustrated: true),
            if (!view.hasAssignees)
              Text('暂无关联人', style: text.dense)
            else
              Wrap(
                spacing: AppSpace.xs,
                runSpacing: AppSpace.xs,
                children: <Widget>[
                  for (final TaskPerson person in view.assignees)
                    TaskPersonChip(person: person),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _timelineCard(BuildContext context, TaskDetailView view) {
    return CheerfulPanel(
      style: CheerfulPanelStyle.taskTime,
      child: PaperCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const PaperSectionTitle('时间', illustrated: true),
            // 全天任务只呈现业务日，不显示时分；完成时间是真实发生的时刻，保持完整。
            _labelled(
              context,
              '开始时间',
              view.allDay
                  ? AppDate.day(view.startAt)
                  : AppDate.dateTime(view.startAt),
            ),
            const SizedBox(height: AppSpace.xxs),
            _labelled(
              context,
              '截止时间',
              view.allDay
                  ? AppDate.day(view.deadline)
                  : AppDate.dateTime(view.deadline),
            ),
            if (view.completedAt != null) ...<Widget>[
              const SizedBox(height: AppSpace.xxs),
              _labelled(context, '完成时间', AppDate.dateTime(view.completedAt!)),
            ],
          ],
        ),
      ),
    );
  }

  /// 标签在上、值在下：窄屏与字体放大时不会互相挤压或截断。
  Widget _labelled(BuildContext context, String label, String value) {
    final AppTextStyles text = AppTheme.text(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(label, style: text.dense),
        OverflowText(value, style: text.body, semanticsLabel: '$label $value'),
      ],
    );
  }

  /// 已完成或仅查看的任务只展示标签；其余状态继续由服务端 editable 判定。
  bool _canEditTags(TaskDetailView view) =>
      view.status != TaskStatus.closed &&
      view.viewerRole != TaskViewerRole.other;

  /// 标签与实际可用动作共用一张卡片；没有动作时不生成空按钮区。
  Widget _tagsAndActionsCard(
    BuildContext context,
    TaskDetailView view, {
    required int? tagTargetId,
    required bool hasAnnotations,
  }) {
    final AppTextStyles text = AppTheme.text(context);
    final bool busy = _controller.isSubmitting;
    final List<Widget> buttons = _actionButtons(view, busy: busy);
    final bool showTags = hasAnnotations && tagTargetId != null;

    return PaperCard(
      key: const Key('task-tags-actions-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (showTags)
            TargetTagSection(
              key: ValueKey('task-tags-$tagTargetId'),
              refreshToken: view,
              onChanged: () => unawaited(_controller.refresh()),
              type: AnnotationTarget.task,
              targetId: tagTargetId,
              allowEditing: _canEditTags(view),
              embedded: true,
            ),
          if (buttons.isNotEmpty) ...<Widget>[
            if (showTags) const SizedBox(height: AppSpace.sm),
            if (busy) ...<Widget>[
              Semantics(
                liveRegion: true,
                child: Text('正在提交…', style: text.dense),
              ),
              const SizedBox(height: AppSpace.xs),
            ],
            Wrap(
              spacing: AppSpace.xs,
              runSpacing: AppSpace.xs,
              children: buttons,
            ),
          ],
        ],
      ),
    );
  }

  List<Widget> _actionButtons(TaskDetailView view, {required bool busy}) {
    final Set<TaskDetailAction> actions = view.availableActions;
    final List<Widget> buttons = <Widget>[];
    if (actions.contains(TaskDetailAction.accept)) {
      buttons.add(
        PaperButton(
          key: const Key('task-action-accept'),
          label: '接受',
          cartoon: true,
          icon: PaperGlyph.check,
          onPressed: busy
              ? null
              : () {
                  return _run(
                    _controller.accept,
                    view.status == TaskStatus.toBeClosed
                        ? '已通过，任务已完成。'
                        : '已接受，任务进入进行中。',
                  );
                },
          semanticHint: '审核通过当前申请',
        ),
      );
    }
    if (actions.contains(TaskDetailAction.reject)) {
      buttons.add(
        PaperButton(
          key: const Key('task-action-reject'),
          label: '驳回',
          variant: PaperButtonVariant.secondary,
          cartoon: true,
          icon: PaperGlyph.close,
          onPressed: busy
              ? null
              : () => _run(
                  _controller.reject,
                  view.status == TaskStatus.toBeClosed
                      ? '验收申请已驳回，任务恢复进行中。'
                      : '已驳回，任务回到创建者修改。',
                ),
          semanticHint: '驳回当前申请，不计为完成',
        ),
      );
    }
    if (actions.contains(TaskDetailAction.edit)) {
      buttons.add(
        PaperButton(
          key: const Key('task-action-edit'),
          label: '编辑任务',
          variant: PaperButtonVariant.secondary,
          cartoon: true,
          icon: PaperGlyph.edit,
          onPressed: busy ? null : _controller.beginEdit,
          semanticHint: '修改任务名称、详情、时间与关联人',
        ),
      );
    }
    if (actions.contains(TaskDetailAction.editAndResubmit)) {
      buttons.add(
        PaperButton(
          key: const Key('task-action-resubmit'),
          label: '修改并重新提交',
          variant: PaperButtonVariant.secondary,
          cartoon: true,
          icon: PaperGlyph.edit,
          onPressed: busy ? null : _controller.beginEdit,
          semanticHint: '修改后重新提交',
        ),
      );
    }
    if (actions.contains(TaskDetailAction.terminate)) {
      buttons.add(
        PaperButton(
          key: const Key('task-action-review'),
          label: '申请验收',
          cartoon: true,
          icon: PaperGlyph.check,
          onPressed: busy ? null : _confirmTerminate,
          semanticHint: '申请验收进行中的任务，最高层本人操作免审核',
        ),
      );
    }
    return buttons;
  }
}

/// 页面内失败提示条：文字 + 可选重试/关闭，不清屏、不覆盖已有内容。
class _FailureBanner extends StatelessWidget {
  const _FailureBanner({
    required this.title,
    required this.message,
    this.onRetry,
    this.onDismiss,
  });

  final String title;
  final String message;
  final VoidCallback? onRetry;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);

    return Container(
      padding: const EdgeInsets.all(AppSpace.sm),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadius.fieldBorder,
        border: Border.all(color: colors.danger, width: AppStroke.hair),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              PaperIcon(PaperGlyph.warning, color: colors.danger),
              const SizedBox(width: AppSpace.iconText),
              Expanded(
                child: Text(
                  title,
                  style: text.nav.copyWith(color: colors.danger),
                ),
              ),
              if (onDismiss != null)
                PaperIconButton(
                  glyph: PaperGlyph.close,
                  semanticLabel: '关闭提示',
                  label: '关闭',
                  tooltip: '关闭提示',
                  onPressed: onDismiss,
                ),
            ],
          ),
          const SizedBox(height: AppSpace.xxs),
          Text(message, style: text.dense),
          if (onRetry != null) ...<Widget>[
            const SizedBox(height: AppSpace.xs),
            Align(
              alignment: Alignment.centerLeft,
              child: PaperButton(
                label: '重新读取',
                variant: PaperButtonVariant.secondary,
                cartoon: true,
                icon: PaperGlyph.refreshHint,
                onPressed: onRetry,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
