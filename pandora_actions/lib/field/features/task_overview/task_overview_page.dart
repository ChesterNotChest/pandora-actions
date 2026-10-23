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
  Timer? _searchTimer;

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

  @override
  Widget build(BuildContext context) => FieldPageFrame(
    header: PageHeader(
      contextLabel: '任务列表',
      showBack: true,
      onBack: () =>
          context.canPop() ? context.pop() : context.go(FieldRoutes.calendar),
      bottomHeight: 56,
      bottom: SizedBox(
        height: 56,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            children: [
              for (final status in TaskStatus.values)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    key: ValueKey('filter-${status.name}'),
                    label: Text(status.label),
                    selected: _selected.contains(status),
                    onSelected: (selected) {
                      setState(() {
                        if (selected) {
                          _selected.add(status);
                        } else {
                          _selected.remove(status);
                        }
                      });
                      unawaited(_refresh());
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
    onRefresh: _refresh,
    child: ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(20),
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: TextField(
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
        ),
        for (final task in _items.where(
          (task) => _selected.contains(task.status),
        ))
          Padding(
            key: ValueKey(task.id),
            padding: const EdgeInsets.only(bottom: 16),
            child: _card(task),
          ),
        if (_loaded && _items.isEmpty && _last && _error == null)
          Padding(
            padding: const EdgeInsets.all(32),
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

  Widget _card(OverviewTask task) {
    final detail = task.detail;
    final date = AppDate.day(task.deadline);
    return PaperCard(
      color: AppTheme.colors(context)
          .tagTint(task.tags.isEmpty ? null : task.tags.first.hex),
      padding: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    task.name,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(7),
                    color: TaskColor.tint(
                      AppTheme.colors(context),
                      task.status,
                    ),
                    border: Border.all(color: Theme.of(context).dividerColor),
                  ),
                  child: Text(
                    task.status.label,
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                ),
              ],
            ),
            const Divider(height: 28),
            _field('日期', date),
            _field(
              '关联人',
              detail == null
                  ? '读取未完成'
                  : detail.assignees.isEmpty
                  ? '未设置'
                  : detail.assignees.map((p) => p.name).join('、'),
            ),
            _field(
              '任务内容',
              detail == null
                  ? '读取未完成'
                  : detail.detail.trim().isEmpty
                  ? '未填写'
                  : detail.detail,
            ),
            TagLabels(tags: task.tags),
            if (task.detailError != null)
              Text('补充信息读取失败：${task.detailError}；可下拉刷新重试。'),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => _open(task),
                child: const Text('查看详情 →'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _field(String label, String value) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.labelMedium),
        const SizedBox(width: 12),
        Expanded(child: Text(value)),
      ],
    ),
  );
}
