import 'package:pandora_actions/core/people_lookup/people_lookup_page.dart';
import 'package:pandora_actions/core/people_lookup/people_lookup_repository.dart';

import '../../navigation/field_page_dependencies.dart';

import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import '../../navigation/field_root_back.dart';
import '../../navigation/field_routes.dart';
import 'task_overview_repository.dart';
import 'task_table/task_table.dart';

class TaskOverviewPage extends StatefulWidget {
  const TaskOverviewPage({
    super.key,
    required this.repository,
    this.onOpenTask,
    this.peopleDirectory,
    this.initialStatuses,
    this.initialScope = OverviewScope.mine,
    this.allowScopeChange = false,
  });
  final TaskOverviewRepository repository;
  final PeopleLookupRepository? peopleDirectory;
  final Future<void> Function(String)? onOpenTask;

  /// 首次打开时的状态选择；省略或空集合按既有默认全选。
  ///
  /// 从首页待审核铃铛进入时预选待审核；用户仍可在页面继续切换标签，
  /// 初始值不是不可更改的过滤器。
  final Set<TaskStatus>? initialStatuses;

  /// 首次打开时的范围；默认「我的任务」，待审核入口以「全部可见」打开，
  /// 否则下级创建的待审核任务会被默认口径收窄成空列表。
  final OverviewScope initialScope;

  /// 是否允许用户切换范围。
  ///
  /// 只有独立审核上下文（首页待审核入口）才允许放宽到「全部可见」；普通任务
  /// 列表固定为「我的任务」，即「我创建」与「我有效关联」的并集，任何入口都
  /// 不能把它扩大成与自己无关的任务集合。
  final bool allowScopeChange;
  @override
  State<TaskOverviewPage> createState() => _TaskOverviewPageState();
}

class _TaskOverviewPageState extends State<TaskOverviewPage> {
  final _items = <OverviewTask>[];
  final _pinOperations = <String, Object>{};
  late final Set<TaskStatus> _selected;
  late OverviewScope _scope;
  bool _loading = false, _last = false, _loaded = false;
  int _next = 0, _generation = 0;
  String? _error;
  final _search = TextEditingController();
  final _scroll = ScrollController();

  /// 状态是多选，菜单在每次切换后保持展开；否则每选一个状态都要重新打开。
  final _statusMenu = MenuController();
  Timer? _searchTimer;
  OverviewPeriod _period = OverviewPeriod.all;
  LookupPerson? _creator;
  LookupPerson? _responsible;

  @override
  void initState() {
    super.initState();
    final Set<TaskStatus>? provided = widget.initialStatuses;
    _selected = provided == null || provided.isEmpty
        ? TaskStatus.values.toSet()
        : Set<TaskStatus>.of(provided);
    _scope = widget.initialScope;
    scheduleMicrotask(_refresh);
  }

