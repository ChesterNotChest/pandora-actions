import 'dart:convert';

import 'package:chopper/chopper.dart';
import 'package:flutter/material.dart';

import '../../core/api/generated/openapi.swagger.dart';
import '../../core/session/session.dart';
import '../../core/session/session_scope.dart';

/// 日志入口。一个入口两个面：**日志页**与**任务页**。
///
/// 「日志」在这里只指个人日志（Journal，亦称「个人面板」），不指程序运行
/// 日志 —— 见 openspec/specs/journal 的第一条。程序运行日志走日志框架，
/// 两套命名不混用。
///
/// 两面由右下角的翻转控件（↔）切换，而不是各占一个底部导航槽位：规格把它
/// 们定为一个入口的两个面，拆成两个入口就等于把它们变成两件事。
class FieldJournalPage extends StatefulWidget {
  const FieldJournalPage({super.key});

  @override
  State<FieldJournalPage> createState() => _FieldJournalPageState();
}

/// 哪一面。标题与提示文案从这里取，免得两处各写一遍。
enum _JournalFace {
  journal('日志', Icons.menu_book_outlined),
  tasks('任务', Icons.checklist_outlined);

  const _JournalFace(this.label, this.icon);

  final String label;
  final IconData icon;
}

class _FieldJournalPageState extends State<FieldJournalPage> {
  _JournalFace _face = _JournalFace.journal;

  /// 与当前用户相关的任务。**公司任务与个人任务都在其中**，由服务端给出。
  ///
  /// 状态提在这一层、两个面共用：日志页要列这些任务（规格要求两类都出现），
  /// 任务页也要列，翻一次面不该重拉一次。
  List<TaskView> _tasks = const [];
  bool _tasksLoading = true;
  String? _tasksError;

  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 首帧才取得到 SessionScope（initState 阶段 InheritedWidget 还没挂上）。
    if (_started) return;
    _started = true;
    _loadTasks();
  }

  Future<void> _loadTasks() async {
    final session = SessionScope.of(context);
    setState(() {
      _tasksLoading = true;
      _tasksError = null;
    });

    final res = await _dispatch(session, session.api.apiJournalsTasksGet);
    if (!mounted) return;

    setState(() {
      _tasksLoading = false;
      if (res == null) {
        // 会话已交回登录页，这一面不必再摆出任何东西。
        return;
      }
      if (res.body?.success == true) {
        _tasks = res.body?.data ?? const [];
      } else {
        _tasksError = _failureOf(res, res.body?.error);
      }
    });
  }

  void _flip() {
    setState(() {
      _face = _face == _JournalFace.journal
          ? _JournalFace.tasks
          : _JournalFace.journal;
    });
  }

  void _openTask(TaskView task) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => _TaskDetailPage(task: task)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Icon(_face.icon, size: 20),
            const SizedBox(width: 8),
            Text(_face.label),
          ],
        ),
      ),
      // 两面都保活：翻回去时日期与已加载的内容还在，不重新拉一遍。
      body: IndexedStack(
        index: _face.index,
        children: [
          _JournalPane(
            tasks: _tasks,
            tasksLoading: _tasksLoading,
            tasksError: _tasksError,
            onReloadTasks: _loadTasks,
            onOpenTask: _openTask,
          ),
          _TaskPane(
            tasks: _tasks,
            loading: _tasksLoading,
            error: _tasksError,
            onReload: _loadTasks,
            onOpenTask: _openTask,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _flip,
        // 规格里的翻转控件写作「↔」。用笔画出来的 swap_horiz 而不是字面字符：
        // 字符 U+2194 不在内嵌的 NotoSansSC 覆盖范围内，Web 端会向
        // fonts.gstatic.com 求回退字体，内网下就是豆腐块（见 README）。
        child: const Icon(Icons.swap_horiz),
      ),
    );
  }
}

// ── 日志页 ──────────────────────────────────────────────────────

/// 日志面：日志原文、按日期切换、历史查询，以及本条日志拆解出的日志条。
class _JournalPane extends StatefulWidget {
  const _JournalPane({
    required this.tasks,
    required this.tasksLoading,
    required this.tasksError,
    required this.onReloadTasks,
    required this.onOpenTask,
  });

  final List<TaskView> tasks;
  final bool tasksLoading;
  final String? tasksError;
  final VoidCallback onReloadTasks;
  final void Function(TaskView) onOpenTask;

