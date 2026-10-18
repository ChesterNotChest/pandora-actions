import 'dart:async';

import 'package:flutter/material.dart';

import 'package:pandora_actions/admin/shell/admin_session.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import 'goal_archive_controller.dart';
import 'goal_archive_full_text.dart';
import 'goal_archive_models.dart';
import 'goal_archive_repository.dart';
import 'goal_archive_texts.dart';

/// 归档目标页的呈现层：页眉（返回 + 真实上下文）、只读摘要、异步区域与分页列表。
///
/// 只读：这里不存在编辑、删除或恢复为进行中的入口，也不写任何状态。
class GoalArchiveView extends StatefulWidget {
  const GoalArchiveView({super.key, required this.controller, this.onBack});

  final GoalArchiveController controller;

  /// 返回目标管理页的动作；为空时按「栈可回退则 pop」。
  final VoidCallback? onBack;

  @override
  State<GoalArchiveView> createState() => _GoalArchiveViewState();
}

class _GoalArchiveViewState extends State<GoalArchiveView> {
  final ScrollController _scroll = ScrollController();

  GoalArchiveController get _controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onControllerChanged);
    _scroll.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_controller.loadInitial());
    });
  }

  @override
  void didUpdateWidget(GoalArchiveView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onControllerChanged);
      widget.controller.addListener(_onControllerChanged);
      unawaited(widget.controller.loadInitial());
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_onControllerChanged);
    _scroll.removeListener(_onScroll);
    _scroll.dispose();
    super.dispose();
  }

  void _onControllerChanged() {
    if (!mounted) return;
    setState(() {});
    // 准入拒绝要按外壳协议上报（由外壳清除管理端登录态），不在本页自行处理会话。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _reportAdmissionDenialIfNeeded();
    });
    // 首屏数据不足以覆盖可见范围时，按视口需求继续加载（不猜末页）。
    WidgetsBinding.instance.addPostFrameCallback((_) => _prefetchIfNeeded());
  }

  GoalArchiveFailure? _reportedAdmissionDenial;

  /// 已认证但职位不再具备管理端准入：上报给外壳（`AdminSessionScope`），
  /// 由外壳统一清除管理端登录态并返回登录页。普通业务权限不足不上报。
  void _reportAdmissionDenialIfNeeded() {
    final GoalArchiveFailure? failure = _controller.failure;
    if (failure == null ||
        failure.kind != GoalArchiveFailureKind.adminAdmissionDenied) {
      return;
    }
    if (identical(failure, _reportedAdmissionDenial)) return;
    _reportedAdmissionDenial = failure;
    AdminSessionScope.reportAdmissionDenied(
      context,
      AdminDenialReason.downgradedToEmployee,
    );
  }

  void _onScroll() => _prefetchIfNeeded();

  void _prefetchIfNeeded() {
    if (!mounted || !_scroll.hasClients) return;
    final ScrollPosition position = _scroll.position;
    _controller.onViewportChanged(
      scrollOffset: position.pixels,
      viewportExtent: position.viewportDimension,
      // 已加载内容的总高度 = 可滚动范围 + 一屏高度；控制器据此算「视口底边到已加载末尾」的距离。
      loadedExtent: position.maxScrollExtent + position.viewportDimension,
    );
  }

  bool get _canGoBack {
    if (widget.onBack != null) return true;
    final NavigatorState? navigator = Navigator.maybeOf(context);
    return navigator != null && navigator.canPop();
  }

  void _handleBack() {
    final VoidCallback? onBack = widget.onBack;
    if (onBack != null) {
      onBack();
      return;
    }
    final NavigatorState? navigator = Navigator.maybeOf(context);
    if (navigator != null && navigator.canPop()) navigator.pop();
  }

  AsyncPhase get _asyncPhase {
    switch (_controller.phase) {
      case GoalArchivePhase.idle:
      case GoalArchivePhase.loading:
        return AsyncPhase.loading;
      case GoalArchivePhase.ready:
        return AsyncPhase.ready;
      case GoalArchivePhase.empty:
        return AsyncPhase.empty;
      case GoalArchivePhase.failed:
        return AsyncPhase.failed;
      case GoalArchivePhase.denied:
        return AsyncPhase.denied;
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles styles = AppTheme.text(context);
    final GoalArchiveFailure? failure = _controller.failure;

    // 页面不可见：不呈现加载态，也不保留任何进行中反馈（外壳切回时再读取）。
    if (!_controller.isVisible) {
      return Material(color: colors.paper, child: const SizedBox.shrink());
    }

    return Material(
      color: colors.paper,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          PageHeader(
            contextLabel: GoalArchiveTexts.pageContext,
            showBack: _canGoBack,
            onBack: _canGoBack ? _handleBack : null,
            actions: const <HeaderAction>[],
          ),
          // 工作区边距由外壳 `AdminWorkArea(padding 24)` 统一提供，页面不再加第二层边距。
          Expanded(
            child: AsyncRegion(
              phase: _asyncPhase,
              // 不启用 AsyncRegion 的刷新条：它的 ready+isRefreshing 分支把 child 放进
              // Column，滚动子视图会拿到无界高度。刷新进行中改为列表头内的等价内联提示
              // （同样不遮挡旧内容），见 [_buildListHeader]。
              loadingLabel: '正在读取归档目标',
              emptyTitle: GoalArchiveTexts.emptyTitle,
              emptyMessage: GoalArchiveTexts.emptyMessage,
              errorTitle: GoalArchiveTexts.errorTitle,
              errorMessage: GoalArchiveTexts.failureMessage(failure),
              onRetry: _controller.retry,
              deniedTitle: failure == null
                  ? GoalArchiveTexts.deniedTitle
                  : GoalArchiveTexts.deniedTitleOf(failure.kind),
              deniedMessage: failure == null
                  ? GoalArchiveTexts.deniedMessage
                  : GoalArchiveTexts.deniedMessageOf(failure),
              // 权限/准入被拒同样保留「重新读取」这一读取恢复入口（不是写操作）。
              deniedAction: _recoveryReadButton(),
              onRefreshSemanticsAction: _controller.refresh,
              child: _buildList(colors, styles),
            ),
          ),
        ],
      ),
    );
  }

  /// 失败/拒绝态下的恢复读取入口：本页没有写操作，唯一可恢复的动作就是重新查询。
  Widget _recoveryReadButton() {
    return PaperButton(
      label: GoalArchiveTexts.refreshLabel,
      icon: PaperGlyph.refreshHint,
      variant: PaperButtonVariant.secondary,
      semanticHint: '重新读取归档目标',
      onPressed: _controller.retry,
    );
  }

  Widget _buildList(AppColors colors, AppTextStyles styles) {
    final List<GoalSummary> goals = _controller.items;
    return ListView.builder(
      key: const ValueKey<String>('goal-archive-list'),
      controller: _scroll,
      padding: const EdgeInsets.only(top: AppSpace.xs, bottom: AppSpace.lg),
      itemCount: goals.length + 2,
      itemBuilder: (BuildContext context, int index) {
        if (index == 0) {
          return _buildListHeader(colors, styles);
        }
        final int itemIndex = index - 1;
        if (itemIndex < goals.length) {
          return GoalArchiveRow(
            key: ValueKey<String>(
              'goal-archive-row-${goals[itemIndex].goalId}',
            ),
            goal: goals[itemIndex],
            showTopHairline: itemIndex > 0,
          );
        }
        return PaperListFooter(
          isLoading: _controller.isLoadingMore,
          error: _controller.loadMoreFailure?.description,
          hasMore: _controller.hasMore,
          onRetry: _controller.retry,
          loadingLabel: GoalArchiveTexts.loadingMoreLabel,
          errorLabel: GoalArchiveTexts.loadMoreFailedLabel,
          endLabel: GoalArchiveTexts.endLabel,
        );
      },
    );
  }

  Widget _buildListHeader(AppColors colors, AppTextStyles styles) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(
                GoalArchiveTexts.countSummary(
                  total: _controller.total,
                  loaded: _controller.loadedCount,
                ),
                style: styles.dense,
              ),
              const SizedBox(width: AppSpace.xs),
              _ReadOnlyBadge(colors: colors, styles: styles),
              const Spacer(),
              // 管理端为鼠标键盘语境：刷新入口放在数据区（页眉不放刷新按钮）。
              PaperButton(
                label: GoalArchiveTexts.refreshLabel,
                icon: PaperGlyph.refreshHint,
                variant: PaperButtonVariant.secondary,
                height: 36,
                semanticHint: '重新读取归档目标',
                onPressed: _controller.isRefreshing
                    ? null
                    : _controller.refresh,
              ),
            ],
          ),
          // 刷新进行中只给轻量提示；本页不保留上一次结果，失败时列表会被失败态整体替换。
          if (_controller.isRefreshing)
            Padding(
              padding: const EdgeInsets.only(top: AppSpace.xs),
              child: Semantics(
                liveRegion: true,
                label: '正在重新读取归档目标',
                child: Text(
                  GoalArchiveTexts.refreshingLabel,
                  style: styles.dense,
                ),
              ),
            ),
          const SizedBox(height: AppSpace.sm),
          _ColumnHeader(styles: styles),
        ],
      ),
    );
  }
}

