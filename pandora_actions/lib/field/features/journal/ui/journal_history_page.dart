import 'dart:async';

import 'package:flutter/material.dart';

import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/navigation/field_page_visibility.dart';

import '../../annotations/tag_labels.dart';
import '../domain/journal_entry.dart';
import '../domain/journal_day.dart';
import '../../../pages/field_journal_page.dart';
import '../domain/journal_repository.dart';
import '../journal_navigator.dart';
import '../journal_repository_scope.dart';
import '../state/journal_history_controller.dart';
import 'journal_layout.dart';

/// 独立历史列表子视图（`/journal/history`）。
///
/// 规格「日志的新增与历史查询」：按业务日期倒序、分页加载本人全部历史日志，
/// 点条目进入只读全文；未进入本视图时不预取（本页面只有被导航进来才构建，
/// 构造时才创建控制器并读取首批）。
///
/// 刻意**不**提供搜索、筛选或统计功能，也不新增底部顶层入口。
class JournalHistoryPage extends StatefulWidget {
  const JournalHistoryPage({super.key, this.repository, this.navigator});

  /// 日志数据端口；null 时取 [JournalRepositoryScope]，都没有则显式失败。
  final JournalRepository? repository;

  /// 导航出口；null 时使用 go_router 真实路由。
  final JournalNavigator? navigator;

  @override
  State<JournalHistoryPage> createState() => _JournalHistoryPageState();
}

class _JournalHistoryPageState extends State<JournalHistoryPage> {
  final ScrollController _scrollController = ScrollController();
  late final JournalNavigator _navigator =
      widget.navigator ?? const RouteJournalNavigator();

  JournalRepository? _repository;
  JournalHistoryController? _history;
  bool _visible = true;
  bool _started = false;
  bool _loadMoreScheduled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final JournalRepository repository =
        widget.repository ??
        JournalRepositoryScope.maybeOf(context) ??
        const UnavailableJournalRepository();
    if (!identical(repository, _repository)) {
      _repository = repository;
      _history?.dispose();
      _history = JournalHistoryController(
        repository: repository,
        pageSize: JournalLayout.historyPageSize,
      );
      _started = false;
    }

    final bool visible = FieldPageVisibilityScope.isPageVisible(context);
    _visible = visible;
    _history!.setVisible(visible);
    if (visible && !_started) {
      _started = true;
      // 进入本视图后才读取首批；不在日志主页面预取历史。
      scheduleMicrotask(() => _history?.loadInitialIfNeeded());
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _history?.dispose();
    super.dispose();
  }