  @override
  State<_JournalPane> createState() => _JournalPaneState();
}

class _JournalPaneState extends State<_JournalPane> {
  /// 当前查看的日期（只到「日」——每人每天一条，时分秒没有意义）。
  DateTime _date = _dateOnly(DateTime.now());

  /// 这一天的日志。null 表示这一天还没写 —— 那是一个合法状态，不伪造一条空的。
  JournalView? _journal;
  bool _loading = true;
  String? _error;

  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _load();
  }

  Future<void> _load() async {
    final session = SessionScope.of(context);
    setState(() {
      _loading = true;
      _error = null;
    });

    final res = await _dispatch(
      session,
      () => session.api.apiJournalsGet(date: _ymd(_date)),
    );
    if (!mounted) return;

    setState(() {
      _loading = false;
      if (res == null) return;
      if (res.body?.success == true) {
        _journal = res.body?.data;
        _error = null;
      } else {
        _journal = null;
        _error = _failureOf(res, res.body?.error);
      }
    });
  }

  Future<void> _refreshAll() async {
    widget.onReloadTasks();
    await _load();
  }

  void _shiftDay(int delta) {
    setState(() {
      _date = _dateOnly(_date.add(Duration(days: delta)));
    });
    _load();
  }

  bool get _isToday => _date == _dateOnly(DateTime.now());

  bool get _canGoForward => _date.isBefore(_dateOnly(DateTime.now()));

  /// 打开编辑器。返回 true 表示存下来了 —— 这时日志条可能已经变了，
  /// 相关任务的进度（条数）也跟着变，故两样都要重拉。
  Future<void> _openEditor() async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => _JournalEditorPage(
          date: _date,
          existing: _journal,
          tasks: widget.tasks,
        ),
      ),
    );
    if (saved != true || !mounted) return;
    await _refreshAll();
  }

  Future<void> _openHistory() async {
    final picked = await Navigator.of(context).push<DateTime>(
      MaterialPageRoute(builder: (_) => _JournalHistoryPage(current: _date)),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _date = _dateOnly(picked);
    });
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _dateBar(context),
        const Divider(height: 1),
        Expanded(child: _body()),
      ],
    );
  }

  Widget _dateBar(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 4),
      child: Row(
        children: [
          IconButton(
            onPressed: () => _shiftDay(-1),
            icon: const Icon(Icons.chevron_left),
            tooltip: '前一天',
          ),
          Expanded(
            child: Text(
              '${_ymd(_date)} 周${_weekday(_date)}${_isToday ? ' · 今天' : ''}',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          IconButton(
            onPressed: _canGoForward ? () => _shiftDay(1) : null,
            icon: const Icon(Icons.chevron_right),
            tooltip: '后一天',
          ),
          if (!_isToday)
            IconButton(
              onPressed: () {
                setState(() {
                  _date = _dateOnly(DateTime.now());
                });
                _load();
              },
              icon: const Icon(Icons.today_outlined),
              tooltip: '回到今天',
            ),
          IconButton(
            onPressed: _openHistory,
            icon: const Icon(Icons.history),
            tooltip: '历史日志',
          ),
          if (_journal != null)
            IconButton(
              onPressed: _openEditor,
              icon: Icon(Icons.edit_outlined, color: scheme.primary),
              tooltip: '编辑这一天的日志',
            ),
        ],
      ),
    );
  }

  Widget _body() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return _ErrorView(message: _error!, onRetry: _load);
    }

    final journal = _journal;
    return RefreshIndicator(
      onRefresh: _refreshAll,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
        children: [
          if (journal == null) ...[
            _EmptyDayCard(date: _date, onWrite: _openEditor),
          ] else ...[
            _TextCard(title: '当天的工作', body: journal.contentToday),
            const SizedBox(height: 12),
            _TextCard(title: '未来的计划', body: journal.contentPlan),
            const SizedBox(height: 12),
            _referencedCard(context, journal),
            const SizedBox(height: 12),
            _entriesSection(context, journal),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: OutlinedButton.icon(
                onPressed: _openEditor,
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: const Text('编辑这一天的日志'),
              ),
            ),
          ],
          const SizedBox(height: 20),
          _relatedTasksHeader(context),
          const SizedBox(height: 8),
          ..._relatedTaskTiles(),
        ],
      ),
    );
  }

  /// 「引用任务」——本条日志关联到的任务。
  ///
  /// 这里显示的不是编辑时勾了哪些，而是服务端认定的关联：日志条挂在哪个
  /// 任务下，任务就出现在这里。因此在拆解还没产出日志条之前，这里是空的，
  /// 而那是实情，不该由客户端补一个好看的列表出来。
  Widget _referencedCard(BuildContext context, JournalView journal) {
    final refs = journal.referencedTasks ?? const <NamedRef>[];
    return _SectionCard(
      title: '引用任务',
      child: refs.isEmpty
          ? const _Hint('这条日志还没有关联任务。关联是拆解的产物：日志条挂到哪个任务下，哪个任务就出现在这里。')
          : Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final ref in refs)
                  Chip(
                    avatar: const Icon(Icons.link, size: 16),
                    // 任务名可能很长，标签宽度受 Wrap 限制，故截断而不是撑破。
                    label: Text(
                      ref.name ?? '任务 ${ref.id}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
            ),
    );
  }

  /// 拆解出的日志条 —— **以可展开的形式挂在对应任务之下**。
  ///
  /// 规格要求的形态就是「任务 + 进度 × n 展开成 n 条」，故分组键是任务，
  /// 条数写在折叠标题上，展开才看得到每条的内容。
  Widget _entriesSection(BuildContext context, JournalView journal) {
    final groups = _groupEntries(journal);
    if (groups.isEmpty) {
      return _SectionCard(
        title: '拆解出的日志条',
        child: const _Hint('还没有拆解出日志条。日志保存后服务端即自动拆解 —— 拆解由大模型完成，条数与内容以它的返回为准。'),
      );
    }
    return _SectionCard(
      title: '拆解出的日志条',
      padded: false,
      child: Column(
        children: [
          for (final group in groups)
            ExpansionTile(
              tilePadding: const EdgeInsets.symmetric(horizontal: 16),
              title: Text(group.taskName),
              subtitle: Text('进度 ×${group.entries.length}'),
              childrenPadding: const EdgeInsets.only(bottom: 8),
              children: [
                for (final entry in group.entries)
                  ListTile(
                    dense: true,
                    leading: const Icon(Icons.notes_outlined, size: 18),
                    title: Text(entry.content ?? ''),
                    subtitle: entry.createdAt == null
                        ? null
                        : Text('记于 ${_stamp(entry.createdAt)}'),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  /// 日志条按任务归组。先按服务端给的引用任务定序，再补上没被引用的任务
  /// —— 免得某条日志条因为引用清单不全而凭空消失。
  List<_EntryGroup> _groupEntries(JournalView journal) {
    final entries = journal.entries ?? const <JournalEntryView>[];
    final byTask = <int, List<JournalEntryView>>{};
    for (final entry in entries) {
      final taskId = entry.taskId;
      if (taskId == null) continue;
      byTask.putIfAbsent(taskId, () => <JournalEntryView>[]).add(entry);
    }

    final names = <int, String>{};
    final order = <int>[];
    for (final ref in journal.referencedTasks ?? const <NamedRef>[]) {
      final id = ref.id;
      if (id == null) continue;
      names[id] = ref.name ?? '任务 $id';
      if (byTask.containsKey(id)) order.add(id);
    }

    final groups = <_EntryGroup>[];
    for (final taskId in order) {
      groups.add(_EntryGroup(names[taskId] ?? '任务 $taskId', byTask[taskId]!));
    }
    for (final taskId in byTask.keys) {
      if (order.contains(taskId)) continue;
      final first = byTask[taskId]!.first;
      groups.add(
        _EntryGroup(
          names[taskId] ?? first.taskName ?? '任务 $taskId',
          byTask[taskId]!,
        ),
      );
    }
    return groups;
  }

  Widget _relatedTasksHeader(BuildContext context) {
    return Row(
      children: [
        Text('与我相关的任务', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(width: 8),
        if (widget.tasksLoading)
          const SizedBox(
            height: 14,
            width: 14,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        else
          Text(
            '${widget.tasks.length} 项',
            style: Theme.of(context).textTheme.bodySmall,
          ),
      ],
    );
  }

  List<Widget> _relatedTaskTiles() {
    if (widget.tasksError != null) {
      return [
        _SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.tasksError!),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: widget.onReloadTasks,
                child: const Text('重试'),
              ),
            ],
          ),
        ),
      ];
    }
    if (!widget.tasksLoading && widget.tasks.isEmpty) {
      return const [_SectionCard(child: _Hint('当前没有与你相关的任务。'))];
    }
    return [
      for (final task in widget.tasks)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: _TaskCard(task: task, onTap: () => widget.onOpenTask(task)),
        ),
    ];
  }
}

/// 一条日志条按任务归组的结果。
class _EntryGroup {
  const _EntryGroup(this.taskName, this.entries);

  final String taskName;
  final List<JournalEntryView> entries;
}

// ── 任务页 ──────────────────────────────────────────────────────

/// 任务面：任务列表。点进去是任务详情。
class _TaskPane extends StatelessWidget {
  const _TaskPane({
    required this.tasks,
    required this.loading,
    required this.error,
    required this.onReload,
    required this.onOpenTask,
  });

  final List<TaskView> tasks;
  final bool loading;
  final String? error;
  final Future<void> Function() onReload;
  final void Function(TaskView) onOpenTask;

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Center(child: CircularProgressIndicator());
    }
    return RefreshIndicator(
      onRefresh: onReload,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '我的任务',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              Text(
                '${tasks.length} 项',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '公司任务与个人任务都在这里 —— 来源是相对你的判定，不是任务的固有属性。',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          if (error != null)
            _SectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(error!),
                  const SizedBox(height: 8),
                  OutlinedButton(onPressed: onReload, child: const Text('重试')),
                ],
              ),
            )
          else if (tasks.isEmpty)
            const _SectionCard(child: _Hint('当前没有与你相关的任务。'))
          else
            for (final task in tasks)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _TaskCard(task: task, onTap: () => onOpenTask(task)),
              ),
        ],
      ),
    );
  }
}

