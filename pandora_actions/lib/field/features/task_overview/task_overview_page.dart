import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import '../annotations/tag_labels.dart';
import '../../navigation/field_routes.dart';
import 'task_overview_repository.dart';

class TaskOverviewPage extends StatefulWidget {
  const TaskOverviewPage({
    super.key,
    required this.repository,
    this.onOpenTask,
    this.initialStatuses,
  });
  final TaskOverviewRepository repository;
  final Future<void> Function(String)? onOpenTask;

  /// 首次打开时的状态选择；省略或空集合按既有默认全选。
  ///
  /// 从首页待审核铃铛进入时只传 `{TaskStatus.pendingReview}`；用户仍可在页面
  /// 继续切换标签，初始值不是不可更改的过滤器。
  final Set<TaskStatus>? initialStatuses;
  @override
  State<TaskOverviewPage> createState() => _TaskOverviewPageState();
}

class _TaskOverviewPageState extends State<TaskOverviewPage> {
  final _items = <OverviewTask>[];
  late final Set<TaskStatus> _selected;
  bool _loading = false, _last = false, _loaded = false;
  int _next = 0, _generation = 0;
  String? _error;
  final _search = TextEditingController();
  final _scroll = ScrollController();
  Timer? _searchTimer;
  bool _associatedOnly = false;
  OverviewPeriod _period = OverviewPeriod.all;

  @override
  void initState() {
    super.initState();
    final Set<TaskStatus>? provided = widget.initialStatuses;
    _selected = provided == null || provided.isEmpty
        ? TaskStatus.values.toSet()
        : Set<TaskStatus>.of(provided);
    scheduleMicrotask(_refresh);
  }

  @override
  void didUpdateWidget(TaskOverviewPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = widget.initialStatuses;
    if (!setEquals(oldWidget.initialStatuses, next) ||
        !identical(oldWidget.repository, widget.repository)) {
      _searchTimer?.cancel();
      _search.clear();
      _associatedOnly = false;
      _period = OverviewPeriod.all;
      _selected
        ..clear()
        ..addAll(next == null || next.isEmpty ? TaskStatus.values : next);
      unawaited(_refresh());
    }
  }

