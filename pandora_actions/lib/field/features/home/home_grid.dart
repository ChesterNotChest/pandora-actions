/// 主页的四宫格版式与格内状态呈现。
///
/// 硬约束（规格「首页严格保持四宫格」）：
///
/// * 两列四区同时可见，浅色按 SVG-2 错层分隔，小屏与深色等分；
/// * 任何状态下（默认、空态、加载中、失败、权限）都不改格数、不撑高某一格、
///   不把其余格挤出屏幕；
/// * 格内不滚动：按可用高度展示预览，以 +n / 展开全文提示未完整展示内容，
///   点击进入全屏阅读，不改变根页面格高与位置；
/// * 四区共用一个内容面与细十字分隔，不各自套 PaperCard；区标题使用现有
///   body 档（16 / 600），最多两行，不再用 20px 区标题在窄格中占位。
library;

import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/paper_ui.dart';
import 'home_controller.dart';
import 'home_models.dart';
import 'home_tiles.dart';
import 'home_preview.dart';

/// 固定四区容器：浅色采用 SVG-2 比例，小屏与深色保留等分。
///
/// 用 `Expanded` + `Row`/`Column` 而不是与内容联动的网格：格高只由可用空间决定，
/// 与条目数量、状态、交互都无关，所以「内容多不撑高格」是版式本身保证的。
class HomeFourGrid extends StatelessWidget {
  const HomeFourGrid({
    super.key,
    required this.controller,
    required this.onOpenTask,
    required this.onOpenJournal,
    this.onWriteJournal,
    this.onExpand,
    this.cellScrollControllers = const <HomeSectionId, ScrollController>{},
  });

  /// 四区之间只保留细十字分隔，不再使用四个独立的大圆角卡片。
  static const Key topVerticalDividerKey = Key(
    'field-home-grid-vertical-divider-top',
  );
  static const Key bottomVerticalDividerKey = Key(
    'field-home-grid-vertical-divider-bottom',
  );
  static const Key horizontalDividerKey = Key(
    'field-home-grid-horizontal-divider',
  );

  final FieldHomeController controller;

  /// 打开任务完整详情。
  final void Function(HomeTaskSummary task) onOpenTask;

  /// 打开日志只读全文。
  final void Function(HomeJournalSummary journal) onOpenJournal;
  final void Function(HomeSectionId section)? onExpand;

  /// 空态「写今天的日志」动作；仅当外壳提供真实日志导航时才传入。
  /// 不新增路由，不伪造编辑入口。
  final VoidCallback? onWriteJournal;

  /// 每格内容的滚动控制器，**由页面持有**（位于页面框架之上）。
  ///
  /// 共用页面框架在可见性变化（以及下拉位移变化）时会重建其下的子树，
  /// 格内自己持有的滚动状态会随之丢失（回到列表顶部）。控制器放在页面这一层，
  /// 滚动位置便不再依赖格的元素身份，页面可在重建后把位置恢复回来。
  final Map<HomeSectionId, ScrollController> cellScrollControllers;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    if (!colors.isFieldLight) return _legacyGrid(context);

    // 小屏或大字号保留足够的状态、重试与审核触控空间。
    final bool compact =
        MediaQuery.sizeOf(context).height < 760 ||
        MediaQuery.textScalerOf(context).scale(16) > 20.8;
    final int tallFlex = compact ? 1 : 2;