/// 任务详情：任务自身的信息，以及挂在该任务下的日志条。
class _TaskDetailPage extends StatefulWidget {
  const _TaskDetailPage({required this.task});

  final TaskView task;

  @override
  State<_TaskDetailPage> createState() => _TaskDetailPageState();
}

class _TaskDetailPageState extends State<_TaskDetailPage> {
  /// 列表接口不带日志条（契约里说好了「只有展开时才带」），故详情自己拉一次。
  List<JournalEntryView> _entries = const [];
  bool _loading = true;
  String? _error;

  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _load();
  }

  Future<void> _load() async {
    final taskId = widget.task.id;
    if (taskId == null) {
      setState(() {
        _loading = false;
        _error = '这条任务没有 id，取不到它的日志条。';
      });
      return;
    }

    final session = SessionScope.of(context);
    setState(() {
      _loading = true;
      _error = null;
    });

    final res = await _dispatch(
      session,
      () => session.api.apiTasksIdEntriesGet(id: taskId),
    );
    if (!mounted) return;

    setState(() {
      _loading = false;
      if (res == null) return;
      if (res.body?.success == true) {
        _entries = res.body?.data ?? const [];
      } else {
        _error = _failureOf(res, res.body?.error);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final task = widget.task;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: Text(task.name ?? '任务详情')),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _taskTags(context, task),
                    ),
                    const SizedBox(height: 12),
                    _Field(label: '详情', value: task.detail),
                    _Field(label: '创建者', value: task.creatorName),
                    _Field(
                      label: '关联人',
                      value: (task.assignees ?? const <NamedRef>[])
                          .map((a) => a.name ?? '')
                          .where((n) => n.isNotEmpty)
                          .join('、'),
                    ),
                    _Field(label: '开始时间', value: _stamp(task.startTime)),
                    _Field(label: '截止时间', value: _stamp(task.endTime)),
                    if (task.finishedAt != null)
                      _Field(label: '关闭于', value: _stamp(task.finishedAt)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Text('日志条', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(width: 8),
                Text(
                  '进度 ×${task.entryCount ?? _entries.length}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (_loading)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: CircularProgressIndicator(),
                ),
              )
            else if (_error != null)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_error!, style: TextStyle(color: scheme.error)),
                      const SizedBox(height: 8),
                      OutlinedButton(onPressed: _load, child: const Text('重试')),
                    ],
                  ),
                ),
              )
            else if (_entries.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: _Hint('这项任务下还没有日志条。日志被拆解时挂到哪个任务下，日志条就出现在哪里。'),
                ),
              )
            else
              Card(
                child: Column(
                  children: [
                    for (final entry in _entries)
                      ListTile(
                        leading: const Icon(Icons.notes_outlined),
                        title: Text(entry.content ?? ''),
                        subtitle: entry.createdAt == null
                            ? null
                            : Text('记于 ${_stamp(entry.createdAt)}'),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ── 日志编辑器 ──────────────────────────────────────────────────

/// 写 / 改一条日志。
///
/// 新建与编辑是**同一个接口、同一个页面**：服务端按「人 + 日期」决定插入还是
/// 更新，客户端因此不存在「新建第二条」这条路径 —— 每人每天至多一条是从这里
/// 落实的。
class _JournalEditorPage extends StatefulWidget {
  const _JournalEditorPage({
    required this.date,
    required this.existing,
    required this.tasks,
  });

  final DateTime date;

  /// 这一天已有的那条日志。null 表示还没写。
  final JournalView? existing;

  final List<TaskView> tasks;

  @override
  State<_JournalEditorPage> createState() => _JournalEditorPageState();
}

class _JournalEditorPageState extends State<_JournalEditorPage> {
  late final TextEditingController _todayText;
  late final TextEditingController _planText;

  /// 被引用（@）的任务。作为拆解的上下文一并给到模型，用户不必再描述一遍
  /// 这些任务是什么。
  late final Set<int> _referenced;

  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _todayText = TextEditingController(text: existing?.contentToday ?? '');
    _planText = TextEditingController(text: existing?.contentPlan ?? '');
    _referenced = <int>{
      for (final ref in existing?.referencedTasks ?? const <NamedRef>[])
        if (ref.id != null) ref.id!,
    };
  }

  @override
  void dispose() {
    _todayText.dispose();
    _planText.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy) return;
    final session = SessionScope.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });

    final res = await _dispatch(
      session,
      () => session.api.apiJournalsPost(
        body: SaveJournalRequest(
          logDate: widget.date,
          contentToday: _todayText.text.trim(),
          contentPlan: _planText.text.trim(),
          taskIds: _referenced.toList(growable: false),
        ),
      ),
    );
    if (!mounted) return;

    if (res == null) {
      setState(() => _busy = false);
      return;
    }
    if (!(res.body?.success == true)) {
      // 保存失败连着拆解与分析一起失败 —— 服务端不给「先存下来、稍后再分析」
      // 的退路，客户端也不会假装存住了。写上来的字留在框里，可以重试。
      setState(() {
        _busy = false;
        _error = _failureOf(res, res.body?.error);
      });
      return;
    }
    Navigator.of(context).pop(true);
  }

  Future<void> _pickTasks() async {
    final picked = await showModalBottomSheet<Set<int>>(
      context: context,
      isScrollControlled: true,
      builder: (_) =>
          _TaskPickerSheet(tasks: widget.tasks, selected: _referenced),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _referenced
        ..clear()
        ..addAll(picked);
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isNew = widget.existing == null;

    return Scaffold(
      appBar: AppBar(title: Text(isNew ? '写这一天的日志' : '编辑这一天的日志')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          Text(
            '${_ymd(widget.date)} 周${_weekday(widget.date)}',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 4),
          Text(
            isNew
                ? '每人每天至多一条。这一天还没有日志，保存即新建。'
                : '每人每天至多一条。这一天已有一条日志，保存即更新它，不会多出第二条。',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _todayText,
            maxLines: 6,
            minLines: 4,
            enabled: !_busy,
            decoration: const InputDecoration(
              labelText: '当天的工作',
              hintText: '今天做了什么',
              border: OutlineInputBorder(),
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _planText,
            maxLines: 6,
            minLines: 4,
            enabled: !_busy,
            decoration: const InputDecoration(
              labelText: '未来的计划',
              hintText: '接下来打算做什么',
              border: OutlineInputBorder(),
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: Text(
                  '引用任务',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              TextButton.icon(
                onPressed: _busy ? null : _pickTasks,
                icon: const Icon(Icons.add, size: 18),
                label: const Text('选择任务'),
              ),
            ],
          ),
          Text(
            '被引用的任务会作为拆解的上下文交给大模型，无需在日志里再描述它们是什么。',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          if (_referenced.isEmpty)
            const _Hint('还没有引用任何任务。')
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final id in _referenced)
                  InputChip(
                    label: Text(
                      _taskNameOf(id),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onDeleted: _busy
                        ? null
                        : () => setState(() => _referenced.remove(id)),
                  ),
              ],
            ),
          if (_error != null) ...[
            const SizedBox(height: 16),
            Card(
              color: scheme.errorContainer,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  _error!,
                  style: TextStyle(color: scheme.onErrorContainer),
                ),
              ),
            ),
          ],
          if (_busy) ...[
            const SizedBox(height: 16),
            Text(
              '保存中……服务端会在保存后立刻拆解日志条并重新分析，这一步要等大模型返回，可能耗时数十秒。',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _busy ? null : _save,
            child: _busy
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('保存'),
          ),
        ],
      ),
    );
  }

  String _taskNameOf(int id) {
    for (final task in widget.tasks) {
      if (task.id == id) return task.name ?? '任务 $id';
    }
    return '任务 $id';
  }
}