/// 只读标记：本页不提供编辑、删除或恢复。颜色不单独表意（有明确文字）。
class _ReadOnlyBadge extends StatelessWidget {
  const _ReadOnlyBadge({required this.colors, required this.styles});

  final AppColors colors;
  final AppTextStyles styles;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.xs,
        vertical: AppSpace.xxs,
      ),
      decoration: BoxDecoration(
        color: colors.butter,
        borderRadius: AppRadius.chipBorder,
        border: Border.all(color: colors.hairline, width: AppStroke.hair),
      ),
      child: Text(GoalArchiveTexts.readOnlyBadge, style: styles.nav),
    );
  }
}

/// 宽屏下的列头（目标原文 / 创建者 / 最近编辑）；窄屏不显示，改为行内标注。
class _ColumnHeader extends StatelessWidget {
  const _ColumnHeader({required this.styles});

  final AppTextStyles styles;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        if (constraints.maxWidth < GoalArchiveRow.narrowBreakpoint) {
          return const SizedBox.shrink();
        }
        return Row(
          children: <Widget>[
            Expanded(
              child: Text(GoalArchiveTexts.columnText, style: styles.nav),
            ),
            const SizedBox(width: AppSpace.md),
            SizedBox(
              width: GoalArchiveRow.creatorWidth,
              child: Text(GoalArchiveTexts.columnCreator, style: styles.nav),
            ),
            const SizedBox(width: AppSpace.md),
            SizedBox(
              width: GoalArchiveRow.editedAtWidth,
              child: Text(GoalArchiveTexts.columnEditedAt, style: styles.nav),
            ),
          ],
        );
      },
    );
  }
}

