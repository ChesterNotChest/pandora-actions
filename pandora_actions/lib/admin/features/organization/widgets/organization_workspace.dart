import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:pandora_actions/admin/shell/admin_long_text.dart';
import 'package:pandora_actions/core/auth/auth.dart' show AuthSessionController;
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/runtime/runtime.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import '../organization_controller.dart';
import '../organization_failure.dart';
import '../organization_policy.dart';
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
  static const double treePaneWidth = 340;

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
    return AsyncRegion(
      phase: controller.phase,
      loadingLabel: '正在读取组织架构',
      errorTitle: '组织架构读取失败',
      errorMessage: controller.loadFailure?.userMessage,
      onRetry: controller.retry,
      deniedTitle: '没有访问组织架构的权限',
      deniedMessage: controller.loadFailure?.userMessage,
      emptyTitle: '当前查看范围内没有部门',
      emptyMessage: '组织树按查看权限呈现：本次读取成功，但没有可见的部门节点。',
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
      label: '正在重新读取组织架构',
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
              '正在重新读取组织架构…',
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
        final panels = stacked
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 组织树是浏览主体：堆叠时不再让它只占 2/5。1:1 给树列表留出
                  // 可浏览的高度（1024×768、1.3 字号下从不足一行提升到两行以上），
                  // 详情仍在自身区域内滚动、动作区固定在底部。
                  Expanded(
                    child: OrganizationTreePanel(controller: controller),
                  ),
                  const SizedBox(height: AppSpace.md),
                  Expanded(
                    child: OrganizationDetailPanel(
                      controller: controller,
                      onOpenPersonnel: onOpenPersonnel,
                    ),
                  ),
                ],
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: OrganizationWorkspace.treePaneWidth,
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

/// 当前登录身份与维护范围：查看范围与维护范围分开写明。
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
    final lines = <String>[
      if (policy != null) policy.scopeSummary else '正在读取会话身份与维护资格…',
      if (policy != null) OrganizationPolicy.scopeSeparationNote,
    ];
    return PaperCard(
      key: OrganizationKeys.scopeBar,
      padding: const EdgeInsets.all(AppSpace.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PaperIcon(PaperGlyph.person, semanticLabel: '当前登录身份'),
          const SizedBox(width: AppSpace.iconText),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: OrganizationEllipsisText(
                        viewer == null
                            ? '会话身份读取中'
                            : '${viewer.displayName} · ${viewer.position.label}',
                        style: text.nav,
                      ),
                    ),
                    if (snapshot != null)
                      Text(
                        '可见 ${snapshot.departments.length} 个部门 / ${snapshot.teamCount} 个团队',
                        style: text.dense.copyWith(color: colors.inkMuted),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpace.xxs),
                for (final line in lines)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpace.xxs),
                    // 维护范围说明可能很长：用管理端只读阅读组件，超长时区内滚动到末尾。
                    child: AdminScrollableText(
                      text: line,
                      style: text.dense.copyWith(color: colors.inkMuted),
                      maxHeight: 120,
                    ),
                  ),
              ],
            ),
          ),
          if (onReturn != null) ...[
            const SizedBox(width: AppSpace.sm),
            PaperButton(
              key: OrganizationKeys.returnToOrigin,
              label: returnLabel,
              icon: PaperGlyph.back,
              variant: PaperButtonVariant.secondary,
              onPressed: onReturn,
            ),
          ],
          if (policy?.canCreateDepartment ?? false) ...[
            const SizedBox(width: AppSpace.sm),
            PaperButton(
              key: OrganizationKeys.createDepartment,
              label: '新建部门',
              icon: PaperGlyph.plus,
              variant: PaperButtonVariant.secondary,
              // 打开对话框的动作不返回 Future（见上：避免按钮停留在提交中）。
              onPressed: () =>
                  unawaited(showCreateDepartmentDialog(context, controller)),
            ),
          ],
        ],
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
              '重新读取组织架构失败：${refreshFailure.userMessage}',
              '已保留原有内容；可再次重新读取。',
            ],
            icon: PaperGlyph.warning,
            tone: OrganizationNoticeTone.danger,
            semanticLabel: '重新读取失败',
            trailing: PaperIconButton(
              glyph: PaperGlyph.refreshHint,
              semanticLabel: '再次重新读取组织架构',
              tooltip: '重新读取',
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
                  ? '服务端拒绝了该组织维护操作：'
                  : '组织维护操作失败：',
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
