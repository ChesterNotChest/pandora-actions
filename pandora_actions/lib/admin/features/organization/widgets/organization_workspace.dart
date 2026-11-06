import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:pandora_actions/core/auth/auth.dart' show AuthSessionController;
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/runtime/runtime.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import '../organization_controller.dart';
import '../organization_failure.dart';
import 'organization_common.dart';
import 'organization_detail_panel.dart';
import 'organization_dialogs.dart';
import 'organization_tree_panel.dart';

/// 组织架构工作区：身份与维护范围说明 + 数据区状态 + 组织树/详情的主从布局。
///
/// 布局契约（`frontend--admin-organization` Requirement 2）：
/// - 可用宽度足够时组织树与所选节点详情并排；
/// - 宽度不足或文字放大时改为上下堆叠，所选节点与浏览位置保留；
/// - 只有两栏（浏览 + 一个连贯的详情/操作承载区），不出现第三个窄栏；
/// - 内容超过可用高度时在各自承载区内滚动，关键操作固定在详情区底部可访问。
///
/// 工作区外边距由管理端外壳的 `AdminWorkArea`（24 逻辑像素）提供，本页不再叠加。
class OrganizationWorkspace extends StatefulWidget {
  const OrganizationWorkspace({
    super.key,
    required this.controller,
    this.onOpenPersonnel,
    this.onReturn,
    this.returnLabel = '返回人员详情',
  });

  final AdminOrganizationController controller;

  /// 从成员行进入人员详情；返回后页面负责刷新组织关系。
  final Future<void> Function(String userId)? onOpenPersonnel;

  /// 从人员详情进入时提供明确可点击的返回动作。
  final VoidCallback? onReturn;
  final String returnLabel;

  /// 并排布局所需的最小可用宽度（低于它改为上下堆叠）。
  static const double sideBySideMinWidth = 820;

  /// 文字放大超过该倍数时改为上下堆叠，避免压窄表单或裁切按钮。
  static const double stackedTextScale = 1.3;

  /// 并排布局中的组织树栏宽度。
  static const double treePaneWidth = 500;

  /// 上下堆叠时每个面板的最小高度。低于该高度时整页纵向滚动，
  /// 而不是把组织树和详情各压成一条窄缝。
  static const double stackedPanelMinHeight = 300;

  /// 上下堆叠时单个面板的最大高度，避免超高层窗口里一屏只看到一个面板。
  static const double stackedPanelMaxHeight = 560;

  /// 堆叠区域低于该高度时才启用整页滚动。1024×768、1.0/1.3 字号下
  /// 仍保持原 1:1 分栏，避免滚动改变既有键盘/指针操作路径。
  static const double stackedScrollMinBodyHeight = 400;

  @override
  State<OrganizationWorkspace> createState() => _OrganizationWorkspaceState();
}

class _OrganizationWorkspaceState extends State<OrganizationWorkspace> {
  AppFailure? _reportedFailure;
  AuthSessionController? _session;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_reportSessionRelevantFailure);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 依赖只在构建阶段登记；监听回调里不再查找 InheritedWidget。
    _session = RuntimeScope.maybeOf(context)?.session;
  }

  @override
  void didUpdateWidget(covariant OrganizationWorkspace oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.controller, widget.controller)) {
      oldWidget.controller.removeListener(_reportSessionRelevantFailure);
      widget.controller.addListener(_reportSessionRelevantFailure);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_reportSessionRelevantFailure);
    super.dispose();
  }

  /// 凭据失效与管理端准入被拒交给会话控制器统一处理
  /// （`frontend--client-entrypoints` §4：401 与管理端准入拒绝由会话层清态，
  /// 其它失败只展示、不登出）。没有 `RuntimeScope`（例如独立控件测试）时按无操作处理。
  void _reportSessionRelevantFailure() {
    final failure =
        widget.controller.actionFailure ??
        widget.controller.refreshFailure ??
        widget.controller.loadFailure;
    if (failure == null || identical(failure, _reportedFailure)) return;
    _reportedFailure = failure;
    if (!OrganizationFailures.requiresSessionHandling(failure)) return;
    final session = _session;
    if (session == null) return;
    unawaited(session.handleFailure(failure));
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final hasBanners =
            widget.controller.refreshFailure != null ||
            widget.controller.actionFailure != null ||
            widget.controller.actionMessage != null;
        return Column(
          key: OrganizationKeys.workspace,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _ScopeBar(
              controller: widget.controller,
              onReturn: widget.onReturn,
              returnLabel: widget.returnLabel,
            ),
            if (hasBanners) ...[
              const SizedBox(height: AppSpace.sm),
              _FeedbackBanners(controller: widget.controller),
            ],
            const SizedBox(height: AppSpace.sm),
            Expanded(
              child: _WorkspaceBody(
                controller: widget.controller,
                onOpenPersonnel: widget.onOpenPersonnel,
              ),
            ),
          ],
        );
      },
    );
  }
}

