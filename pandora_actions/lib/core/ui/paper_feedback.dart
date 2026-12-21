import 'cheerful_art.dart';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../theme/app_theme.dart';
import 'paper_button.dart';
import 'paper_icon.dart';
import 'task_status.dart';

/// 任务状态标签 —— 按任务状态映射着色、主文字色文字、圆角 `8`。
///
/// 着色一律低饱和半透明，且**必须**同时显示完整状态名称：颜色不单独表意。
class TaskStatusChip extends StatelessWidget {
  const TaskStatusChip({
    super.key,
    required this.status,
    this.compact = false,
    this.showLabel = true,
    this.progress,
    this.dense = false,
  });

  final TaskStatus status;
  final bool compact;

  /// 默认显示完整状态名称；关掉它只在状态名称已在同一行以文字给出时才允许。
  final bool showLabel;

  /// 状态型进度，例如 `3/5`。与状态名称同时呈现。
  final String? progress;

  /// 密集数据（表格、任务行）使用 `14` 字号档。
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    final Color background = colors.taskTint(status);
    final Color foreground = colors.taskInk(status);

    final TextStyle style = (dense ? text.dense : text.nav).copyWith(
      color: foreground,
      fontWeight: FontWeight.w600,
    );

    final String label = showLabel
        ? (progress == null ? status.label : '${status.label} $progress')
        : (progress ?? status.label);

    return Semantics(
      label: TaskColor.accessibleLabel(status),
      value: progress,
      container: true,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? AppSpace.xs : AppSpace.sm,
          vertical: compact ? 2 : AppSpace.xxs + 2,
        ),
        decoration: BoxDecoration(
          color: background,
          borderRadius: colors.panelRadius(AppRadius.chipBorder),
          // 半透明叠加后仍以细轮廓区分彼此，不靠色相深浅。
          border: Border.all(
            color: colors.taskBorder.withValues(alpha: 0.35),
            width: AppStroke.hair,
          ),
        ),
        child: Text(
          label,
          style: style,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.visible,
        ),
      ),
    );
  }
}

/// 异步区域的阶段。
enum AsyncPhase {
  /// 首次读取中（尚无内容）。
  loading,

  /// 已有内容。
  ready,

  /// 读取成功但没有数据。
  empty,

  /// 读取失败。
  failed,

  /// 权限不足。
  denied,
}

/// 加载 / 空 / 失败 / 权限 / 内容 的统一异步区域。
///
/// - 失败与权限不足**必须**有文字说明，并提供数据区重试入口；
///   页眉不放刷新按钮，重试属于错误恢复，不因移除页眉刷新而删除。
/// - **空结果不是失败**：空态不显示可见的「重试 / 重新读取」按钮；
///   刷新由外层已有的下拉刷新承担。辅助技术仍有等价刷新动作
///   （[onRefreshSemanticsAction]），以不可见的自定义语义动作呈现，
///   并应接到调用方已有的刷新协调，避免重复请求。
/// - 真正的业务空态动作（新建 / 新增等，[emptyAction]）仍可见。
/// - 空态与短内容仍可被下拉刷新命中：空态自身保持可滚动，不用固定占位撑满。
/// - 已有内容时刷新（[isRefreshing]）只给轻量进行中提示，不遮挡旧内容、
///   不把旧数据标为已更新。
class AsyncRegion extends StatelessWidget {
  const AsyncRegion({
    super.key,
    required this.phase,
    this.child,
    this.emptyTitle = '暂无数据',
    this.illustratedEmpty = false,
    this.emptyMessage,
    this.emptyAction,
    this.errorTitle = '读取失败',
    this.errorMessage,
    this.onRetry,
    this.deniedTitle = '没有访问权限',
    this.deniedMessage,
    this.deniedAction,
    this.loadingLabel = '正在读取',
    this.minHeight,
    this.isRefreshing = false,
    this.refreshSemanticsLabel = '下拉刷新',
    this.onRefreshSemanticsAction,
    this.padding = const EdgeInsets.all(AppSpace.md),
  });

  final AsyncPhase phase;
  final Widget? child;

  final String emptyTitle;

  /// Whole-page normal empty only; local loading/error/denied regions never opt in.
  final bool illustratedEmpty;
  final String? emptyMessage;
  final Widget? emptyAction;

  final String errorTitle;