  @override
  void dispose() {
    _searchTimer?.cancel();
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _searchChanged(String value) {
    _searchTimer?.cancel();
    // Immediately invalidate results for the previous query during debounce.
    _generation++;
    setState(() {
      _items.clear();
      _loaded = false;
      _loading = true;
    });
    _searchTimer = Timer(
      const Duration(milliseconds: 300),
      () => unawaited(_refresh()),
    );
  }

  Future<void> _refresh() => _load(reset: true);

  Future<void> _load({bool reset = false}) async {
    if (!mounted || (_loading && !reset)) return;
    final generation = reset ? ++_generation : _generation;
    final page = reset ? 0 : _next;
    setState(() {
      _loading = true;
      _error = null;
      if (reset) {
        _items.clear();
        _loaded = false;
        _last = false;
        _next = 0;
      }
    });
    try {
      final result = _selected.isEmpty
          ? const OverviewPage(items: [], total: 0, last: true)
          : await widget.repository.loadPage(
              page,
              statuses: Set.of(_selected),
              keyword: _search.text.trim(),
              associatedOnly: _associatedOnly,
              period: _period,
            );
      if (!mounted || generation != _generation) return;
      setState(() {
        final ids = _items.map((item) => item.id).toSet();
        _items.addAll(result.items.where((item) => ids.add(item.id)));
        _last = result.last;
        _next = page + 1;
        _loaded = true;
      });
    } catch (error) {
      if (!mounted || generation != _generation) return;
      setState(
        () => _error = error is AppFailure ? error.userMessage : '任务读取失败，请重试。',
      );
    } finally {
      if (mounted && generation == _generation) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _open(OverviewTask task) async {
    if (widget.onOpenTask != null) {
      await widget.onOpenTask!(task.id);
    } else {
      await context.push(FieldRoutes.taskDetailPath(task.id));
    }
    if (mounted) await _refresh();
  }

  void _filterChanged(VoidCallback update) {
    _searchTimer?.cancel();
    FocusManager.instance.primaryFocus?.unfocus();
    setState(update);
    if (_scroll.hasClients) _scroll.jumpTo(0);
    unawaited(_refresh());
  }

  String get _statusLabel => _selected.length == TaskStatus.values.length
      ? '全部状态'
      : _selected.isEmpty
      ? '未选状态'
      : _selected.length == 1
      ? _selected.single.label
      : '${_selected.length}种状态';

  @override
  Widget build(BuildContext context) => FieldPageFrame(
    header: PageHeader(
      contextLabel: '任务列表',
      showBack: true,
      onBack: () =>
          context.canPop() ? context.pop() : context.go(FieldRoutes.calendar),
    ),
    onRefresh: _refresh,
    child: ListView(
      controller: _scroll,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        TextField(
          controller: _search,
          decoration: InputDecoration(
            hintText: '搜索任务、关联人姓名/账号/拼音/电话',
            prefixIcon: const Padding(
              padding: EdgeInsets.all(12),
              child: PaperIcon(PaperGlyph.search, size: 20),
            ),
            suffixIcon: _search.text.isEmpty
                ? null
                : IconButton(
                    tooltip: '清空搜索',
                    icon: const PaperIcon(PaperGlyph.close, size: 20),
                    onPressed: () {
                      _search.clear();
                      _searchChanged('');
                    },
                  ),
          ),
          onChanged: _searchChanged,
          onSubmitted: (_) {
            _searchTimer?.cancel();
            unawaited(_refresh());
          },
        ),
        const SizedBox(height: 12),
        SingleChildScrollView(
          key: const ValueKey('filter-strip'),
          scrollDirection: Axis.horizontal,
          child: Row(
            spacing: 8,
            children: [
              PopupMenuButton<TaskStatus>(
                key: const ValueKey('status-dropdown'),
                tooltip: '选择任务状态',
                onSelected: (status) => _filterChanged(() {
                  if (!_selected.remove(status)) _selected.add(status);
                }),
                itemBuilder: (_) => [
                  for (final status in TaskStatus.values)
                    CheckedPopupMenuItem(
                      value: status,
                      checked: _selected.contains(status),
                      key: ValueKey('filter-${status.name}'),
                      child: Text(status.label),
                    ),
                ],
                child: _filterLabel('状态', _statusLabel),
              ),
              PopupMenuButton<bool>(
                key: const ValueKey('scope-dropdown'),
                tooltip: '选择关联范围',
                onSelected: (value) =>
                    _filterChanged(() => _associatedOnly = value),
                itemBuilder: (_) => [
                  CheckedPopupMenuItem(
                    value: false,
                    checked: !_associatedOnly,
                    child: const Text('全部可见'),
                  ),
                  CheckedPopupMenuItem(
                    value: true,
                    checked: _associatedOnly,
                    child: const Text('与我关联'),
                  ),
                ],
                child: _filterLabel('范围', _associatedOnly ? '与我关联' : '全部可见'),
              ),
              PopupMenuButton<OverviewPeriod>(
                key: const ValueKey('period-dropdown'),
                tooltip: '选择任务活动时间',
                onSelected: (value) => _filterChanged(() => _period = value),
                itemBuilder: (_) => [
                  for (final period in OverviewPeriod.values)
                    CheckedPopupMenuItem(
                      value: period,
                      checked: _period == period,
                      child: Text(period.label),
                    ),
                ],
                child: _filterLabel('时间', _period.label),
              ),
              TextButton(
                onPressed: () => _filterChanged(() {
                  _search.clear();
                  _selected
                    ..clear()
                    ..addAll(TaskStatus.values);
                  _associatedOnly = false;
                  _period = OverviewPeriod.all;
                }),
                child: const Text('重置筛选'),
              ),
            ],
          ),
        ),
        if (_period != OverviewPeriod.all)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text('时间按任务起止日期与所选时段重叠筛选'),
          ),
        const SizedBox(height: 12),
        _table(),
        if (_loaded && _items.isEmpty && _last && _error == null)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Text(_selected.isEmpty ? '请选择要展示的任务状态。' : '暂无符合筛选条件的任务。'),
          ),
        if (_error != null) ...[
          Semantics(liveRegion: true, child: Text(_error!)),
          TextButton(
            onPressed: _loading ? null : () => _load(),
            child: const Text('重试'),
          ),
        ],
        if (_loading) const Center(child: CircularProgressIndicator()),
        if (_loaded && !_last && !_loading && _error == null)
          OutlinedButton(onPressed: () => _load(), child: const Text('加载更多任务')),
        if (_loaded && _last && _items.isNotEmpty)
          const Center(child: Text('已展示全部任务')),
      ],
    ),
  );

