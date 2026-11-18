import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/personal_top_tasks/personal_top_tasks_controller.dart';
import 'package:pandora_actions/field/features/personal_top_tasks/personal_top_tasks_models.dart';
import 'package:pandora_actions/field/features/personal_top_tasks/personal_top_tasks_picker_controller.dart';
import 'package:pandora_actions/field/features/personal_top_tasks/personal_top_tasks_repository.dart';
import 'package:pandora_actions/field/features/personal_top_tasks/personal_top_tasks_selection_rules.dart';
import 'package:pandora_actions/field/features/personal_top_tasks/widgets/personal_top_tasks_list.dart';
import 'package:pandora_actions/field/features/personal_top_tasks/widgets/personal_top_tasks_picker_view.dart';
import 'package:pandora_actions/field/navigation/field_calendar_branch_host.dart';
import 'package:pandora_actions/field/navigation/field_page_actions.dart';
import 'package:pandora_actions/field/navigation/field_page_visibility.dart';
import 'package:pandora_actions/field/navigation/field_routes.dart';
import 'package:pandora_actions/field/navigation/journal_face_header.dart';
import 'package:pandora_actions/field/navigation/journal_faces_host.dart';

/// 视图栏的个人十大任务页。
///
/// 本页挂在视图栏的 `/calendar/personal-top-tasks`，由视图页眉进入；页眉的
/// 「返回视图」动作与系统返回都回到 `/calendar`。视图栏的保活宿主同时持有
/// 日历页与本页，因此返回视图、切到日志栏、再回视图并重新进入时，未保存的
/// 名单与顺序仍在（不会因页面被 pop 而销毁）。
///
/// 本页不渲染悬浮按钮，也不注册路由。
///
/// 本页只做三件事：
///
/// 1. **查看名单**：本人自选、按本人指定顺序展示，标题可进入既有完整详情页；
/// 2. **选择与重排名单**：编辑模式主区为已选名单（候选不并列铺开），
///    经「添加任务」进入任务选择列表；重排用左侧三横线把手，移出用右侧圆形 X；
/// 3. **持久化**：确认与拖动只改本地草稿，保存才写服务端；失败保留本地顺序并明确提示。
///
/// 不提供全任务浏览、全任务过滤或任务创建入口 —— 那些职责分别归视图页与既有创建入口。
class FieldPersonalTopTasksPage extends StatefulWidget {
  const FieldPersonalTopTasksPage({
    super.key,
    this.repository,
    this.openTaskDetail,
  });

  /// 应用层数据端口。为 `null` 时使用未连接实现：读取与保存都**真实报失败**，
  /// 不返回空结果、不生产假数据（生产入口已接入真实适配器；独立控件未注入时）。
  final PersonalTopTasksRepository? repository;

  /// 打开任务完整详情的注入点。
  ///
  /// **仅在没有外壳动作时生效**（独立控件测试、自定义外壳）：生产由外壳的
  /// `FieldPageActions.openTaskDetail` 提供，内部用 `push` 打开 overlay 路由，
  /// 保留来源页与未保存草稿；两种都没有时退回 `context.push`，绝不 `go`。
  final ValueChanged<String>? openTaskDetail;

  @override
  State<FieldPersonalTopTasksPage> createState() =>
      _FieldPersonalTopTasksPageState();
}

class _FieldPersonalTopTasksPageState extends State<FieldPersonalTopTasksPage> {
  late final PersonalTopTasksRepository _repository =
      widget.repository ?? const UnconnectedPersonalTopTasksRepository();
  late final PersonalTopTasksController _controller =
      PersonalTopTasksController(repository: _repository);
  late final PersonalTopTaskPickerController _picker =
      PersonalTopTaskPickerController(repository: _repository);
  late final Listenable _repaint = Listenable.merge(<Listenable>[
    _controller,
    _picker,
  ]);

  /// 数据区重试走页面框架的刷新协调（与下拉刷新同一指示、同一请求合并）。
  final GlobalKey<FieldPageFrameState> _frameKey =
      GlobalKey<FieldPageFrameState>();

  bool _requestedInitialLoad = false;