  /// 失败原因文字；必须可读，不能只靠颜色或图标。
  final String? errorMessage;

  /// 数据区重试入口。与下拉刷新复用同一加载协调，不重复叠加请求。
  final VoidCallback? onRetry;

  final String deniedTitle;
  final String? deniedMessage;
  final Widget? deniedAction;

  final String loadingLabel;
  final double? minHeight;

  /// 已有内容 + 正在刷新：轻量反馈，旧内容保持可读。
  final bool isRefreshing;
  final String refreshSemanticsLabel;

  /// 等价于下拉刷新的辅助技术操作 —— 短页/空页也要能触发刷新。
  ///
  /// 空态只把它作为**不可见**的自定义语义动作呈现，不渲染可见按钮；
  /// 调用方应让它复用外层刷新协调（例如页面已有的下拉刷新 / `refreshAll`）。
  final VoidCallback? onRefreshSemanticsAction;

  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    switch (phase) {
      case AsyncPhase.ready:
        if (isRefreshing) {
          return LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              // 刷新条铺满可用宽度（自身 Row 是 min 主轴，这里显式拉伸）。
              final Widget bar = SizedBox(
                width: double.infinity,
                child: _RefreshingBar(label: refreshSemanticsLabel),
              );
              if (child == null) return bar;

              // 刷新条占据顶部固定高度，内容区只在剩余空间内布局。
              // 关键：内容必须拿到**有界**高度约束 —— 否则 ListView /
              // SingleChildScrollView 这类滚动 child 会在无界高度下布局失败。
              // 用 Flexible（loose）而不是 Expanded：非滚动 child 仍可低于上限，
              // 不会因为「已经有一屏高」被强行拉到满高。
              if (!constraints.hasBoundedHeight) {
                // 外层没有高度上限时无法给出有界约束，只能按内容撑开。
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[bar, child!],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  bar,
                  Flexible(fit: FlexFit.loose, child: child!),
                ],
              );
            },
          );
        }
        return child ?? const SizedBox.shrink();

      case AsyncPhase.loading:
        return _panel(
          context,
          Semantics(
            liveRegion: true,
            label: '$loadingLabel，请稍候',
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const SizedBox(
                  width: AppIconSize.action,
                  height: AppIconSize.action,
                  child: CircularProgressIndicator(
                    strokeWidth: AppStroke.strong,
                  ),
                ),
                const SizedBox(height: AppSpace.sm),
                Text(loadingLabel, style: AppTheme.text(context).dense),
              ],
            ),
          ),
        );

      case AsyncPhase.empty:
        return _panel(
          context,
          _message(
            context,
            glyph: PaperGlyph.overflowVertical,
            title: emptyTitle,
            message: emptyMessage,
            illustrated: illustratedEmpty,
            // 业务动作（新建 / 新增等）照常可见；空态本身没有重试按钮。
            action: emptyAction,
            // 空不是失败：等价刷新只作为读屏的自定义动作，不占可见位置。
            refreshAction: onRefreshSemanticsAction,
          ),
        );

      case AsyncPhase.failed:
        return _panel(
          context,
          _message(
            context,
            glyph: PaperGlyph.warning,
            title: errorTitle,
            message: errorMessage ?? '请检查网络后重试。',
            action: onRetry == null
                ? null
                : PaperButton(
                    label: '重新读取',
                    icon: PaperGlyph.refreshHint,
                    variant: PaperButtonVariant.secondary,
                    onPressed: onRetry,
                    semanticHint: '重新读取本区域数据',
                  ),
            isError: true,
          ),
        );

      case AsyncPhase.denied:
        return _panel(
          context,
          _message(
            context,
            glyph: PaperGlyph.lock,
            title: deniedTitle,
            message: deniedMessage ?? '当前账号没有查看此处内容的权限。',
            action: deniedAction,
          ),
        );
    }
  }

  Widget _panel(BuildContext context, Widget content) {
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: minHeight ?? 160),
      child: Center(
        child: Padding(padding: padding, child: content),
      ),
    );
  }

  Widget _message(
    BuildContext context, {
    required PaperGlyph glyph,
    required String title,
    String? message,
    Widget? action,
    VoidCallback? refreshAction,
    bool isError = false,
    bool illustrated = false,
  }) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    final Color titleColor = isError ? colors.danger : colors.ink;

    Widget body = Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        // 提示不靠颜色单表意：图标（形状）+ 文字同时在场。
        if (illustrated &&
            !isError &&
            CheerfulSkin.enabled(context) &&
            MediaQuery.sizeOf(context).width >= 360 &&
            MediaQuery.sizeOf(context).height >= 600 &&
            MediaQuery.textScalerOf(context).scale(1) <= 1.3)
          const CheerfulArt(size: Size(96, 72), motif: CheerfulMotif.bookmark)
        else
          PaperIcon(
            glyph,
            size: AppIconSize.navigation,
            color: isError ? colors.danger : colors.ink,
          ),
        const SizedBox(height: AppSpace.xs),
        Text(
          title,
          textAlign: TextAlign.center,
          style: text.nav.copyWith(color: titleColor),
        ),
        if (message != null) ...<Widget>[
          const SizedBox(height: AppSpace.xxs),
          Text(message, textAlign: TextAlign.center, style: text.dense),
        ],
      ],
    );

    // 等价的辅助技术刷新：合并成一条可读的说明节点，附带不可见自定义动作。
    // 动作复用调用方传入的刷新回调（外层已有的加载/刷新协调），不新增请求路径。
    if (refreshAction != null) {
      body = MergeSemantics(
        child: Semantics(
          customSemanticsActions: <CustomSemanticsAction, VoidCallback>{
            emptyRefreshSemanticsAction: refreshAction,
          },
          child: body,
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        body,
        if (action != null) ...<Widget>[
          const SizedBox(height: AppSpace.sm),
          action,
        ],
      ],
    );
  }
}