  Future<void> _openBackfill() async {
    final DateTime today = JournalBusinessDay.businessDateOf(DateTime.now());
    final DateTime? date = await showPaperDatePicker(
      context: context,
      initialDate: today,
      firstDate: today.subtract(const Duration(days: 2)),
      lastDate: today,
      helpText: '选择日志日期',
    );
    if (!mounted || date == null) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => FieldJournalPage(
          repository: _repository,
          businessDate: JournalBusinessDay.dateOnly(date),
        ),
      ),
    );
    if (mounted) await _history!.refresh();
  }

  @override
  Widget build(BuildContext context) {
    final JournalHistoryController history = _history!;
    return FieldPageFrame(
      artMotif: CheerfulMotif.journal,
      key: const Key('journal-history-frame'),
      header: PageHeader(
        actions: [
          if (_repository is JournalDateRepository)
            HeaderAction(
              glyph: PaperGlyph.plus,
              semanticLabel: '补写日志',
              tooltip: '补写日志',
              onPressed: _openBackfill,
            ),
        ],
        showBack: true,
        onBack: () => _navigator.back(context),
      ),
      isVisible: _visible,
      onRefresh: () => history.refresh(),
      child: ListenableBuilder(
        listenable: history,
        builder: (BuildContext context, Widget? child) =>
            _buildBody(context, history),
      ),
    );
  }

  Widget _buildBody(BuildContext context, JournalHistoryController history) {
    if (!_visible && history.phase == JournalHistoryPhase.loading) {
      // 不在可见范围且还没有数据：不请求历史，也不呈现加载态。
      return const SizedBox.shrink();
    }
    return AsyncRegion(
      phase: _asyncPhase(history),
      errorMessage: history.failureMessage,
      deniedMessage: history.failureMessage ?? '当前账号没有查看本人日志的权限。',
      emptyTitle: '还没有历史日志',
      illustratedEmpty: true,
      emptyMessage: '保存过的日志会按日期倒序出现在这里。',
      onRetry: () => history.retry(),
      child: _buildList(context, history),
    );
  }

  AsyncPhase _asyncPhase(JournalHistoryController history) {
    switch (history.phase) {
      case JournalHistoryPhase.loading:
        return AsyncPhase.loading;
      case JournalHistoryPhase.ready:
        return AsyncPhase.ready;
      case JournalHistoryPhase.empty:
        return AsyncPhase.empty;
      case JournalHistoryPhase.denied:
        return AsyncPhase.denied;
      case JournalHistoryPhase.failed:
        return AsyncPhase.failed;
    }
  }

  Widget _buildList(BuildContext context, JournalHistoryController history) {
    final List<JournalSummary> items = history.items;
    return NotificationListener<ScrollNotification>(
      onNotification: (ScrollNotification notification) {
        final ScrollMetrics metrics = notification.metrics;
        history.onViewportChanged(metrics.pixels, metrics.viewportDimension);
        return false;
      },
      child: ListView.builder(
        // `PageStorageKey`：列表被「销毁后重建」时按同一 key 恢复滚动位置。
        // 实际会发生：详情/只读全文压在外壳之上时页面变为不可见，共用刷新容器会
        // 切换手势宿主的结构（保留刷新容器本身，不在本页再造一个），届时列表元素
        // 会被重建；有了这把 key，返回时仍停在原来的位置（SPEC：返回保留列表位置）。
        key: const PageStorageKey<String>('journal-history-list'),
        controller: _scrollController,
        padding: const EdgeInsets.all(AppSpace.fieldPage),
        itemCount: items.length + 2,
        itemBuilder: (BuildContext context, int index) {
          if (index == 0) {
            return const PaperSectionTitle(
              '历史日志',
              key: Key('journal-history-title'),
            );
          }
          if (index <= items.length) {
            return _buildItem(context, items[index - 1]);
          }
          return _buildListFooter(history);
        },
      ),
    );
  }

  Widget _buildItem(BuildContext context, JournalSummary summary) {
    final AppTextStyles text = AppTheme.text(context);
    final AppColors colors = AppTheme.colors(context);
    final String? preview = summary.preview;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.sm),
      child: PaperCard(
        key: ValueKey<String>('journal-history-item-${summary.id}'),
        onTap: () => unawaited(_navigator.openJournalRead(context, summary.id)),
        padding: const EdgeInsets.all(AppSpace.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                PaperIcon(
                  PaperGlyph.calendar,
                  size: 20,
                  color: colors.inkMuted,
                  semanticLabel: '日志日期',
                ),
                const SizedBox(width: AppSpace.iconText),
                Expanded(
                  child: Text(
                    AppDate.day(summary.businessDate),
                    style: text.nav,
                  ),
                ),
              ],
            ),
            TagLabels(tags: summary.tags),
            if (preview != null && preview.isNotEmpty) ...<Widget>[
              const SizedBox(height: AppSpace.xxs),
              OverflowText(
                preview,
                style: text.dense,
                semanticsLabel: '日志摘要：$preview',
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildListFooter(JournalHistoryController history) {
    if (history.hasMore && history.error == null) {
      // 末尾条目进入构建 = 视口已覆盖到已加载数据的末尾附近 → 按需加载下一页。
      _scheduleLoadMore(history);
    }
    return PaperListFooter(
      isLoading: history.isLoadingNext,
      error: history.failureMessage,
      hasMore: history.hasMore,
      onRetry: () => history.retry(),
      endLabel: '没有更多历史日志了',
    );
  }

  void _scheduleLoadMore(JournalHistoryController history) {
    if (_loadMoreScheduled) return;
    _loadMoreScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((Duration elapsed) {
      _loadMoreScheduled = false;
      if (!mounted) return;
      if (!history.hasMore || history.error != null || history.isLoadingNext) {
        return;
      }
      unawaited(history.loadMore());
    });
  }
}