/// 引用任务的选择器。返回所选任务的 id 集合。
class _TaskPickerSheet extends StatefulWidget {
  const _TaskPickerSheet({required this.tasks, required this.selected});

  final List<TaskView> tasks;
  final Set<int> selected;

  @override
  State<_TaskPickerSheet> createState() => _TaskPickerSheetState();
}

class _TaskPickerSheetState extends State<_TaskPickerSheet> {
  late final Set<int> _picked = <int>{...widget.selected};

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.6,
      child: Column(
        children: [
          ListTile(
            title: const Text('引用任务'),
            subtitle: Text('已选 ${_picked.length} 项'),
            trailing: TextButton(
              onPressed: () => Navigator.of(context).pop(_picked),
              child: const Text('完成'),
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: widget.tasks.isEmpty
                ? const Center(child: _Hint('当前没有可引用的任务。'))
                : ListView.builder(
                    itemCount: widget.tasks.length,
                    itemBuilder: (context, index) {
                      final task = widget.tasks[index];
                      final id = task.id;
                      return CheckboxListTile(
                        value: id != null && _picked.contains(id),
                        onChanged: id == null
                            ? null
                            : (checked) => setState(() {
                                if (checked == true) {
                                  _picked.add(id);
                                } else {
                                  _picked.remove(id);
                                }
                              }),
                        title: Text(task.name ?? '未命名任务'),
                        subtitle: Text(
                          '${task.source ?? ''} · ${task.status ?? ''} · 进度 ×${task.entryCount ?? 0}',
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

// ── 历史日志 ────────────────────────────────────────────────────

/// 历史查询。选中某一天后把日期带回日志页。
class _JournalHistoryPage extends StatefulWidget {
  const _JournalHistoryPage({required this.current});

  final DateTime current;

  @override
  State<_JournalHistoryPage> createState() => _JournalHistoryPageState();
}

class _JournalHistoryPageState extends State<_JournalHistoryPage> {
  List<JournalSummary> _items = const [];
  bool _loading = true;
  String? _error;

  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _load();
  }

  Future<void> _load() async {
    final session = SessionScope.of(context);
    setState(() {
      _loading = true;
      _error = null;
    });

    final res = await _dispatch(session, session.api.apiJournalsHistoryGet);
    if (!mounted) return;

    setState(() {
      _loading = false;
      if (res == null) return;
      if (res.body?.success == true) {
        _items = res.body?.data ?? const [];
      } else {
        _error = _failureOf(res, res.body?.error);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('历史日志')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? _ErrorView(message: _error!, onRetry: _load)
          : _items.isEmpty
          ? const Center(child: _Hint('还没有任何日志。'))
          : ListView.separated(
              itemCount: _items.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final item = _items[index];
                final date = item.logDate;
                final isCurrent =
                    date != null && _dateOnly(date) == widget.current;
                return ListTile(
                  selected: isCurrent,
                  leading: const Icon(Icons.event_note_outlined),
                  title: Text(
                    date == null ? '日期缺失' : '${_ymd(date)} 周${_weekday(date)}',
                  ),
                  subtitle: Text(
                    (item.excerpt ?? '').isEmpty ? '（没有正文）' : item.excerpt!,
                  ),
                  trailing: Text('日志条 ×${item.entryCount ?? 0}'),
                  onTap: date == null
                      ? null
                      : () => Navigator.of(context).pop(date),
                );
              },
            ),
    );
  }
}

// ── 共用的小件 ──────────────────────────────────────────────────

/// 一节带标题的卡片。`padded` 为 false 时把内边距交给内容自己安排
/// —— 展开列表要把自己的标题栏贴到卡片边缘。
class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.child, this.title, this.padded = true});

  final Widget child;
  final String? title;
  final bool padded;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Text(
                title!,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
          if (padded)
            Padding(padding: const EdgeInsets.all(16), child: child)
          else
            child,
        ],
      ),
    );
  }
}

/// 日志正文的一段。空内容照实说「未填写」，不隐藏这一段
/// —— 日志的两部分是规格定死的，缺哪部分都该看得见。
class _TextCard extends StatelessWidget {
  const _TextCard({required this.title, required this.body});

  final String title;
  final String? body;

  @override
  Widget build(BuildContext context) {
    final text = (body ?? '').trim();
    return _SectionCard(
      title: title,
      child: text.isEmpty
          ? const _Hint('（未填写）')
          : Text(text, style: const TextStyle(height: 1.5)),
    );
  }
}

/// 一条任务。日志页与任务页共用。
class _TaskCard extends StatelessWidget {
  const _TaskCard({required this.task, required this.onTap});

  final TaskView task;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final detail = (task.detail ?? '').trim();
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                task.name ?? '未命名任务',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _taskTags(context, task),
              ),
              const SizedBox(height: 8),
              Text(
                '进度 ×${task.entryCount ?? 0}'
                '${(task.creatorName ?? '').isEmpty ? '' : ' · 创建者 ${task.creatorName}'}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              if (detail.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  detail,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// 任务的两个维度（来源、状态）与优先级。取值集合来自 task-management：
/// 来源只有「公司 / 个人」，状态只有「进行中 / 已关闭」，优先级只有「高 / 低」
/// —— 不做第三种取值的假设，也不在这里把它们翻译成别的词。
List<Widget> _taskTags(BuildContext context, TaskView task) {
  final scheme = Theme.of(context).colorScheme;
  final source = (task.source ?? '').trim();
  final status = (task.status ?? '').trim();
  final priority = (task.priority ?? '').trim();

  return [
    if (source.isNotEmpty)
      _Tag(
        text: source,
        background: scheme.secondaryContainer,
        foreground: scheme.onSecondaryContainer,
      ),
    if (status.isNotEmpty)
      _Tag(
        text: status,
        background: status == '已关闭'
            ? scheme.surfaceContainerHighest
            : scheme.primaryContainer,
        foreground: status == '已关闭'
            ? scheme.onSurfaceVariant
            : scheme.onPrimaryContainer,
      ),
    if (priority.isNotEmpty)
      _Tag(
        text: '$priority优先级',
        background: priority == '高'
            ? scheme.errorContainer
            : scheme.surfaceContainerHighest,
        foreground: priority == '高'
            ? scheme.onErrorContainer
            : scheme.onSurfaceVariant,
      ),
  ];
}

/// 一个小圆角标签。
class _Tag extends StatelessWidget {
  const _Tag({
    required this.text,
    required this.background,
    required this.foreground,
  });

  final String text;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(text, style: TextStyle(fontSize: 12, color: foreground)),
    );
  }
}

/// 一句说明性的小字。空态与解释都走它，免得每处各写一套样式。
class _Hint extends StatelessWidget {
  const _Hint(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: Theme.of(context).textTheme.bodySmall?.copyWith(
        color: Theme.of(context).colorScheme.onSurfaceVariant,
        height: 1.5,
      ),
    );
  }
}

/// 详情页的一行「标签：值」。值为空时明写「未填写」，不留空白。
class _Field extends StatelessWidget {
  const _Field({required this.label, required this.value});