/// 空态的无可见按钮等价刷新动作。
///
/// 读屏在本地操作菜单中可发现并触发；不是按钮、不占布局位置。
const CustomSemanticsAction emptyRefreshSemanticsAction = CustomSemanticsAction(
  label: '刷新本区域数据',
);

/// 已有内容时的刷新进行中提示：可见但不遮挡旧内容。
class _RefreshingBar extends StatelessWidget {
  const _RefreshingBar({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final AppTextStyles text = AppTheme.text(context);
    return Semantics(
      liveRegion: true,
      label: '$label进行中',
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.md,
          vertical: AppSpace.xs,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const SizedBox(
              width: AppSpace.md,
              height: AppSpace.md,
              child: CircularProgressIndicator(strokeWidth: AppStroke.strong),
            ),
            const SizedBox(width: AppSpace.iconText),
            Text(label, style: text.dense),
          ],
        ),
      ),
    );
  }
}

/// 分页列表底部：加载中 / 失败可重试 / 明确末页。
///
/// 末页由后端显式给出（`PageResult.hasMore == false`），**不以条数猜末页**；
/// 失败时保留已加载内容并提供重试，不显示为已到末尾。
class PaperListFooter extends StatelessWidget {
  const PaperListFooter({
    super.key,
    this.isLoading = false,
    this.error,
    this.hasMore = false,
    this.onRetry,
    this.endLabel = '没有更多了',
    this.loadingLabel = '正在加载',
    this.errorLabel = '加载失败',
  });

  final bool isLoading;
  final Object? error;
  final bool hasMore;
  final VoidCallback? onRetry;
  final String endLabel;
  final String loadingLabel;
  final String errorLabel;

  @override
  Widget build(BuildContext context) {
    final AppTextStyles text = AppTheme.text(context);

    if (error != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
        child: Column(
          children: <Widget>[
            Text(
              '$errorLabel：$error',
              textAlign: TextAlign.center,
              style: text.dense,
            ),
            const SizedBox(height: AppSpace.xs),
            PaperButton(
              label: '重新加载',
              icon: PaperGlyph.refreshHint,
              variant: PaperButtonVariant.secondary,
              onPressed: onRetry,
            ),
          ],
        ),
      );
    }

    if (isLoading) {
      return Semantics(
        liveRegion: true,
        label: loadingLabel,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              const SizedBox(
                width: AppSpace.md,
                height: AppSpace.md,
                child: CircularProgressIndicator(strokeWidth: AppStroke.strong),
              ),
              const SizedBox(width: AppSpace.iconText),
              Text(loadingLabel, style: text.dense),
            ],
          ),
        ),
      );
    }

    if (!hasMore) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
        child: Text(endLabel, textAlign: TextAlign.center, style: text.dense),
      );
    }

    return const SizedBox(height: AppSpace.sm);
  }
}
