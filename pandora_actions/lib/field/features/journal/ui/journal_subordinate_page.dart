import 'dart:async';

import 'package:flutter/material.dart';

import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/core/time/business_time.dart';

import '../../../navigation/field_page_dependencies.dart';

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
/// 规格「上级查看下级日志列表」：保留为日志栏内子路由/深链入口，按业务日期
/// 倒序列出**下级**日志（不含本人），点条目进入既有只读全文；不提供修改、重写
/// 或保存，也不新增底部顶层入口。范围由服务端按日志查看准则判定，客户端不推断
/// 下属；月历页眉不再提供快捷跳转。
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
  final _person = TextEditingController();
  DateTime? _start, _end;
  String? _filterError;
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
    _person.dispose();
    _scrollController.dispose();
    _list?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final JournalSubordinateController list = _list!;
    return FieldPageFrame(
      artMotif: CheerfulMotif.journal,
      key: const Key('journal-subordinate-frame'),
      header: PageHeader(
        showBack: true,
        onBack: () => _navigator.back(context),
      ),
      isVisible: _visible,
      onRefresh: () => list.refresh(),
      child: Column(
        children: [
          _filters(context),
          Expanded(
            child: ListenableBuilder(
              listenable: list,
              builder: (BuildContext context, Widget? child) =>
                  _buildBody(context, list),
            ),
          ),
        ],
      ),
    );
  }

  DateTime _today(BuildContext context) =>
      (FieldPageDependencies.of(context).businessTime ??
              BusinessTime.fromEnvironment())
          .dateOfInstant(DateTime.now());

  Future<void> _pickDate(bool start) async {
    final today = _today(context);
    final selected = await showPaperDatePicker(
      context: context,
      initialDate: (start ? _start : _end) ?? today,
      firstDate: DateTime(1900),
      lastDate: DateTime(9999, 12, 31),
      helpText: start ? '开始日期' : '结束日期',
    );
    if (selected != null && mounted) {
      setState(() {
        if (start) {
          _start = selected;
        } else {
          _end = selected;
        }
        _filterError = null;
      });
    }
  }

  void _applyFilters() {
    final today = _today(context);
    final from = _start ?? today.subtract(const Duration(days: 9));
    final to = _end ?? today;
    if (DateTime.utc(
      from.year,
      from.month,
      from.day,
    ).isAfter(DateTime.utc(to.year, to.month, to.day))) {
      setState(() => _filterError = '结束日期须不早于开始日期');
      return;
    }
    setState(() => _filterError = null);
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
    unawaited(
      _list!.setFilters(creatorKeyword: _person.text, start: _start, end: _end),
    );
  }

  Widget _filters(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: const Key('subordinate-person-filter'),
          controller: _person,
          decoration: const InputDecoration(
            labelText: '筛选人员',
            hintText: '创建人姓名或账号',
          ),
          onSubmitted: (_) => _applyFilters(),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            OutlinedButton(
              key: const Key('subordinate-start-filter'),
              onPressed: () => _pickDate(true),
              child: Text(_start == null ? '开始日期' : AppDate.day(_start!)),
            ),
            OutlinedButton(
              key: const Key('subordinate-end-filter'),
              onPressed: () => _pickDate(false),
              child: Text(_end == null ? '结束日期' : AppDate.day(_end!)),
            ),
            FilledButton(onPressed: _applyFilters, child: const Text('应用筛选')),
            TextButton(
              onPressed: () {
                setState(() {
                  _person.clear();
                  _start = null;
                  _end = null;
                  _filterError = null;
                });
                _applyFilters();
              },
              child: const Text('重置筛选'),
            ),
          ],
        ),
        Text(_filterError ?? '默认最近十个业务日，不含本人日志'),
      ],
    ),
  );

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
        onTap: () => unawaited(_navigator.openJournalRead(context, summary.id)),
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
