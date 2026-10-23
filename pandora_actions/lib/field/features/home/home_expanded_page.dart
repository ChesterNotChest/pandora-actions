import 'dart:async';

import 'package:flutter/material.dart';
import 'package:pandora_actions/core/auth/auth_session_controller.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import '../../../core/auth/session_gate.dart';
import '../../navigation/field_page_dependencies.dart';
import '../../pages/field_task_detail_page.dart';
import '../journal/ui/journal_read_page.dart';
import 'home_controller.dart';
import 'home_models.dart';
import 'home_repository.dart';
import 'home_tiles.dart';

/// 独立导航层：始终复用同一板块查询，不扩大为全量任务。
class HomeExpandedPage extends StatefulWidget {
  const HomeExpandedPage({
    super.key,
    required this.section,
    required this.repository,
    required this.clock,
    this.onOpenTask,
  });
  final HomeSectionId section;
  final FieldHomeRepository repository;
  final FieldHomeClock clock;
  final void Function(HomeTaskSummary task)? onOpenTask;
  @override
  State<HomeExpandedPage> createState() => _HomeExpandedPageState();
}

class _HomeExpandedPageState extends State<HomeExpandedPage>
    with WidgetsBindingObserver {
  late final FieldHomeController _controller = FieldHomeController(
    repository: widget.repository,
    clock: widget.clock,
  );
  final ScrollController _scroll = ScrollController();
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_controller.retry(widget.section));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_controller.retry(widget.section));
    }
  }

  Future<void> _task(HomeTaskSummary task) async {
    if (widget.onOpenTask != null) {
      widget.onOpenTask!(task);
      return;
    }
    final deps = FieldPageDependencies.of(context);
    final session = deps.sessionController;
    await Navigator.of(context, rootNavigator: true).push<void>(
      MaterialPageRoute(
        builder: (detailContext) {
          final page = FieldTaskDetailPage(
            taskId: task.id,
            repository: deps.taskDetailRepository,
            assigneeDirectory: deps.assigneeDirectory,
            onBack: () => Navigator.of(detailContext).pop(),
          );
          final Widget content = session == null
              ? page
              : SessionGate(controller: session, child: page);
          return FieldPageDependenciesScope(
            dependencies: deps,
            // 详情同样压在外壳之外的根 Navigator 上；显式重放同一依赖、
            // SessionGate 与用户变更时的 route 关闭边界。
            child: session == null
                ? content
                : SessionBoundRoute(controller: session, child: content),
          );
        },
      ),
    );
    if (mounted) await _controller.retry(widget.section);
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    builder: (context, _) {
      final state = _controller.stateOf(widget.section);
      if (widget.section == HomeSectionId.recentJournals &&
          _controller.recentJournals.items.isNotEmpty) {
        final journal = _controller.recentJournals.items.single;
        return JournalReadPage(
          key: ValueKey(journal.id),
          journalId: journal.id,
          repository: FieldPageDependencies.of(context).journalRepository,
          pageTitle: widget.section.title,
        );
      }
      final items = switch (widget.section) {
        HomeSectionId.companyGoals => [
          for (final goal in _controller.companyGoals.items)
            HomeGoalTile(goal: goal, contentPadding: const EdgeInsets.all(16)),
        ],
        HomeSectionId.companyTasks => [
          for (final task in _controller.companyTasks.items)
            HomeTaskTile(
              task: task,
              expanded: true,
              onOpen: () => _task(task),
              contentPadding: const EdgeInsets.all(16),
            ),
        ],
        HomeSectionId.myRelatedTasks => [
          for (final task in _controller.myRelatedTasks.items)
            HomeTaskTile(
              task: task,
              expanded: true,
              onOpen: () => _task(task),
              contentPadding: const EdgeInsets.all(16),
            ),
        ],
        HomeSectionId.recentJournals => <Widget>[],
      };
      return FieldPageFrame(
        onVisibilityChanged: (visible) => scheduleMicrotask(() {
          if (mounted) _controller.setVisible(visible, only: widget.section);
        }),
        header: PageHeader(
          contextLabel: widget.section.title,
          showBack: true,
          onBack: () => Navigator.of(context).pop(),
        ),
        onRefresh: () => _controller.retry(widget.section),
        child: _ExpandedRegion(
          phase: switch (state.status) {
            HomeSectionStatus.idle ||
            HomeSectionStatus.loading => AsyncPhase.loading,
            HomeSectionStatus.empty => AsyncPhase.empty,
            HomeSectionStatus.failed => AsyncPhase.failed,
            HomeSectionStatus.denied => AsyncPhase.denied,
            HomeSectionStatus.ready => AsyncPhase.ready,
          },
          emptyTitle: widget.section.emptyTitle,
          emptyMessage: widget.section.emptyMessage,
          errorMessage: state.errorMessage,
          onRetry: () => _controller.retry(widget.section),
          child: ListView(
            padding: const EdgeInsets.all(16),
            key: PageStorageKey(widget.section),
            controller: _scroll,
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              if (state.refreshFailed) const Text('本次刷新失败，以下为上次读取的内容。'),
              for (var i = 0; i < items.length; i++)
                Padding(
                  padding: EdgeInsets.only(
                    bottom: i == items.length - 1 ? 0 : 12,
                  ),
                  child: items[i],
                ),
            ],
          ),
        ),
      );
    },
  );
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _scroll.dispose();
    _controller.dispose();
    super.dispose();
  }
}

class _ExpandedRegion extends StatelessWidget {
  const _ExpandedRegion({
    required this.phase,
    required this.emptyTitle,
    required this.emptyMessage,
    required this.errorMessage,
    required this.onRetry,
    required this.child,
  });
  final AsyncPhase phase;
  final String emptyTitle, emptyMessage;
  final String? errorMessage;
  final VoidCallback onRetry;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final region = AsyncRegion(
      phase: phase,
      emptyTitle: emptyTitle,
      emptyMessage: emptyMessage,
      errorMessage: errorMessage,
      onRetry: onRetry,
      child: child,
    );
    return phase == AsyncPhase.ready
        ? region
        : SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: region,
          );
  }
}

/// 外层原生 route 的会话边界：用户在 route 打开期间退出或切换账号时，
/// 关闭外层 route，不能只在 SessionGate 里换成登录页再让旧 child 复活。
class SessionBoundRoute extends StatefulWidget {
  const SessionBoundRoute({
    super.key,
    required this.controller,
    required this.child,
  });

  final AuthSessionController controller;
  final Widget child;

  @override
  State<SessionBoundRoute> createState() => _SessionBoundRouteState();
}

class _SessionBoundRouteState extends State<SessionBoundRoute> {
  String? _initialUserId;
  bool _scheduled = false;

  String? get _userId => widget.controller.state.session?.user.id;

  @override
  void initState() {
    super.initState();
    _initialUserId = _userId;
    widget.controller.addListener(_onSessionChanged);
  }

  void _onSessionChanged() {
    if (!mounted || _scheduled) return;
    final String? current = _userId;
    if (current != null && current == _initialUserId) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final NavigatorState navigator = Navigator.of(
        context,
        rootNavigator: true,
      );
      if (navigator.canPop()) {
        navigator.popUntil((route) => route.isFirst);
      }
    });
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onSessionChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