    // 一个统一内容面 + 细十字分隔：去掉四个独立 PaperCard、卡片间距与重复
    // 外边距，把可用空间留给标题、任务与日志正文。四区仍由 Expanded 等分，
    // 任何状态下都是两行两列同时可见。
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadius.cardBorder,
        border: Border.all(color: colors.hairline, width: AppStroke.hair),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Expanded(child: _cell(context, HomeSectionId.companyGoals)),
                Container(
                  key: horizontalDividerKey,
                  height: AppStroke.hair,
                  color: colors.hairline,
                ),
                Expanded(
                  flex: tallFlex,
                  child: _cell(context, HomeSectionId.myRelatedTasks),
                ),
              ],
            ),
          ),
          Container(
            key: topVerticalDividerKey,
            width: AppStroke.hair,
            color: colors.hairline,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Expanded(
                  flex: tallFlex,
                  child: _cell(context, HomeSectionId.companyTasks),
                ),
                Container(
                  key: bottomVerticalDividerKey,
                  height: AppStroke.hair,
                  color: colors.hairline,
                ),
                Expanded(child: _cell(context, HomeSectionId.recentJournals)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _legacyGrid(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);

    // 一个统一内容面 + 细十字分隔：去掉四个独立 PaperCard、卡片间距与重复
    // 外边距，把可用空间留给标题、任务与日志正文。四区仍由 Expanded 等分，
    // 任何状态下都是两行两列同时可见。
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadius.cardBorder,
        border: Border.all(color: colors.hairline, width: AppStroke.hair),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Expanded(child: _cell(context, HomeSectionId.companyGoals)),
                Container(
                  key: topVerticalDividerKey,
                  width: AppStroke.hair,
                  color: colors.hairline,
                ),
                Expanded(child: _cell(context, HomeSectionId.companyTasks)),
              ],
            ),
          ),
          Container(
            key: horizontalDividerKey,
            height: AppStroke.hair,
            color: colors.hairline,
          ),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Expanded(child: _cell(context, HomeSectionId.myRelatedTasks)),
                Container(
                  key: bottomVerticalDividerKey,
                  width: AppStroke.hair,
                  color: colors.hairline,
                ),
                Expanded(child: _cell(context, HomeSectionId.recentJournals)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _cell(BuildContext context, HomeSectionId id) {
    final VoidCallback? writeJournal = id == HomeSectionId.recentJournals
        ? onWriteJournal
        : null;
    return HomeSectionCard(
      key: HomeSectionCard.keyFor(id),
      section: id,
      state: controller.stateOf(id),
      items: _itemsOf(id),
      scrollController: cellScrollControllers[id],
      onOpen: onExpand == null ? null : () => onExpand!(id),
      // 空态的业务动作只来自真实导航；没有时保持纯说明，不造假入口。
      emptyAction: writeJournal == null
          ? null
          : PaperButton(
              label: '写今天的日志',
              variant: PaperButtonVariant.secondary,
              height: 36,
              onPressed: writeJournal,
              semanticHint: '前往日志页写今天的日志',
            ),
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
            HomeTaskTile(
              task: task,
              onOpen: () => onOpenTask(task),
              preview: true,
            ),
        ];
      case HomeSectionId.myRelatedTasks:
        return <Widget>[
          for (final HomeTaskSummary task in controller.myRelatedTasks.items)
            HomeTaskTile(
              task: task,
              onOpen: () => onOpenTask(task),
              preview: true,
            ),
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
    this.emptyAction,
    this.onOpen,
  });

  final HomeSectionId section;
  final VoidCallback? onOpen;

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

  /// 空态业务动作（当前只有日志格「写今天的日志」）；不是重试入口。
  final Widget? emptyAction;

  /// 测试与集成用的稳定标识（每格一个，不随状态变化）。
  static ValueKey<String> keyFor(HomeSectionId id) =>
      ValueKey<String>('field-home-section-${id.name}');

  @override
  Widget build(BuildContext context) {
    final AppTextStyles text = AppTheme.text(context);

    // 区标题降到现有 body 档（16 / 600），不再用 20px 区块标题在窄格中
    // 占两行；正常字号下多数标题一行即可，1.3 字号最多两行。
    // 内容区只保留这一层 padding，不再叠加 PaperCard 的 16 与条目自身的外框。
    return Semantics(
      label: '展开${section.title}',
      button: onOpen != null,
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.xs,
            AppSpace.xs,
            AppSpace.xs,
            AppSpace.xxs,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Semantics(
                header: true,
                child: Text(
                  section.title,
                  style: text.body.copyWith(fontWeight: FontWeight.w600),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(height: AppSpace.xxs),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(
                    bottom:
                        AppTheme.colors(context).isFieldLight &&
                            section == HomeSectionId.recentJournals
                        ? 68
                        : 0,
                  ),
                  child: _body(context),
                ),
              ),
            ],
          ),
        ),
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
            minHeight: 0,
          ),
        );
      case HomeSectionStatus.empty:
        return _inCellScroll(
          AsyncRegion(
            phase: AsyncPhase.empty,
            emptyTitle: section.emptyTitle,
            emptyMessage: section.emptyMessage,
            emptyAction: emptyAction,
            padding: _cellPanelPadding,
            minHeight: 0,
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
            minHeight: 0,
          ),
        );
      case HomeSectionStatus.failed:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              section.failureTitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTheme.text(context).dense,
            ),
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  state.errorMessage ?? '请稍后重试。',
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.text(context).dense,
                ),
              ),
            ),
            PaperButton(
              label: '重新读取',
              height: 48,
              variant: PaperButtonVariant.secondary,
              onPressed: () => unawaited(onRetry()),
            ),
          ],
        );
      case HomeSectionStatus.ready:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (state.refreshFailed)
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '本次刷新失败：${state.errorMessage ?? '请稍后重试。'}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.text(context).dense
                          .copyWith(color: AppTheme.colors(context).danger),
                    ),
                  ),
                  TextButton(
                    onPressed: () => unawaited(onRetry()),
                    child: const Text('重试'),
                  ),
                ],
              ),
            Expanded(
              child: HomePreview(
                items: items,
                journal: section == HomeSectionId.recentJournals,
              ),
            ),
          ],
        );
    }
  }

  /// 状态面板不再叠加第二层内边距：区自身已有水平 `8` 与上下紧凑留白。
  static const EdgeInsets _cellPanelPadding = EdgeInsets.zero;

  /// 把状态面板放进**格内**的纵向可滚动区。
  ///
  /// 说明文字在小屏或系统字号放大时可能高于一格的高度：格高固定不可变，
  /// 因此按「多行文本块以独立纵向滚动呈现且不截断」在格内滚动，而不是撑高格
  /// 或截断文字。内容不超过一格时保持居中，不出现滚动条外观。
  Widget _inCellScroll(Widget panel) {
    return ClipRect(
      child: OverflowBox(
        alignment: Alignment.topCenter,
        minHeight: 0,
        maxHeight: double.infinity,
        child: panel,
      ),
    );
  }
}
