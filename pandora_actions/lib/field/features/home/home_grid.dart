/// 主页的四宫格版式与格内状态呈现。
///
/// 硬约束（规格「首页严格保持四宫格」）：
///
/// * 两行两列、四个板块**同时可见**、**等大定高**；
/// * 任何状态下（默认、空态、加载中、失败、权限）都不改格数、不撑高某一格、
///   不把其余格挤出屏幕；
/// * 条目放不下时**在格内解决**：格内 [OverflowStack] 纵向拖动查看全部条目，
///   条目中的单行文本用 [OverflowText] 自动滚动 —— 都不改变格高与格的位置；
/// * 格标题不缩字号：窄格放不下时按主题区块标题档换行（最多两行），
///   而不是单行滚动后只能看到半句。
library;

import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/paper_ui.dart';
import 'home_controller.dart';
import 'home_models.dart';
import 'home_tiles.dart';

/// 固定四宫格容器：两行两列、等分高度。
///
/// 用 `Expanded` + `Row`/`Column` 而不是与内容联动的网格：格高只由可用空间决定，
/// 与条目数量、状态、交互都无关，所以「内容多不撑高格」是版式本身保证的。
class HomeFourGrid extends StatelessWidget {
  const HomeFourGrid({
    super.key,
    required this.controller,
    required this.onOpenTask,
    required this.onOpenJournal,
    this.cellScrollControllers = const <HomeSectionId, ScrollController>{},
  });

  final FieldHomeController controller;

  /// 打开任务完整详情。
  final void Function(HomeTaskSummary task) onOpenTask;

  /// 打开日志只读全文。
  final void Function(HomeJournalSummary journal) onOpenJournal;

  /// 每格内容的滚动控制器，**由页面持有**（位于页面框架之上）。
  ///
  /// 共用页面框架在可见性变化（以及下拉位移变化）时会重建其下的子树，
  /// 格内自己持有的滚动状态会随之丢失（回到列表顶部）。控制器放在页面这一层，
  /// 滚动位置便不再依赖格的元素身份，页面可在重建后把位置恢复回来。
  final Map<HomeSectionId, ScrollController> cellScrollControllers;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(child: _cell(context, HomeSectionId.companyGoals)),
              const SizedBox(width: AppSpace.xs),
              Expanded(child: _cell(context, HomeSectionId.companyTasks)),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.xs),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(child: _cell(context, HomeSectionId.myRelatedTasks)),
              const SizedBox(width: AppSpace.xs),
              Expanded(child: _cell(context, HomeSectionId.recentJournals)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _cell(BuildContext context, HomeSectionId id) {
    return HomeSectionCard(
      key: HomeSectionCard.keyFor(id),
      section: id,
      state: controller.stateOf(id),
      items: _itemsOf(id),
      scrollController: cellScrollControllers[id],
      // 失败重试只重读该格，其他格内容与位置不变。
      onRetry: () => controller.retry(id),
      // 空态的辅助技术刷新等价于页面下拉：复用同一次 refreshAll 协调，
      // 不另外拼一条请求链。
      onRefreshAll: () => unawaited(controller.refreshAll()),
    );
  }

  List<Widget> _itemsOf(HomeSectionId id) {
    switch (id) {
      case HomeSectionId.companyGoals:
        return <Widget>[
          for (final HomeGoalSummary goal in controller.companyGoals.items)
            HomeGoalTile(goal: goal),
        ];
      case HomeSectionId.companyTasks:
        return <Widget>[
          for (final HomeTaskSummary task in controller.companyTasks.items)
            HomeTaskTile(task: task, onOpen: () => onOpenTask(task)),
        ];
      case HomeSectionId.myRelatedTasks:
        return <Widget>[
          for (final HomeTaskSummary task in controller.myRelatedTasks.items)
            HomeTaskTile(task: task, onOpen: () => onOpenTask(task)),
        ];
      case HomeSectionId.recentJournals:
        return <Widget>[
          for (final HomeJournalSummary journal
              in controller.recentJournals.items)
            HomeJournalTile(
              journal: journal,
              onOpen: () => onOpenJournal(journal),
            ),
        ];
    }
  }
}

/// 一个固定格：大标题 + 该格自己的读取状态 + 格内可拖动的内容。
///
/// 标题在加载、空、失败、权限四种状态下都保留 —— 失败不得把标题一起拿走，
/// 也不得用其他格的内容顶替。
class HomeSectionCard extends StatelessWidget {
  const HomeSectionCard({
    super.key,
    required this.section,
    required this.state,
    required this.items,
    required this.onRetry,
    this.onRefreshAll,
    this.scrollController,
  });

  final HomeSectionId section;

  /// 该格的状态快照（未类型化即可：标题、空态、失败与刷新标识与条目类型无关）。
  final HomeSectionState<Object?> state;

  /// 已构建好的格内条目。
  final List<Widget> items;

  /// 该格自己的失败重试；重试**只**重读该格。
  final Future<void> Function() onRetry;

  /// 页面级刷新（与下拉刷新同一个 `refreshAll`）。
  ///
  /// 空态没有可见重试；读屏的等价刷新走这里，而不是逐格重读或另起请求。
  /// 为 null 时（单独摆放该格）回退到 [onRetry]。
  final VoidCallback? onRefreshAll;

  /// 格内列表的滚动控制器（由页面持有，见 [HomeFourGrid.cellScrollControllers]）。
  final ScrollController? scrollController;