  final String label;
  final String? value;

  @override
  Widget build(BuildContext context) {
    final text = (value ?? '').trim();
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 72,
            child: Text(
              label,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(child: Text(text.isEmpty ? '未填写' : text)),
        ],
      ),
    );
  }
}

/// 取不到数据时的样子。给一句能看的话和一个「重试」，不给空白页。
class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_outlined, size: 48, color: scheme.outline),
            const SizedBox(height: 16),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton(onPressed: onRetry, child: const Text('重试')),
          ],
        ),
      ),
    );
  }
}

/// 这一天还没有日志。写不写由用户决定，页面不假装已经有一条。
class _EmptyDayCard extends StatelessWidget {
  const _EmptyDayCard({required this.date, required this.onWrite});

  final DateTime date;
  final VoidCallback onWrite;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Icon(Icons.edit_note_outlined, size: 40, color: scheme.outline),
            const SizedBox(height: 12),
            Text(
              '${_ymd(date)} 还没有日志',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            const _Hint('每人每天至多一条：这一条写下来，这一天就只会有它。'),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onWrite,
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: const Text('写日志'),
            ),
          ],
        ),
      ),
    );
  }
}

// ── 接口与格式的小工具 ──────────────────────────────────────────

/// 发一次请求，并把「没法继续」的两种结局统一收口。
///
/// 契约客户端对非 2xx **不抛异常** —— 错误照样是一份 ApiResponse 响应体，
/// 故业务错误由调用方读 `res.body?.error`。抛出来的只有链路层失败
/// （连不上、超时、响应不合契约）。
///
/// 判成功一律看服务端给的 `body.success`，不拿 HTTP 状态码或「有没有 data」
/// 当判据 —— 成功的读操作返回的 `data: null` 是合法值（这一天还没写日志）。
///
/// 返回 null 表示会话已经交回登录页：令牌失效（401）与链路失败都走这一步，
/// 由 [Session.handleUnauthorized] 清空会话，路由随即把人送回登录页。
///
/// ⚠️ 这段与 ai_page.dart 里的同名函数是重复的。两页各自需要它，而本工程
/// 暂不为两处共用建公共文件 —— 若第三处也要用，就该提到 core 里去了。
Future<Response<T>?> _dispatch<T>(
  Session session,
  Future<Response<T>> Function() send,
) async {
  try {
    final res = await send();
    if (res.statusCode == 401) {
      await session.handleUnauthorized();
      return null;
    }
    return res;
  } catch (_) {
    await session.handleUnauthorized();
    return null;
  }
}

