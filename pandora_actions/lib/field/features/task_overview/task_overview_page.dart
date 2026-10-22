import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import '../../navigation/field_routes.dart';
import 'task_overview_repository.dart';

class TaskOverviewPage extends StatefulWidget {
  const TaskOverviewPage({
    super.key,
    required this.repository,
    this.onOpenTask,
  });
  final TaskOverviewRepository repository;
  final Future<void> Function(String)? onOpenTask;
  @override
  State<TaskOverviewPage> createState() => _TaskOverviewPageState();
}

class _TaskOverviewPageState extends State<TaskOverviewPage> {
  final _items = <OverviewTask>[];
  final _selected = TaskStatus.values.toSet();
  bool _loading = false, _last = false, _loaded = false;
  int _next = 0, _total = 0, _generation = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    scheduleMicrotask(_refresh);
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
          : await widget.repository.loadPage(page, statuses: Set.of(_selected));
      if (!mounted || generation != _generation) return;
      setState(() {
        final ids = _items.map((item) => item.id).toSet();
        _items.addAll(result.items.where((item) => ids.add(item.id)));
        _total = result.total;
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
      contextLabel: '下属任务总表',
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
        const PaperSectionTitle('任务一览'),
        Text(_loaded ? '共 $_total 项 · 已加载 ${_items.length} 项' : '正在读取任务总表'),
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 12),
          child: Text('展示你有权限查看的全部任务'),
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
    final date =
        '${task.deadline.year}/${task.deadline.month.toString().padLeft(2, '0')}/${task.deadline.day.toString().padLeft(2, '0')}';
    return PaperCard(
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
                Chip(
                  backgroundColor: TaskColor.tint(
                    AppTheme.colors(context),
                    task.status,
                  ),
                  label: Text(task.status.label),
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