  @override
  void didUpdateWidget(TaskOverviewPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = widget.initialStatuses;
    if (!setEquals(oldWidget.initialStatuses, next) ||
        oldWidget.initialScope != widget.initialScope ||
        oldWidget.allowScopeChange != widget.allowScopeChange ||
        !identical(oldWidget.repository, widget.repository)) {
      _searchTimer?.cancel();
      _pinOperations.clear();
      _search.clear();
      _scope = widget.initialScope;
      _period = OverviewPeriod.all;
      _creator = null;
      _responsible = null;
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
              scope: _scope,
              period: _period,
              creatorId: int.tryParse(_creator?.id ?? ''),
              responsibleUserId: int.tryParse(_responsible?.id ?? ''),
            );
      if (!mounted || generation != _generation) return;
      setState(() {
        final ids = _items.map((item) => item.id).toSet();
        // 详情读取可能带回比摘要更新的状态；按当前已选状态复核，避免把已经
        // 变成其它状态的任务留在原筛选结果里（空态与分页仍按复核后结果判断）。
        _items.addAll(
          result.items
              .where((item) => _selected.contains(item.status))
              .where((item) => ids.add(item.id)),
        );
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

  Future<void> _pin(OverviewTask task) async {
    if (_pinOperations.containsKey(task.id)) return;
    final repository = widget.repository;
    final operation = Object();
    setState(() => _pinOperations[task.id] = operation);
    try {
      await repository.setPinned(task.id, !task.pinned);
      if (!mounted || !identical(repository, widget.repository)) {
        return;
      }
      // Query changes invalidate reads, not a write for the same account.
      // Re-read with the current filters rather than applying an old snapshot.
      _searchTimer?.cancel();
      await _refresh();
    } catch (error) {
      if (mounted && identical(repository, widget.repository)) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is AppFailure ? error.userMessage : '置顶保存失败，请重试。',
            ),
          ),
        );
      }
    } finally {
      if (mounted && identical(_pinOperations[task.id], operation)) {
        setState(() => _pinOperations.remove(task.id));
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

  void _filterChanged(VoidCallback update, {bool keepStatusMenu = false}) {
    _searchTimer?.cancel();
    // 状态菜单是常驻多选：切状态时不能抢走菜单焦点，否则菜单会被收起。
    if (!keepStatusMenu) FocusManager.instance.primaryFocus?.unfocus();
    setState(update);
    if (_scroll.hasClients) _scroll.jumpTo(0);
    unawaited(_refresh());
  }

  Future<void> _choosePerson({required bool creator}) async {
    final source = widget.repository;
    final current = creator ? _creator : _responsible;
    final selected = await showPeoplePicker(
      context,
      repository:
          widget.peopleDirectory ??
          FieldPageDependencies.of(context).assigneeDirectory ??
          const UnavailablePeopleLookupRepository(),
      selected: current == null ? const [] : [current],
      multiple: false,
      title: creator ? '筛选创建人' : '筛选当前负责人',
      scope: PeopleLookupScope(
        key: creator ? 'task-creator-filter' : 'task-responsible-filter',
        requireBusinessAccess: false,
      ),
    );
    if (!mounted || selected == null || !identical(source, widget.repository)) {
      return;
    }
    final person = selected.isEmpty ? null : selected.single;
    if (person != null && (int.tryParse(person.id) ?? 0) <= 0) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('人员信息不可用，请重新选择。')));
      return;
    }
    _filterChanged(() {
      if (creator) {
        _creator = person;
      } else {
        _responsible = person;
      }
    });
  }

  Widget _personFilter({required bool creator}) {
    final selected = creator ? _creator : _responsible;
    final category = creator ? '创建人' : '负责人';
    final value = selected?.name ?? '不限';
    void choose() => _choosePerson(creator: creator);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          container: true,
          button: true,
          label: '$category筛选，当前 $value',
          excludeSemantics: true,
          onTap: choose,
          child: InkWell(
            key: ValueKey(creator ? 'creator-filter' : 'responsible-filter'),
            borderRadius: BorderRadius.circular(8),
            onTap: choose,
            child: _filterLabel(
              category,
              value,
              key: ValueKey(
                creator ? 'creator-filter-label' : 'responsible-filter-label',
              ),
            ),
          ),
        ),
        if (selected != null)
          IconButton(
            key: ValueKey(
              creator ? 'creator-filter-clear' : 'responsible-filter-clear',
            ),
            tooltip: creator ? '清除创建人筛选' : '清除负责人筛选',
            onPressed: () => _filterChanged(() {
              if (creator) {
                _creator = null;
              } else {
                _responsible = null;
              }
            }),
            icon: const PaperIcon(PaperGlyph.close, size: 16),
          ),
      ],
    );
  }

  void _toggleStatus(TaskStatus status) => _filterChanged(() {
    if (!_selected.remove(status)) _selected.add(status);
  }, keepStatusMenu: true);

  String get _statusLabel => _selected.length == TaskStatus.values.length
      ? '全部状态'
      : _selected.isEmpty
      ? '未选状态'
      : _selected.length == 1
      ? _selected.single.label
      : '${_selected.length}种状态';

  @override
  Widget build(BuildContext context) => FieldPageFrame(
    artMotif: CheerfulMotif.checklist,
    header: PageHeader(
      contextLabel: '任务列表',
      showBack: true,
      onBack: () => FieldRootBack.goBack(context),
      showActionLabels: true,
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
                : PaperIconButton(
                    glyph: PaperGlyph.close,
                    semanticLabel: '清空搜索',
                    label: '清空',
                    tooltip: '清空搜索',
                    size: 20,
                    hitSize: 40,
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
        _OverflowFilterStrip(
          child: Row(
            spacing: 8,
            children: [
              MenuAnchor(
                controller: _statusMenu,
                useRootOverlay: true,
                menuChildren: [
                  for (final status in TaskStatus.values)
                    Semantics(
                      checked: _selected.contains(status),
                      child: MenuItemButton(
                        key: ValueKey('filter-${status.name}'),
                        // 多选状态时不关闭，用户可以连续切换多个状态。
                        closeOnActivate: false,
                        onPressed: () => _toggleStatus(status),
                        leadingIcon: SizedBox(
                          width: 18,
                          child: _selected.contains(status)
                              ? const PaperIcon(PaperGlyph.check, size: 18)
                              : null,
                        ),
                        child: Text(status.label),
                      ),
                    ),
                  const Divider(height: 1),
                  MenuItemButton(
                    key: const ValueKey('status-done'),
                    onPressed: _statusMenu.close,
                    child: const Text('完成'),
                  ),
                ],
                builder: (context, controller, child) => Semantics(
                  button: true,
                  label: '状态筛选，当前 $_statusLabel',
                  child: InkWell(
                    key: const ValueKey('status-dropdown'),
                    borderRadius: BorderRadius.circular(8),
                    onTap: () {
                      // 菜单外点击会先关闭菜单；再次点锚点视为重新打开。
                      // 已展开时保持展开，关闭请点「完成」或菜单外区域。
                      if (!controller.isOpen) controller.open();
                    },
                    child: _filterLabel('状态', _statusLabel),
                  ),
                ),
              ),
              if (widget.allowScopeChange)
                PopupMenuButton<OverviewScope>(
                  key: const ValueKey('scope-dropdown'),
                  tooltip: '选择任务范围',
                  onSelected: (value) => _filterChanged(() => _scope = value),
                  itemBuilder: (_) => [
                    for (final scope in OverviewScope.values)
                      CheckedPopupMenuItem(
                        value: scope,
                        checked: _scope == scope,
                        key: ValueKey('scope-${scope.name}'),
                        child: Text(scope.label),
                      ),
                  ],
                  child: _filterLabel('范围', _scope.label),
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
              _personFilter(creator: true),
              _personFilter(creator: false),
              TextButton(
                onPressed: () => _filterChanged(() {
                  _search.clear();
                  _selected
                    ..clear()
                    ..addAll(TaskStatus.values);
                  _scope = widget.initialScope;
                  _period = OverviewPeriod.all;
                  _creator = null;
                  _responsible = null;
                }),
                child: const Text('重置筛选'),
              ),
            ],
          ),
        ),
        const CheerfulDoodleDivider(),
        if (_period != OverviewPeriod.all)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text('时间按任务起止日期与所选时段重叠筛选'),
          ),
        const SizedBox(height: 12),
        TaskOverviewTable(
          tasks: _items,
          onOpen: _open,
          onPin: _pin,
          pinBusy: _pinOperations.keys.toSet(),
        ),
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
        if (_loaded && !_last && !_loading && _error == null)
          OutlinedButton(onPressed: () => _load(), child: const Text('加载更多任务')),
        if (_loaded && _last && _items.isNotEmpty)
          const Center(child: Text('已展示全部任务')),
      ],
    ),
  );

  Widget _filterLabel(String category, String value, {Key? key}) => Container(
    key: key,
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
}