/// 数据区：读取/空/失败/权限各自如实呈现，就绪时为主从布局。
///
/// 就绪阶段不由 `AsyncRegion` 包裹：它的刷新中分支会把内容放进无界 `Column`，
/// 与本页“两栏各自区内滚动”的有界布局冲突。刷新中提示在这里按同一语义给出
/// （轻量、不遮旧内容、不把旧数据标为已更新）。
class _WorkspaceBody extends StatelessWidget {
  const _WorkspaceBody({required this.controller, this.onOpenPersonnel});

  final AdminOrganizationController controller;
  final Future<void> Function(String userId)? onOpenPersonnel;

  @override
  Widget build(BuildContext context) {
    final canCreateDepartment = controller.policy?.canCreateDepartment ?? false;
    if (controller.phase == AsyncPhase.ready) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (controller.isRefreshing) const _RefreshingLine(),
          Expanded(
            child: _MasterDetail(
              controller: controller,
              onOpenPersonnel: onOpenPersonnel,
            ),
          ),
        ],
      );
    }
    final Widget state = AsyncRegion(
      phase: controller.phase,
      loadingLabel: '正在加载组织架构',
      errorTitle: '组织架构加载失败',
      errorMessage: controller.loadFailure?.userMessage,
      onRetry: controller.retry,
      deniedTitle: '没有访问组织架构的权限',
      deniedMessage: controller.loadFailure?.userMessage,
      emptyTitle: '当前没有部门',
      emptyMessage: null,
      emptyAction: canCreateDepartment
          ? PaperButton(
              key: OrganizationKeys.emptyCreateDepartment,
              label: '新建部门',
              icon: PaperGlyph.plus,
              // 打开对话框的动作不返回 Future：否则 PaperButton 会在对话框打开期间
              // 一直停留在提交中（进度动画永不结束）。
              onPressed: () =>
                  unawaited(showCreateDepartmentDialog(context, controller)),
            )
          : null,
      onRefreshSemanticsAction: controller.refresh,
    );
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        // 空态/失败态的固定面板在矮窗口、2 倍字号下也会超过可用高度；
        // 与主从布局一样改为可滚动，保证说明与动作都可达。
        if (!constraints.hasBoundedHeight ||
            constraints.maxHeight >=
                OrganizationWorkspace.stackedScrollMinBodyHeight) {
          return state;
        }
        return SingleChildScrollView(
          key: const Key('org.state.scroll'),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: state,
          ),
        );
      },
    );
  }
}

/// 已有内容时的刷新进行中提示：轻量、不遮挡旧内容。
class _RefreshingLine extends StatelessWidget {
  const _RefreshingLine();

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.colors(context);
    final text = AppTheme.text(context);
    return Semantics(
      liveRegion: true,
      label: '正在刷新组织架构',
      child: Padding(
        padding: const EdgeInsets.only(bottom: AppSpace.xs),
        child: Row(
          children: [
            const SizedBox(
              width: AppSpace.md,
              height: AppSpace.md,
              child: CircularProgressIndicator(strokeWidth: AppStroke.strong),
            ),
            const SizedBox(width: AppSpace.iconText),
            Text(
              '正在刷新组织架构…',
              style: text.dense.copyWith(color: colors.inkMuted),
            ),
          ],
        ),
      ),
    );
  }
}

/// 主从布局：并排或上下堆叠，均由可用宽度与文字缩放决定。
class _MasterDetail extends StatelessWidget {
  const _MasterDetail({required this.controller, this.onOpenPersonnel});

  final AdminOrganizationController controller;
  final Future<void> Function(String userId)? onOpenPersonnel;