  /// 测试与集成用的稳定标识（每格一个，不随状态变化）。
  static ValueKey<String> keyFor(HomeSectionId id) =>
      ValueKey<String>('field-home-section-${id.name}');

  @override
  Widget build(BuildContext context) {
    final AppTextStyles text = AppTheme.text(context);

    return PaperCard(
      clip: true,
      // 四宫格格宽很窄：水平外边距收至 `8`，把可用宽度留给内容；正文区域
      // 不再叠加 AsyncRegion 的 `16` 内边距（见 [_cellPanelPadding]），避免双重
      // padding 把说明挤成一行一两个字、把按钮截成「重…」。
      // 垂直方向再用 `4` 的紧凑档位，给 1.3 字号下的失败恢复按钮留出完整
      // 落点，而不是贴着卡片圆角下缘。
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.xs,
        vertical: AppSpace.xxs,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // 标题字号仍用主题的区块标题档（不缩小字号）。窄格中放不下时
          // 折成两行完整可读，而不是单行滚动后只剩半句。
          Semantics(
            header: true,
            child: Text(
              section.title,
              style: text.section,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(height: AppSpace.xxs),
          Expanded(child: _body(context)),
        ],
      ),
    );
  }

  Widget _body(BuildContext context) {
    switch (state.status) {
      case HomeSectionStatus.idle:
      case HomeSectionStatus.loading:
        return _inCellScroll(
          const AsyncRegion(
            phase: AsyncPhase.loading,
            loadingLabel: '正在读取',
            padding: _cellPanelPadding,
          ),
        );
      case HomeSectionStatus.empty:
        return _inCellScroll(
          AsyncRegion(
            phase: AsyncPhase.empty,
            emptyTitle: '暂无内容',
            emptyMessage: section.emptyMessage,
            padding: _cellPanelPadding,
            // 空态不是失败，不显示可见的重试按钮。等价刷新只作为读屏的
            // 自定义语义动作，并走页面已有的下拉刷新协调（同一次
            // refreshAll），避免另起请求路径。
            onRefreshSemanticsAction: () {
              final VoidCallback? refreshAll = onRefreshAll;
              if (refreshAll == null) {
                // 独立摆放该格时没有页面级刷新：只重读本格。
                unawaited(onRetry());
                return;
              }
              refreshAll();
            },
          ),
        );
      case HomeSectionStatus.denied:
        // 权限不足不是「再试一次」能解决的问题：给说明，不给假的重试动作。
        return _inCellScroll(
          AsyncRegion(
            phase: AsyncPhase.denied,
            deniedMessage: state.errorMessage,
            padding: _cellPanelPadding,
          ),
        );
      case HomeSectionStatus.failed:
        return _inCellScroll(
          AsyncRegion(
            phase: AsyncPhase.failed,
            errorTitle: section.failureTitle,
            errorMessage: state.errorMessage,
            onRetry: () => unawaited(onRetry()),
            padding: _cellPanelPadding,
          ),
        );
      case HomeSectionStatus.ready:
        return OverflowStack(
          // 滚动位置由页面持有的控制器承载：框架重建格内子树时位置不丢。
          controller: scrollController,
          semanticLabel: '${section.title}列表',
          children: <Widget>[
            // 有旧数据但本轮刷新失败：旧内容继续可读，并明确标识本次失败。
            if (state.refreshFailed)
              _StaleRefreshNotice(
                message: state.errorMessage,
                onRetry: onRetry,
              ),
            ...items,
          ],
        );
    }
  }

  /// 格内状态面板不再叠加第二层 `16` 内边距：卡片自身已有水平 `8`、垂直 `4` 的外边距。
  static const EdgeInsets _cellPanelPadding = EdgeInsets.zero;

  /// 把状态面板放进**格内**的纵向可滚动区。
  ///
  /// 说明文字在小屏或系统字号放大时可能高于一格的高度：格高固定不可变，
  /// 因此按「多行文本块以独立纵向滚动呈现且不截断」在格内滚动，而不是撑高格
  /// 或截断文字。内容不超过一格时保持居中，不出现滚动条外观。
  Widget _inCellScroll(Widget panel) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        return CustomScrollView(
          primary: false,
          slivers: <Widget>[
            SliverToBoxAdapter(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: panel,
              ),
            ),
          ],
        );
      },
    );
  }
}

/// 「本次刷新失败」标识 + 该格重试。放在格内滚动区，不占用标题空间、不遮旧内容。
class _StaleRefreshNotice extends StatelessWidget {
  const _StaleRefreshNotice({required this.message, required this.onRetry});

  final String? message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);

    return Semantics(
      liveRegion: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              PaperIcon(
                PaperGlyph.warning,
                size: AppIconSize.action,
                color: colors.danger,
              ),
              const SizedBox(width: AppSpace.xxs + 2),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      '本次刷新失败，以下为上次读取的内容。',
                      style: text.dense.copyWith(color: colors.danger),
                    ),
                    // 失败说明是**面向用户**的一句话（不含实现细节）；
                    // 错误码与原始异常只留在状态里供诊断，不在此渲染。
                    if (message != null && message!.trim().isNotEmpty)
                      Text(
                        message!,
                        style: text.dense.copyWith(color: colors.danger),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.xxs),
          PaperButton(
            label: '重试',
            icon: PaperGlyph.refreshHint,
            variant: PaperButtonVariant.secondary,
            height: 32,
            onPressed: onRetry,
            semanticHint: '重新读取本区域数据',
          ),
        ],
      ),
    );
  }
}