class _OverflowFilterStrip extends StatefulWidget {
  const _OverflowFilterStrip({required this.child});
  final Widget child;
  @override
  State<_OverflowFilterStrip> createState() => _OverflowFilterStripState();
}

class _OverflowFilterStripState extends State<_OverflowFilterStrip> {
  final _controller = ScrollController();
  bool _more = false;
  void _update() {
    if (!mounted || !_controller.hasClients) return;
    final more = _controller.position.extentAfter > 1;
    if (more != _more) setState(() => _more = more);
  }

  @override
  void initState() {
    super.initState();
    _controller.addListener(_update);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) => _update());
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (_) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _update());
        return false;
      },
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: ClipRect(
              key: const ValueKey('filter-content-clip'),
              child: SingleChildScrollView(
                key: const ValueKey('filter-strip'),
                controller: _controller,
                scrollDirection: Axis.horizontal,
                clipBehavior: Clip.hardEdge,
                child: widget.child,
              ),
            ),
          ),
          if (_more) ...[
            const SizedBox(width: 8),
            Material(
              type: MaterialType.transparency,
              child: IconButton(
                key: const ValueKey('filter-scroll-right'),
                style: IconButton.styleFrom(
                  backgroundColor: Colors.transparent,
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(40, 48),
                  maximumSize: const Size(40, 48),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                tooltip: '向右查看更多筛选',
                icon: const PaperIcon(PaperGlyph.chevronRight, size: 20),
                onPressed: () => _controller.animateTo(
                  (_controller.offset +
                          _controller.position.viewportDimension * .7)
                      .clamp(0, _controller.position.maxScrollExtent),
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOut,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
