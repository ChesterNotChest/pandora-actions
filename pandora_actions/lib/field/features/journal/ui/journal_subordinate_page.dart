import 'dart:async';

import 'package:flutter/material.dart';

import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/navigation/field_page_visibility.dart';

import '../../annotations/tag_labels.dart';
import '../domain/journal_repository.dart';
import '../domain/journal_subordinate.dart';
import '../journal_navigator.dart';
import '../journal_repository_scope.dart';
import '../state/journal_subordinate_controller.dart';
import 'journal_layout.dart';

/// 下级日志列表子视图（`/journal/subordinates`）。
///
/// 规格「上级查看下级日志列表」：从日志页页眉进入，按业务日期倒序列出**下级**
/// 日志（不含本人），点条目进入既有只读全文；不提供修改、重写或保存，也不新增
/// 底部顶层入口。范围由服务端按日志查看准则判定，客户端不推断下属。
///
/// 只有被导航进来才构建，构造时才创建控制器并读取首批，日志主页面不预取。
class JournalSubordinatePage extends StatefulWidget {
  const JournalSubordinatePage({super.key, this.repository, this.navigator});

  /// 日志数据端口；null 时取 [JournalRepositoryScope]，都没有则显式失败。
  final JournalRepository? repository;

  /// 导航出口；null 时使用 go_router 真实路由。
  final JournalNavigator? navigator;

  @override
  State<JournalSubordinatePage> createState() => _JournalSubordinatePageState();
}

class _JournalSubordinatePageState extends State<JournalSubordinatePage> {
  final ScrollController _scrollController = ScrollController();
  late final JournalNavigator _navigator =
      widget.navigator ?? const RouteJournalNavigator();

  JournalRepository? _repository;
  JournalSubordinateController? _list;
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
      _list?.dispose();
      _list = JournalSubordinateController(
        repository: repository,
        pageSize: JournalLayout.historyPageSize,
      );
      _started = false;
    }

    final bool visible = FieldPageVisibilityScope.isPageVisible(context);
    _visible = visible;
    _list!.setVisible(visible);
    if (visible && !_started) {
      _started = true;
      scheduleMicrotask(() => _list?.loadInitialIfNeeded());
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _list?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final JournalSubordinateController list = _list!;
    return FieldPageFrame(
      key: const Key('journal-subordinate-frame'),
      header: PageHeader(
        showBack: true,
        onBack: () => _navigator.back(context),
      ),
      isVisible: _visible,
      onRefresh: () => list.refresh(),
      child: ListenableBuilder(
        listenable: list,
        builder: (BuildContext context, Widget? child) =>
            _buildBody(context, list),
      ),
    );
  }

  Widget _buildBody(BuildContext context, JournalSubordinateController list) {
    if (!_visible && list.phase == JournalSubordinatePhase.loading) {
      // 不在可见范围且还没有数据：不请求，也不呈现加载态。
      return const SizedBox.shrink();
    }
    return AsyncRegion(
      phase: _asyncPhase(list),
      errorMessage: list.failureMessage,
      deniedMessage: list.failureMessage ?? '当前账号没有查看下级日志的权限。',
      emptyTitle: '暂无可查看的下级日志',
      emptyMessage: '下属的日志会按日期倒序出现在这里。',
      onRetry: () => list.retry(),
      child: _buildList(context, list),
    );
  }

  AsyncPhase _asyncPhase(JournalSubordinateController list) {
    switch (list.phase) {
      case JournalSubordinatePhase.loading:
        return AsyncPhase.loading;
      case JournalSubordinatePhase.ready:
        return AsyncPhase.ready;
      case JournalSubordinatePhase.empty:
        return AsyncPhase.empty;
      case JournalSubordinatePhase.denied:
        return AsyncPhase.denied;
      case JournalSubordinatePhase.failed:
        return AsyncPhase.failed;
    }
  }

  Widget _buildList(BuildContext context, JournalSubordinateController list) {
    final List<SubordinateJournalSummary> items = list.items;
    return NotificationListener<ScrollNotification>(
      onNotification: (ScrollNotification notification) {
        final ScrollMetrics metrics = notification.metrics;
        list.onViewportChanged(metrics.pixels, metrics.viewportDimension);
        return false;
      },
      child: ListView.builder(
        key: const PageStorageKey<String>('journal-subordinate-list'),
        controller: _scrollController,
        padding: const EdgeInsets.all(AppSpace.fieldPage),
        itemCount: items.length + 2,
        itemBuilder: (BuildContext context, int index) {
          if (index == 0) {
            return const PaperSectionTitle(
              '下级日志',
              key: Key('journal-subordinate-title'),
            );
          }
          if (index <= items.length) {
            return _buildItem(context, items[index - 1]);
          }
          return _buildListFooter(list);
        },
      ),
    );
  }

  Widget _buildItem(BuildContext context, SubordinateJournalSummary summary) {
    final AppTextStyles text = AppTheme.text(context);
    final AppColors colors = AppTheme.colors(context);
    final String? preview = summary.preview;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.sm),
      child: PaperCard(
        key: ValueKey<String>('journal-subordinate-item-${summary.id}'),
        onTap: () => _navigator.openJournalRead(context, summary.id),
        padding: const EdgeInsets.all(AppSpace.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                PaperIcon(
                  PaperGlyph.person,
                  size: 20,
                  color: colors.inkMuted,
                  semanticLabel: '日志作者',
                ),
                const SizedBox(width: AppSpace.iconText),
                Expanded(
                  child: Text(
                    summary.authorLabel,
                    key: ValueKey<String>(
                      'journal-subordinate-author-${summary.id}',
                    ),
                    style: text.nav,
                  ),
                ),
                const SizedBox(width: AppSpace.xs),
                Text(AppDate.day(summary.businessDate), style: text.dense),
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

  Widget _buildListFooter(JournalSubordinateController list) {
    if (list.hasMore && list.failureMessage == null) {
      _scheduleLoadMore(list);
    }
    return PaperListFooter(
      isLoading: list.isLoadingNext,
      error: list.failureMessage,
      hasMore: list.hasMore,
      onRetry: () => list.retry(),
      endLabel: '没有更多下级日志了',
    );
  }

  void _scheduleLoadMore(JournalSubordinateController list) {
    if (_loadMoreScheduled) return;
    _loadMoreScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((Duration elapsed) {
      _loadMoreScheduled = false;
      if (!mounted) return;
      if (!list.hasMore || list.failureMessage != null || list.isLoadingNext) {
        return;
      }
      unawaited(list.loadMore());
    });
  }
}
