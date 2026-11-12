import 'dart:async';

import 'package:flutter/material.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import '../../../core/auth/session_gate.dart';
import '../../navigation/field_page_dependencies.dart';
import '../../navigation/session_bound_route.dart';
import '../../pages/field_task_detail_page.dart';
import 'home_controller.dart';
import 'home_models.dart';
import 'home_repository.dart';
import 'home_tiles.dart';

/// 首页顶部公司板块的全屏展开页。
///
/// 只承载公司十大目标与公司十大重要事项；不展开个人任务或日志。展开页与
/// 详情位于同一根 Navigator 栈，push 前捕获真实依赖并重放会话门与绑定边界。
class HomeExpandedPage extends StatefulWidget {
  const HomeExpandedPage({
    super.key,
    required this.section,
    required this.repository,
    this.clock,
    this.onOpenTask,
  });

  final HomeSectionId section;
  final FieldHomeRepository repository;
  final FieldHomeClock? clock;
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
            child: session == null
                ? content
                : SessionBoundRoute(controller: session, child: content),
          );
        },
      ),
    );
    if (!mounted) return;
    // 详情 pop 后 FieldPageFrame 的可见性通知排到帧末；若直接 retry，
    // controller 仍是 hidden，retry 会提前返回，列表停在详情打开前的快照。
    _controller.setVisible(true);
    await _controller.retry(widget.section);
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    builder: (BuildContext context, Widget? _) {
      final HomeSectionState<Object?> state = _controller.stateOf(
        widget.section,
      );
      final List<Widget> items = switch (widget.section) {
        HomeSectionId.companyGoals => <Widget>[
          // 事件纪详情：按配置顺序标序号，超两行的条目默认折叠可展开。
          for (int i = 0; i < _controller.companyGoals.items.length; i++)
            NumberedGoalTile(
              goal: _controller.companyGoals.items[i],
              ordinal: i + 1,
              contentPadding: const EdgeInsets.all(16),
            ),
        ],
        HomeSectionId.companyTasks => <Widget>[
          for (final HomeTaskSummary task in _controller.companyTasks.items)
            HomeTaskTile(
              task: task,
              expanded: true,
              onOpen: () => _task(task),
              contentPadding: const EdgeInsets.all(16),
            ),
        ],
      };
      return FieldPageFrame(
        onVisibilityChanged: (bool visible) => scheduleMicrotask(() {
          if (mounted) _controller.setVisible(visible);
        }),
        header: PageHeader(
          contextLabel: widget.section.title,
          showBack: true,
          onBack: () => Navigator.of(context).maybePop(),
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
            children: <Widget>[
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
  final String emptyTitle;
  final String emptyMessage;
  final String? errorMessage;
  final VoidCallback onRetry;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final Widget region = AsyncRegion(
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