/// 一行归档目标摘要：目标原文（完整阅读入口）、创建者、最近编辑时间。
///
/// 没有任何写操作入口（编辑 / 删除 / 恢复都不存在）。
class GoalArchiveRow extends StatelessWidget {
  const GoalArchiveRow({
    super.key,
    required this.goal,
    this.showTopHairline = false,
  });

  /// 窄于该宽度时同一行改为纵向堆叠，字段不隐藏。
  static const double narrowBreakpoint = 640;

  static const double creatorWidth = 160;

  static const double editedAtWidth = 190;

  final GoalSummary goal;

  /// 行首轻分隔线（普通列表分隔用较轻的视觉重量）。
  final bool showTopHairline;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles styles = AppTheme.text(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (showTopHairline)
          Container(height: AppStroke.hair, color: colors.hairline),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              if (constraints.maxWidth < narrowBreakpoint) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    AdminOverflowText(text: goal.text, style: styles.body),
                    const SizedBox(height: AppSpace.xxs),
                    Text(
                      '${GoalArchiveTexts.creatorPrefix}${goal.creator.label}',
                      style: styles.dense,
                    ),
                    Text(
                      '${GoalArchiveTexts.editedAtPrefix}${AppDate.day(goal.lastEditedAt)}',
                      style: styles.dense,
                    ),
                  ],
                );
              }
              return Row(
                children: <Widget>[
                  Expanded(
                    child: AdminOverflowText(
                      text: goal.text,
                      style: styles.body,
                    ),
                  ),
                  const SizedBox(width: AppSpace.md),
                  SizedBox(
                    width: creatorWidth,
                    child: AdminOverflowText(
                      text: goal.creator.label,
                      style: styles.body,
                    ),
                  ),
                  const SizedBox(width: AppSpace.md),
                  SizedBox(
                    width: editedAtWidth,
                    child: Text(
                      AppDate.day(goal.lastEditedAt),
                      style: styles.dense,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}