  Widget _filterLabel(String category, String value) => Container(
    constraints: const BoxConstraints(minHeight: 48),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface,
      border: Border.all(color: Theme.of(context).dividerColor),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '$category · $value',
          style: Theme.of(context).textTheme.labelMedium,
        ),
        const SizedBox(width: 8),
        const PaperIcon(PaperGlyph.chevronDown, size: 16),
      ],
    ),
  );

  Widget _table() => Table(
    columnWidths: const {
      0: FlexColumnWidth(1.5),
      1: FlexColumnWidth(1.1),
      2: FlexColumnWidth(1),
    },
    defaultVerticalAlignment: TableCellVerticalAlignment.top,
    border: TableBorder.all(color: Theme.of(context).dividerColor, width: 0.5),
    children: [
      TableRow(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
        ),
        children: [
          for (final label in ['名字', '标签', '关联人'])
            Padding(
              padding: const EdgeInsets.all(10),
              child: Text(label, style: Theme.of(context).textTheme.labelLarge),
            ),
        ],
      ),
      for (final task in _items.where(
        (task) => _selected.contains(task.status),
      ))
        TableRow(
          decoration: BoxDecoration(
            color: AppTheme.colors(context)
                .tagTint(task.tags.isEmpty ? null : task.tags.first.hex),
          ),
          children: [
            InkWell(
              key: ValueKey(task.id),
              onTap: () => _open(task),
              child: Container(
                constraints: const BoxConstraints(minHeight: 64),
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      button: true,
                      label: '查看任务详情',
                      child: Text(
                        task.name,
                        style: Theme.of(context).textTheme.bodyMedium
                            ?.copyWith(fontWeight: FontWeight.w600),
                      ),
                    ),
                    if (task.detailError != null)
                      Text(
                        '补充信息读取失败：${task.detailError}；可下拉刷新重试。',
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (task.tags.isEmpty)
                    const Text('未设置')
                  else
                    TagLabels(tags: task.tags.take(2).toList()),
                  if (task.tags.length > 2) _more(task.tags.length - 2, '标签'),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (task.detail == null)
                    const Text('读取未完成')
                  else if (task.detail!.assignees.isEmpty)
                    const Text('未设置')
                  else ...[
                    for (final person in task.detail!.assignees.take(2))
                      Text(person.name),
                    if (task.detail!.assignees.length > 2)
                      _more(task.detail!.assignees.length - 2, '关联人'),
                  ],
                ],
              ),
            ),
          ],
        ),
    ],
  );

  Widget _more(int count, String field) => Padding(
    padding: const EdgeInsets.only(top: 4),
    child: Semantics(
      label: '另有$count个$field，点击任务名字查看详情',
      child: Text('+$count', style: Theme.of(context).textTheme.labelMedium),
    ),
  );
}