/// 从失败的那次响应里取一句给用户看的话。
///
/// ⚠️ 失败体的位置与直觉不同：**非 2xx 时 `body` 是 null**，响应体在
/// `res.error` 里（chopper 的约定 —— `Response.body` 只有 2xx 才有值）。而本
/// 工程的契约客户端没有配 `errorConverter`（见 core/api/api_client.dart），
/// 所以 `error` 里是**没解析过的响应体原文**。不自己解一次的话，用户看到的
/// 就是「服务端返回 502」，而不是服务端真正想说的那句 —— 服务端对失败一律
/// 返回非 2xx 且响应体与成功同构（见 GlobalExceptionHandler / ApiResponse）。
///
/// [apiError] 供「2xx 但 success=false」这一种组合用；服务端目前不走这条路，
/// 留着只是不假设它永远不走。
String _failureOf(Response<dynamic> res, ApiError? apiError) {
  final message = apiError?.message;
  if (message != null && message.isNotEmpty) return message;
  final fromError = _messageIn(res.error);
  if (fromError != null && fromError.isNotEmpty) return fromError;
  return '服务端返回 ${res.statusCode}';
}

/// 从 chopper 的 `error` 里掏出一句话。它可能是已解析的 [ApiError]、Map，
/// 也可能是原文串（本工程就是这一种）。
String? _messageIn(Object? error) {
  if (error == null) return null;
  if (error is ApiError) return error.message;
  if (error is Map) {
    final nested = error['error'];
    if (nested is Map && nested['message'] is String) {
      return nested['message'] as String;
    }
    return error['message'] is String ? error['message'] as String : null;
  }
  if (error is String) {
    final text = error.trim();
    if (text.isEmpty) return null;
    final Object? decoded;
    try {
      decoded = jsonDecode(text);
    } catch (_) {
      // 不是 JSON（网关的错误页之类）—— 原文比「服务端返回 502」有用。
      return text;
    }
    // 是 JSON 就按结构找那句话；结构对不上时不再回落到原文，免得把一坨
    // JSON 摆给用户看。
    return _messageIn(decoded);
  }
  return null;
}

/// 契约里的日期是 `yyyy-MM-dd`（`format: date`），查询参数按字符串传。
String _ymd(DateTime date) =>
    '${date.year}-${_two(date.month)}-${_two(date.day)}';

String _two(int value) => value < 10 ? '0$value' : '$value';

/// 星期几。本工程没有引 intl，也就不必为一个汉字去引一套本地化。
String _weekday(DateTime date) =>
    const ['一', '二', '三', '四', '五', '六', '日'][date.weekday - 1];

/// 日期 + 时刻。契约里的时间戳带时区，显示按本地时间。
String _stamp(DateTime? at) =>
    at == null ? '' : '${_ymd(at)} ${_two(at.hour)}:${_two(at.minute)}';

/// 只留「日」，时分秒去掉 —— 日志的维度是「人 + 日期」。
DateTime _dateOnly(DateTime at) => DateTime(at.year, at.month, at.day);