  /// 视图栏子路由的返回守卫；页面本身不在子路由页里，系统返回需要它代管。
  FieldCalendarFaceBackController? _backController;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _backController = FieldCalendarFaceBackScope.maybeOf(context);
    _syncBackHandler();
    final bool visible = FieldPageVisibilityScope.isPageVisible(context);
    _controller.setVisible(visible);
    _picker.setVisible(visible && _controller.isPickerOpen);
    if (visible && !_requestedInitialLoad) {
      _requestedInitialLoad = true;
      unawaited(_controller.loadInitialIfNeeded());
    }
  }

  /// 选择列表是页内模式：打开时系统返回必须交给页面「取消」，不能 pop 整页。
  void _syncBackHandler() {
    final FieldCalendarFaceBackController? controller = _backController;
    if (controller == null) return;
    if (_controller.isPickerOpen) {
      controller.setHandler(canPop: false, onBlocked: _cancelPicker);
    } else {
      controller.clearHandler();
    }
  }

  @override
  void dispose() {
    _picker.dispose();
    _controller.dispose();
    super.dispose();
  }

  /// 打开任务完整详情。
  ///
  /// 详情是**根 Navigator 上的 overlay 路由**（`/task/:id`）：必须用 `push` 打开。
  /// `go('/task/x')` 会把整个匹配列表换成只剩详情页 → 外壳与各栏 Navigator 全部销毁，
  /// 本面未保存的名单草稿与顺序随之丢失（见 `frontend--field-navigation` 契约
  /// 「overlay 路由必须用 push（不是 go）」）。
  ///
  /// 优先级：外壳动作 `FieldPageActions.openTaskDetail`（内部 push，推荐）→
  /// 嵌入方显式注入的 [openTaskDetail]（独立控件测试／自定义外壳）→
  /// 当前仍在路由环境内则 `context.push` 保留来源页 → 都没有时如实提示入口不可用。
  void _openTaskDetail(String taskId) {
    final FieldPageActions? actions = FieldPageActions.maybeOf(context);
    if (actions != null) {
      actions.openTaskDetail(taskId);
      return;
    }
    final ValueChanged<String>? injected = widget.openTaskDetail;
    if (injected != null) {
      injected(taskId);
      return;
    }
    if (GoRouter.maybeOf(context) != null) {
      context.push(FieldRoutes.taskDetailPath(taskId));
      return;
    }
    ScaffoldMessenger.maybeOf(context)
        ?.showSnackBar(const SnackBar(content: Text('任务详情暂时无法打开，请稍后重试。')));
  }

  Future<void> _openPicker() async {
    _controller.openPicker();
    _picker.beginSession(_controller.draft);
    _picker.setVisible(_controller.isVisible);
    _syncBackHandler();
    await _picker.pages.loadInitialIfNeeded();
  }

  void _cancelPicker() {
    _picker.endSession();
    _picker.setVisible(false);
    _controller.closePicker();
    _syncBackHandler();
    _controller.announce('已取消选择：名单与顺序保持进入选择前的内容。');
  }

  void _confirmPicker() {
    final List<PersonalTopTaskSummary> selected = _picker
        .buildConfirmedSelection();
    _picker.endSession();
    _picker.setVisible(false);
    _controller.applySelection(selected);
    _controller.closePicker();
    _syncBackHandler();
  }

  Future<void> _refreshCurrent() {
    if (_controller.isPickerOpen) {
      return _picker.pages.refresh();
    }
    return _controller.refresh();
  }

  /// 页眉「返回视图」：有视图栏子路由栈时 pop 回原 `/calendar`；深链直达
  /// 没有可弹栈时明确回到视图栏根，绝不留在十大任务页或跳到首页。
  void _returnToView() {
    final GoRouter? router = GoRouter.maybeOf(context);
    if (router != null) {
      if (router.canPop()) {
        router.pop();
      } else {
        router.go(FieldRoutes.calendar);
      }
      return;
    }
    Navigator.maybeOf(context)?.maybePop();
  }

  /// 生产路径使用独立的「返回视图」动作；旧独立控件测试若仍包在日志面
  /// 作用域里，则保留原来的回落动作。既没有外壳也没有路由时，没有可执行的
  /// 返回目标，不显示死按钮。
  List<HeaderAction> _headerActions(BuildContext context) {
    if (FieldJournalFaceScope.maybeFaceOf(context) != null) {
      return journalFaceHeaderActions(context);
    }
    if (GoRouter.maybeOf(context) == null) {
      return const <HeaderAction>[];
    }
    return <HeaderAction>[
      HeaderAction(
        glyph: PaperGlyph.back,
        semanticLabel: '返回视图',
        label: '返回',
        tooltip: '返回视图',
        onPressed: _returnToView,
      ),
    ];
  }

  /// 数据区失败重试：与下拉刷新复用同一刷新协调。
  void _retryRegion() {
    final FieldPageFrameState? frame = _frameKey.currentState;
    if (frame == null) {
      unawaited(_refreshCurrent());
      return;
    }
    unawaited(frame.retry());
  }

  bool _isDeniedFailure(Object? error) =>
      error is PersonalTopTasksFailure && error.isDenied;

  /// 名单区（非选择列表）的读取阶段。
  AsyncPhase get _listPhase {
    switch (_controller.phase) {
      case PersonalTopTasksPhase.loading:
        return AsyncPhase.loading;
      case PersonalTopTasksPhase.ready:
        // 编辑空名单时不能落回空态面板：那样会把同一滚动区里的「添加任务」
        // 虚线条目也一起换掉，用户就无法从空名单进入选择流程。
        if (_controller.isEditing) {
          return AsyncPhase.ready;
        }
        return _controller.draft.isEmpty ? AsyncPhase.empty : AsyncPhase.ready;
      case PersonalTopTasksPhase.failed:
        return AsyncPhase.failed;
      case PersonalTopTasksPhase.denied:
        return AsyncPhase.denied;
    }
  }

  /// 选择列表的读取阶段：候选为空/失败按其真实原因呈现，不落成空名单。
  AsyncPhase get _pickerPhase {
    if (_picker.isInitialLoading) {
      return AsyncPhase.loading;
    }
    final Object? error = _picker.loadError;
    if (error != null && _picker.candidates.isEmpty) {
      return _isDeniedFailure(error) ? AsyncPhase.denied : AsyncPhase.failed;
    }
    if (_picker.candidates.isEmpty) {
      return AsyncPhase.empty;
    }
    return AsyncPhase.ready;
  }

  String? get _listErrorMessage => _controller.loadErrorMessage;

  String? get _pickerErrorMessage {
    final Object? error = _picker.loadError;
    if (error is PersonalTopTasksFailure) {
      return error.message;
    }
    if (error != null) {
      return '读取失败，请重试。';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _repaint,
      builder: (BuildContext context, Widget? child) {
        final returnActions = _headerActions(context);
        return PopScope<Object?>(
          // 任务选择列表是页内模式：系统返回等同「取消」，退回编辑页且不改草稿。
          canPop: !_controller.isPickerOpen,
          onPopInvokedWithResult: (bool didPop, Object? result) {
            if (didPop || !_controller.isPickerOpen) {
              return;
            }
            _cancelPicker();
          },
          child: FieldPageFrame(
            artMotif: CheerfulMotif.checklist,
            key: _frameKey,
            // 页眉只保留正常高度的 PageHeader：不放栏目重复标题、分割线或刷新；
            // 「返回视图」动作固定在这里，滚动正文不会把它带走。
            header: PageHeader(
              leadingAction: returnActions.isEmpty ? null : returnActions.first,
              automaticallyImplyLeading: false,
            ),
            isVisible: _controller.isVisible,
            padding: const EdgeInsets.all(AppSpace.fieldPage),
            onRefresh: _refreshCurrent,
            child: _content(),
          ),
        );
      },
    );
  }

  /// 正文：数据区在上、动作行在下。
  ///
  /// 动作行**不放进** `AsyncRegion`：任务选择列表读取中、为空或失败时，
  /// 「取消 / 确认选择」仍必须可用（取消返回是规格要求的返回路径）。
  Widget _content() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Expanded(child: _dataRegion()),
        const SizedBox(height: AppSpace.xs),
        _announcementRegion(),
        _actions(),
      ],
    );
  }

  Widget _dataRegion() {
    if (_controller.isPickerOpen) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _sectionHeader(),
          const SizedBox(height: AppSpace.sm),
          Expanded(
            child: AsyncRegion(
              phase: _pickerPhase,
              onRetry: _retryRegion,
              loadingLabel: '正在读取可选任务',
              emptyTitle: '没有可选择的任务',
              errorTitle: '候选读取失败',
              errorMessage: _pickerErrorMessage ?? '读取失败，请重试。',
              deniedTitle: '没有访问权限',
              deniedMessage: _pickerErrorMessage ?? '没有访问该名单的权限。',
              child: PersonalTopTasksPickerView(
                picker: _picker,
                isVisible: _controller.isVisible,
              ),
            ),
          ),
        ],
      );
    }

    return AsyncRegion(
      phase: _listPhase,
      illustratedEmpty: true,
      onRetry: _retryRegion,
      loadingLabel: '正在读取个人十大任务',
      emptyTitle: '还没有个人十大任务',
      emptyMessage:
          '从本人有效关联且可查看的任务中选择，最多 '
          '$kPersonalTopTasksMaxCount 项。',
      errorTitle: '读取失败',
      errorMessage: _listErrorMessage ?? '读取失败，请重试。',
      deniedTitle: '没有访问权限',
      deniedMessage: _listErrorMessage ?? '没有访问该名单的权限。',
      child: _readyContent(),
    );
  }

  /// 有内容时的正文：区块上下文 + 单一纵向滚动区。
  ///
  /// 注意：不传 `AsyncRegion.isRefreshing` —— 该分支会把滚动内容放进无 `Expanded`
  /// 的 Column，纵向可滚动内容拿到无界高度会抛
  /// 「Vertical viewport was given unbounded height」；刷新中的轻量反馈由
  /// `FieldPageFrame`/`PullToRefresh` 的公共指示提供（下拉与数据区重试同一指示）。
  Widget _readyContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _sectionHeader(),
        const SizedBox(height: AppSpace.sm),
        Expanded(
          child: KeyedSubtree(
            key: const Key('personal-top-tasks-list-region'),
            child: PersonalTopTasksList(
              controller: _controller,
              onOpenDetail: _openTaskDetail,
              onAddTask: _openPicker,
            ),
          ),
        ),
      ],
    );
  }

  Widget _sectionHeader() {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    final bool pickerOpen = _controller.isPickerOpen;
    final String title = pickerOpen ? '选择任务' : '个人十大任务';
    final String count = pickerOpen
        ? '已选 ${_picker.selectedCount}/$kPersonalTopTasksMaxCount'
        : PersonalTopTasksSelectionRules.countLabel(_controller.draftCount);
    final String? notice = pickerOpen
        ? _picker.limitMessage
        : (_controller.actionErrorMessage ?? _controller.refreshErrorMessage);
    final String? unsavedHint = !pickerOpen && _controller.isDirty
        ? '有未保存的顺序：保存后才会生效。'
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        PaperSectionTitle(title, trailing: Text(count, style: text.dense)),
        if (unsavedHint != null)
          Text(
            unsavedHint,
            key: const Key('personal-top-tasks-unsaved-hint'),
            style: text.dense,
          ),
        if (notice != null)
          Text(
            notice,
            key: const Key('personal-top-tasks-notice'),
            style: text.dense.copyWith(color: colors.danger),
          ),
      ],
    );
  }

  /// 拖动、移出、确认、保存的播报走零高度实时区：不改变名单区域高度。
  Widget _announcementRegion() {
    return Semantics(
      liveRegion: true,
      label: _controller.announcement,
      child: const SizedBox.shrink(),
    );
  }

  Widget _actions() {
    if (_controller.isPickerOpen) {
      return Row(
        children: <Widget>[
          Expanded(
            child: PaperButton(
              key: const Key('personal-top-tasks-picker-cancel'),
              label: '取消',
              variant: PaperButtonVariant.secondary,
              expand: true,
              onPressed: _cancelPicker,
            ),
          ),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: PaperButton(
              key: const Key('personal-top-tasks-picker-confirm'),
              label: '确认选择',
              icon: PaperGlyph.check,
              expand: true,
              onPressed: _confirmPicker,
            ),
          ),
        ],
      );
    }

    if (!_controller.isEditing) {
      // 名单还没读到（读取中 / 失败 / 无权限）时不进入编辑：避免在空草稿上误操作。
      final bool canEdit =
          _listPhase == AsyncPhase.ready || _listPhase == AsyncPhase.empty;
      return PaperButton(
        key: const Key('personal-top-tasks-edit'),
        label: '编辑名单',
        icon: PaperGlyph.edit,
        expand: true,
        onPressed: canEdit ? _controller.enterEdit : null,
      );
    }

    final FutureOr<void> Function()? saveAction = _controller.canSave
        ? _controller.save
        : null;
    // 「添加任务」属于已选名单滚动区的末尾条目，不再是页底固定按钮：
    // 保存/取消仍固定可见、可操作，不随名单滚动消失。
    return Row(
      children: <Widget>[
        Expanded(
          child: PaperButton(
            key: const Key('personal-top-tasks-cancel-edit'),
            label: '取消编辑',
            variant: PaperButtonVariant.secondary,
            expand: true,
            onPressed: _controller.exitEdit,
          ),
        ),
        const SizedBox(width: AppSpace.sm),
        Expanded(
          child: PaperButton(
            key: const Key('personal-top-tasks-save'),
            label: '保存名单',
            icon: PaperGlyph.save,
            expand: true,
            onPressed: saveAction,
          ),
        ),
      ],
    );
  }
}