  @override
  Widget build(BuildContext context) {
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    return LayoutBuilder(
      builder: (context, constraints) {
        final boundedHeight =
            constraints.hasBoundedHeight && constraints.maxHeight.isFinite;
        final stacked =
            constraints.maxWidth < OrganizationWorkspace.sideBySideMinWidth ||
            textScale > OrganizationWorkspace.stackedTextScale;
        if (stacked) {
          final double available = boundedHeight
              ? constraints.maxHeight
              : math.max(320.0, MediaQuery.sizeOf(context).height * 0.5);
          // 只有矮窗口或文字放大时才让整页滚动。常规 1024×768、1.0/1.3
          // 字号仍按原 1:1 分栏，树节点与详情动作保持既有可达路径。
          if (available < OrganizationWorkspace.stackedScrollMinBodyHeight ||
              textScale > OrganizationWorkspace.stackedTextScale) {
            // 上下堆叠不再把两个面板强行各分一半高度。矮窗口（例如工作区
            // 只有 250 高）里 1:1 会让树头和筛选占满全部高度，列表被压到 0
            // 并盖住筛选。这里给每个面板保留可浏览高度，整页纵向滚动。
            final double panelHeight = math.max(
              OrganizationWorkspace.stackedPanelMinHeight,
              math.min(
                OrganizationWorkspace.stackedPanelMaxHeight,
                available * 0.65,
              ),
            );
            // 固矮堆叠布局下，整页只能有一个滚轮接管者：树面板按内容展开并由
            // 外层页面滚动，详情面板保留自己的固定高度与区内滚动。若让树列表
            // 继续独立滚动，滚轮会停在树里，200% 缩放下详情永远到不了。
            return SingleChildScrollView(
              key: const Key('org.workspace.scroll'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  OrganizationTreePanel(
                    controller: controller,
                    internallyScrollable: false,
                  ),
                  const SizedBox(height: AppSpace.md),
                  SizedBox(
                    height: panelHeight,
                    child: OrganizationDetailPanel(
                      controller: controller,
                      onOpenPersonnel: onOpenPersonnel,
                    ),
                  ),
                ],
              ),
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: OrganizationTreePanel(controller: controller)),
              const SizedBox(height: AppSpace.md),
              Expanded(
                child: OrganizationDetailPanel(
                  controller: controller,
                  onOpenPersonnel: onOpenPersonnel,
                ),
              ),
            ],
          );
        }
        final panels = Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: math.min(
                OrganizationWorkspace.treePaneWidth,
                constraints.maxWidth * 0.42,
              ),
              child: OrganizationTreePanel(controller: controller),
            ),
            const SizedBox(width: AppSpace.lg),
            Expanded(
              child: OrganizationDetailPanel(
                controller: controller,
                onOpenPersonnel: onOpenPersonnel,
              ),
            ),
          ],
        );
        if (boundedHeight) return panels;
        // 宿主若以无界滚动区承载内容：退化为按视口计算的固定高度，
        // 保证区内滚动与主从边界成立，不产生无界约束。
        final height = math.max(320.0, MediaQuery.sizeOf(context).height * 0.5);
        return SizedBox(height: height, child: panels);
      },
    );
  }
}

/// 当前登录身份、组织数量及可执行入口。
class _ScopeBar extends StatelessWidget {
  const _ScopeBar({
    required this.controller,
    this.onReturn,
    this.returnLabel = '返回人员详情',
  });

  final AdminOrganizationController controller;
  final VoidCallback? onReturn;
  final String returnLabel;

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.colors(context);
    final text = AppTheme.text(context);
    final viewer = controller.viewer;
    final policy = controller.policy;
    final snapshot = controller.snapshot;
    final String viewerLabel = viewer == null
        ? '正在加载身份…'
        : '${viewer.displayName} · ${viewer.position.label}';
    final String? countLabel = snapshot == null
        ? null
        : '${snapshot.departments.length} 个部门 / ${snapshot.teamCount} 个团队';
    final List<Widget> actions = <Widget>[
      if (onReturn != null)
        PaperButton(
          key: OrganizationKeys.returnToOrigin,
          label: returnLabel,
          icon: PaperGlyph.back,
          variant: PaperButtonVariant.secondary,
          onPressed: onReturn,
        ),
      if (policy?.canCreateDepartment ?? false)
        PaperButton(
          key: OrganizationKeys.createDepartment,
          label: '新建部门',
          icon: PaperGlyph.plus,
          variant: PaperButtonVariant.secondary,
          // 打开对话框的动作不返回 Future（见上：避免按钮停留在提交中）。
          onPressed: () =>
              unawaited(showCreateDepartmentDialog(context, controller)),
        ),
    ];
    return PaperCard(
      key: OrganizationKeys.scopeBar,
      padding: const EdgeInsets.all(AppSpace.sm),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final double textScale = MediaQuery.textScalerOf(context).scale(1);
          // 1024×768 的卡片内容宽约 684，仍保持单行身份 + 数量 + 动作；
          // 960 及以下窗口或文字放大时才拆成两段。
          final bool compact = constraints.maxWidth < 660 || textScale > 1.3;
          if (compact) {
            // 窄栏或文字放大时，把身份/数量与动作分成两段；动作可换行，
            // 不再让固定宽度按钮把身份文字挤成一列单字。
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    PaperIcon(PaperGlyph.person, semanticLabel: '当前登录身份'),
                    const SizedBox(width: AppSpace.iconText),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          OrganizationEllipsisText(
                            viewerLabel,
                            style: text.nav,
                          ),
                          if (countLabel != null)
                            Padding(
                              padding: const EdgeInsets.only(top: AppSpace.xxs),
                              child: Text(
                                countLabel,
                                style: text.dense.copyWith(
                                  color: colors.inkMuted,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (actions.isNotEmpty) ...<Widget>[
                  const SizedBox(height: AppSpace.xs),
                  Wrap(
                    spacing: AppSpace.sm,
                    runSpacing: AppSpace.xs,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: actions,
                  ),
                ],
              ],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              PaperIcon(PaperGlyph.person, semanticLabel: '当前登录身份'),
              const SizedBox(width: AppSpace.iconText),
              Expanded(
                child: Row(
                  children: [
                    Expanded(
                      child: OrganizationEllipsisText(
                        viewerLabel,
                        style: text.nav,
                      ),
                    ),
                    if (countLabel != null)
                      Text(
                        countLabel,
                        style: text.dense.copyWith(color: colors.inkMuted),
                      ),
                  ],
                ),
              ),
              for (final action in actions) ...<Widget>[
                const SizedBox(width: AppSpace.sm),
                action,
              ],
            ],
          );
        },
      ),
    );
  }
}

/// 维护动作与重新读取的反馈：成功说明与失败原因都可读、可关闭。
class _FeedbackBanners extends StatelessWidget {
  const _FeedbackBanners({required this.controller});

  final AdminOrganizationController controller;

  @override
  Widget build(BuildContext context) {
    final refreshFailure = controller.refreshFailure;
    final actionFailure = controller.actionFailure;
    final actionMessage = controller.actionMessage;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (refreshFailure != null) ...[
          OrganizationNoticeBlock(
            key: OrganizationKeys.refreshFailure,
            lines: <String>[
              '刷新组织架构失败：${refreshFailure.userMessage}',
              '已保留当前内容；可再次刷新。',
            ],
            icon: PaperGlyph.warning,
            tone: OrganizationNoticeTone.danger,
            semanticLabel: '刷新失败',
            trailing: PaperIconButton(
              glyph: PaperGlyph.refreshHint,
              semanticLabel: '再次刷新组织架构',
              tooltip: '刷新',
              enabled: !controller.isBusy,
              onPressed: controller.isBusy ? null : controller.refresh,
            ),
          ),
          const SizedBox(height: AppSpace.xs),
        ],
        if (actionFailure != null)
          OrganizationNoticeBlock(
            key: OrganizationKeys.actionFeedback,
            lines: <String>[
              actionFailure.kind == FailureKind.forbidden
                  ? '你没有该操作权限：'
                  : '操作未完成：',
              actionFailure.userMessage,
            ],
            icon: PaperGlyph.warning,
            tone: OrganizationNoticeTone.danger,
            semanticLabel: '维护操作失败',
            trailing: PaperIconButton(
              glyph: PaperGlyph.close,
              semanticLabel: '关闭维护失败提示',
              tooltip: '关闭提示',
              onPressed: controller.clearActionFeedback,
            ),
          )
        else if (actionMessage != null)
          OrganizationNoticeBlock(
            key: OrganizationKeys.actionFeedback,
            lines: <String>[actionMessage],
            icon: PaperGlyph.check,
            tone: OrganizationNoticeTone.success,
            semanticLabel: '维护操作成功',
            trailing: PaperIconButton(
              glyph: PaperGlyph.close,
              semanticLabel: '关闭维护成功提示',
              tooltip: '关闭提示',
              onPressed: controller.clearActionFeedback,
            ),
          ),
      ],
    );
  }
}
