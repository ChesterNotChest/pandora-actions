import 'dart:convert';

import 'package:chopper/chopper.dart';
import 'package:flutter/material.dart';

import '../../core/api/generated/openapi.swagger.dart';
import '../../core/session/session.dart';
import '../../core/session/session_scope.dart';
import '../../core/widgets/drag_text.dart';
import 'task_create_page.dart';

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

  /// 进任务详情。回来时列表不自动重取 —— 只有详情页真的把任务改了
  /// （标记完成 / 重新打开）才会回调过来（见 [_TaskDetailPage.onTaskChanged]）。
  void _openTask(TaskView task) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => _TaskDetailPage(task: task, onTaskChanged: _loadTasks),
      ),
    );
  }

  /// 新建任务。入口是任务面右上角那颗 ＋（规格「公司成员均可创建任务」，
  /// 草图上画在「任务」那一面顶部右侧）。
  ///
  /// 回来时若存下来了就重取一次列表，新建的那条随之出现 —— 不在本地往
  /// `_tasks` 里塞一条：这一面对「与我相关的任务」的口径完全归服务端
  /// （含来源判定），本地插一条就是第二套口径。
  Future<void> _openTaskCreator() async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const FieldTaskCreatePage()),
    );
    if (created != true || !mounted) return;
    await _loadTasks();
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
            onCreate: _openTaskCreator,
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

/// 日志面：日志原文、按日期切换、历史查询，以及与当前用户相关的任务。
///
/// 这一面上「原文 → 日志条」的关系只走**任务**这一层中介：
/// 上面是这条日志的原文（当天的工作 + 未来的计划），下面是与我相关的任务，
/// **点开一项任务就地展开它挂着的日志条**。看的人因此能看到这样一条线：
/// 写下的原文 → 被拆到哪几项任务上 → 展开那行看到具体拆出了什么。
///
/// 日志条此前在这上面另有一个聚合区块，与任务下的列表是同一份数据的两种
/// 呈现 —— 冗余之外，还让「这些条目是从上面那段原文拆出来的」这件事更难看
/// 出来：它们看着像凭空挂在任务下的几条备注。故只留任务这一处。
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
            _originalCard(context, journal),
            const SizedBox(height: 12),
            _referencedCard(context, journal),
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
          ..._relatedTaskTiles(journal),
        ],
      ),
    );
  }

  /// 日志原文 —— 当天的工作与未来的计划两段，合起来才是这条日志的正文。
  ///
  /// 两段合成一张卡，是因为**拆解针对的是整条日志**，不是其中某一段：把它
  /// 拆成两张卡，读者会以为日志条是从某一张里出来的。规格把日志定死为这两
  /// 部分，故缺哪一段都明写「（未填写）」，不藏起来。
  ///
  /// 段内的换行照用户写的原样分段（只吃掉空行与首尾空白），一段一行地摆 ——
  /// 原文本身是几百字的一坨时，不分段读不下去。
  Widget _originalCard(BuildContext context, JournalView journal) {
    return _SectionCard(
      title: '日志原文',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _OriginalPart(title: '当天的工作', body: journal.contentToday),
          const SizedBox(height: 14),
          _OriginalPart(title: '未来的计划', body: journal.contentPlan),
          const SizedBox(height: 14),
          const _Hint(
            '保存时服务端把这条原文交给大模型，拆成日志条后按任务挂到下面 —— '
            '展开一项任务，就看得见这段原文拆到它名下的条目。',
          ),
        ],
      ),
    );
  }

  /// 「引用任务」——本条日志引用（@）到的任务，就是编辑时勾的那些。
  ///
  /// 服务端把「引用」与「日志条」分开存：引用是用户的动作，日志条是模型拆解
  /// 的结果，勾了而模型没提到的任务照样在。这里因此不自己算这份清单 —— 服务端
  /// 给哪几项就摆哪几项，客户端补一个更好看的列表出来只会与服务端不一致。
  Widget _referencedCard(BuildContext context, JournalView journal) {
    final refs = journal.referencedTasks ?? const <NamedRef>[];
    // 卡片没单独配过色，就是 M3 那个默认容器色（与日历里那条渐隐边同一个取法）。
    final theme = Theme.of(context);
    final cardColor =
        theme.cardTheme.color ?? theme.colorScheme.surfaceContainerLow;
    return _SectionCard(
      title: '引用任务',
      child: refs.isEmpty
          ? const _Hint('这条日志还没有引用任务。编辑时勾一项已有任务，它就出现在这里。')
          // 单行横向可拖，不换行。
          //
          // 原先用 Wrap 折行，任务名一长卡片就被撑高、每行个数还不一样，看着
          // 参差；而截断成省略号又看不到全名。横向可拖两头都顾上：行高恒定，
          // 内容一个不少。手势与提示都交给主页任务名同款的那一份实现
          // （[DragStrip]，见 openspec/specs/design-language）—— 同一种
          // 「放不下」在各处应当是同一个动作、同一套提示。
          //
          // 底色取卡片自己的：渐隐盖在标签条上，融不进卡片底色就会显出一块
          // 脏印子。
          : DragStrip(
              fadeColor: cardColor,
              child: Row(
                children: [
                  for (var i = 0; i < refs.length; i++) ...[
                    if (i > 0) const SizedBox(width: 8),
                    Chip(
                      avatar: const Icon(Icons.link, size: 16),
                      label: Text(refs[i].name ?? '任务 ${refs[i].id}'),
                    ),
                  ],
                ],
              ),
            ),
    );
  }

  Widget _relatedTasksHeader(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text('与我相关的任务', style: theme.textTheme.titleMedium),
            const SizedBox(width: 8),
            if (widget.tasksLoading)
              const SizedBox(
                height: 14,
                width: 14,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            else
              Text('${widget.tasks.length} 项', style: theme.textTheme.bodySmall),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          '点一项任务即展开：任务自身的信息，加上本页这条日志拆给它的日志条。',
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }

  /// 与我相关的任务，一行一项，**点开就地展开它挂着的日志条**。
  ///
  /// 日志条不再单独成区块。此前它既在这里（任务 + 进度 × n）又在上面列一遍，
  /// 同一份数据两种呈现，看的人反而不明白那些条目与上面的原文是什么关系。
  /// 现在关系只有一条路径：**原文 → 被拆到哪些任务 → 展开那行看到拆出了什么**。
  ///
  /// 展开的内容只取**本页这条日志**的日志条（`journal.entries` 里 taskId 相符
  /// 的那些），不取任务的全部。理由就是上面那条路径：这一天看到的东西，应当
  /// 是这一天的原文拆出来的。任务累计了多少条另有交代（见 [_RelatedTaskTile]），
  /// 不至于被误读成「这项任务只有这几条」。
  ///
  /// 服务端给的关联清单若漏了某条日志条的任务，这里补一行出来 —— 日志条不该
  /// 因为清单不全而凭空消失（那一行没有任务可展示，只有名字与条目）。
  List<Widget> _relatedTaskTiles(JournalView? journal) {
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
    if (widget.tasksLoading) return const [];

    final entriesByTask = <int, List<JournalEntryView>>{};
    for (final entry in journal?.entries ?? const <JournalEntryView>[]) {
      final taskId = entry.taskId;
      if (taskId == null) continue;
      entriesByTask.putIfAbsent(taskId, () => <JournalEntryView>[]).add(entry);
    }

    final rows = <Widget>[];
    final listed = <int>{};
    for (final task in widget.tasks) {
      final id = task.id;
      if (id != null) listed.add(id);
      final entries = id == null
          ? const <JournalEntryView>[]
          : (entriesByTask[id] ?? const <JournalEntryView>[]);
      rows.add(
        _row(
          name: task.name ?? '未命名任务',
          task: task,
          entries: entries,
          journalWritten: journal != null,
        ),
      );
    }
    for (final taskId in entriesByTask.keys) {
      if (listed.contains(taskId)) continue;
      rows.add(
        _row(
          name: entriesByTask[taskId]!.first.taskName ?? '任务 $taskId',
          task: null,
          entries: entriesByTask[taskId]!,
          journalWritten: true,
        ),
      );
    }

    if (rows.isEmpty) {
      return const [_SectionCard(child: _Hint('当前没有与你相关的任务。'))];
    }
    return rows;
  }

  Widget _row({
    required String name,
    required TaskView? task,
    required List<JournalEntryView> entries,
    required bool journalWritten,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: _RelatedTaskTile(
        name: name,
        task: task,
        entries: entries,
        journalWritten: journalWritten,
        onOpenTask: task == null ? null : () => widget.onOpenTask(task),
      ),
    );
  }
}

/// 日志原文里的一段（当天的工作 / 未来的计划）。
///
/// 用户写的换行原样保留：几百字的原文不分段读不下去，而分段只吃掉空行与
/// 首尾空白，一个字不改。
class _OriginalPart extends StatelessWidget {
  const _OriginalPart({required this.title, required this.body});

  final String title;
  final String? body;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final paragraphs = <String>[
      for (final line in (body ?? '').split('\n'))
        if (line.trim().isNotEmpty) line.trim(),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 3,
              height: 13,
              margin: const EdgeInsets.only(right: 7),
              decoration: BoxDecoration(
                color: theme.colorScheme.primary,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Text(
              title,
              style: theme.textTheme.titleSmall
                  ?.copyWith(color: theme.colorScheme.primary),
            ),
          ],
        ),
        const SizedBox(height: 6),
        if (paragraphs.isEmpty)
          const _Hint('（未填写）')
        else
          for (var i = 0; i < paragraphs.length; i++)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : 6),
              child: Text(
                paragraphs[i],
                style: theme.textTheme.bodyMedium?.copyWith(height: 1.6),
              ),
            ),
      ],
    );
  }
}

/// 「与我相关的任务」里的一行。点一下就地展开：任务自身的信息 + 本页日志
/// 拆给它的日志条。
///
/// 交互与员工端主页的任务行**是同一套**（点行展开、箭头翻转、浅底托住展开的
/// 内容）—— 两处做的本来就是同一件事：看一项任务挂着的日志条。差别只在本行
/// 展开的日志条限于本页这一天（见 [_JournalPaneState._relatedTaskTiles]）。
class _RelatedTaskTile extends StatefulWidget {
  const _RelatedTaskTile({
    required this.name,
    required this.task,
    required this.entries,
    required this.journalWritten,
    required this.onOpenTask,
  });

  /// 行上显示的名字。任务本体不在 [task] 里时（关联清单不全的那种），
  /// 名字取自它名下的日志条。
  final String name;

  /// 任务本体。null 表示这一行只为日志条而存在，没有任务可展示。
  final TaskView? task;

  /// **本页这条日志**拆出来、挂在这项任务下的日志条。
  final List<JournalEntryView> entries;

  /// 这一天有没有日志。没有时不摆「这条没有被拆到」的说法。
  final bool journalWritten;

  final VoidCallback? onOpenTask;

  @override
  State<_RelatedTaskTile> createState() => _RelatedTaskTileState();
}

class _RelatedTaskTileState extends State<_RelatedTaskTile> {
  bool _expanded = false;

  int get _fromJournal => widget.entries.length;

  /// 任务名下的日志条总数。服务端给了 entryCount 就用它 —— 那才是全量；
  /// 没给就退回本页拆出的条数，不假装知道更多。
  int get _totalEntries => widget.task?.entryCount ?? _fromJournal;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final task = widget.task;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => setState(() => _expanded = !_expanded),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(widget.name, style: theme.textTheme.titleMedium),
                  ),
                  AnimatedRotation(
                    turns: _expanded ? 0.5 : 0,
                    duration: const Duration(milliseconds: 150),
                    child: Icon(
                      Icons.expand_more,
                      size: 18,
                      color: scheme.outline,
                    ),
                  ),
                ],
              ),
              if (task != null) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _taskTags(context, task),
                ),
              ],
              const SizedBox(height: 6),
              // 有没有本页的日志条一眼可见 —— 这决定要不要展开看。
              Row(
                children: [
                  Icon(
                    _fromJournal > 0 ? Icons.notes_outlined : Icons.remove,
                    size: 12,
                    color: scheme.outline,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    _entriesSummary(),
                    style: theme.textTheme.labelSmall
                        ?.copyWith(color: scheme.outline),
                  ),
                ],
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 150),
                curve: Curves.easeOut,
                alignment: Alignment.topCenter,
                child: _expanded
                    ? _detail(context)
                    : const SizedBox(width: double.infinity),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 收起时那一行小字：本页这条日志在这项任务上拆出了几条。
  String _entriesSummary() {
    if (_fromJournal > 0) return '本页日志拆出 ×$_fromJournal';
    if (!widget.journalWritten) return '这一天还没有日志';
    return '本页日志未拆到这项任务';
  }

  Widget _detail(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final task = widget.task;
    final detail = (task?.detail ?? '').trim();
    final assignees = <String>[
      for (final a in task?.assignees ?? const <NamedRef>[])
        if ((a.name ?? '').isNotEmpty) a.name!,
    ];

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(
        // 浅底一块：展开的内容与收起时那一行在视觉上分开。
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (task == null)
            const _Hint('这项任务不在上面的相关任务列表里 —— 服务端给的关联里没有它，但本页日志确实有拆到它名下的日志条，故照实列出。')
          else ...[
            Text(
              detail.isEmpty ? '无详情' : detail,
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 6),
            _meta(context, '来源', task.source),
            _meta(context, '创建者', task.creatorName),
            _meta(context, '开始', _stamp(task.startTime)),
            _meta(context, '截止', _stamp(task.endTime)),
            _meta(context, '关联人', assignees.isEmpty ? '无' : assignees.join('、')),
          ],
          const SizedBox(height: 8),
          Text('本页日志拆出的日志条', style: theme.textTheme.labelMedium),
          if (widget.entries.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: _Hint(_noEntryHint()),
            )
          else ...[
            for (final entry in widget.entries) _entryCard(context, entry),
            // 任务累计的条数与本页拆出的条数往往不等 —— 说清楚差在哪，
            // 免得被读成「这项任务只有这几条」。
            if (_totalEntries > _fromJournal)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  '这项任务名下共 $_totalEntries 条，其余来自其它日期的日志。',
                  style: theme.textTheme.labelSmall
                      ?.copyWith(color: scheme.outline),
                ),
              ),
          ],
          if (widget.onOpenTask != null) ...[
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: widget.onOpenTask,
                child: const Text('打开任务详情'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// 这一项任务下没有本页拆出的日志条时的那句话。
  ///
  /// 三种情形分开说：这一天没写日志、这条日志没拆到它、以及它名下的条目
  /// 都来自别的日期 —— 都指向「为什么这里空着」，比一句「暂无」有用。
  String _noEntryHint() {
    if (!widget.journalWritten) {
      return '这一天还没有日志，也就还没有从原文拆出的日志条。';
    }
    if (_totalEntries > 0) {
      return '这条日志没有拆到这项任务。它名下的 $_totalEntries 条来自其它日期的日志。';
    }
    return '这条日志没有拆到这项任务。';
  }

  Widget _meta(BuildContext context, String label, String? value) {
    final theme = Theme.of(context);
    final text = (value == null || value.isEmpty) ? '—' : value;
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Text(
        '$label：$text',
        style: theme.textTheme.labelSmall
            ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
      ),
    );
  }

  /// 一条日志条：记于何时 + 内容。它是这条日志被拆解出的产物，
  /// 故用页面底色从浅底里反衬出来，与任务信息分得开。
  Widget _entryCard(BuildContext context, JournalEntryView entry) {
    final theme = Theme.of(context);
    final content = (entry.content ?? '').trim();
    final at = entry.createdAt;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            at == null ? '（无时间）' : '记于 ${_stamp(at)}',
            style: theme.textTheme.labelSmall
                ?.copyWith(color: theme.colorScheme.outline),
          ),
          const SizedBox(height: 2),
          Text(
            content.isEmpty ? '（无内容）' : content,
            style: theme.textTheme.bodySmall?.copyWith(height: 1.5),
          ),
        ],
      ),
    );
  }
}

// ── 任务页 ──────────────────────────────────────────────────────

/// 任务面：任务列表。点进去是任务详情。
///
/// 右上角那颗 ＋ 是**创建任务的入口**（规格「公司成员均可创建任务」：任一
/// 公司成员都能创建，不因职位高低被排除）。它只出现在这一面 —— 草图上画的
/// 就是「任务」那一面的顶部右侧，日志面没有它。
class _TaskPane extends StatelessWidget {
  const _TaskPane({
    required this.tasks,
    required this.loading,
    required this.error,
    required this.onReload,
    required this.onOpenTask,
    required this.onCreate,
  });

  final List<TaskView> tasks;
  final bool loading;
  final String? error;
  final Future<void> Function() onReload;
  final void Function(TaskView) onOpenTask;
  final VoidCallback onCreate;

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
              // 创建任务的入口。图标按钮只有图标，故给它一句 tooltip：那既是
              // 无障碍读屏要的，也是全量点按用例认它的名字。
              IconButton(
                onPressed: onCreate,
                icon: const Icon(Icons.add_circle_outline),
                tooltip: '新建任务',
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

/// 任务详情：任务自身的信息、创建者能做的那个动作，以及挂在该任务下的日志条。
///
/// 「标记完成 / 重新打开」是 task-management 里「创建者标记完成」那条：创建者
/// 能把任务关掉（状态转为「已关闭」），关掉的能再打开。**是不是创建者由服务端
/// 判**，本页只按服务端给的来源决定那颗按钮摆不摆出来（见 [_createdByMe]）。
class _TaskDetailPage extends StatefulWidget {
  const _TaskDetailPage({required this.task, required this.onTaskChanged});

  /// 这条任务。进这一层时是列表里带过来的那一份，本页自己不就地改它 ——
  /// 服务端重新给一份时整份换掉（见 [_TaskDetailPageState._task]）。
  final TaskView task;

  /// 任务在服务端变了之后跑一下。外层据此**重取**列表，那一张卡上的状态与
  /// 关闭时间才跟着变 —— 传的是「你去重取」，不是「改成什么样」，口径归服务端。
  final Future<void> Function() onTaskChanged;

  @override
  State<_TaskDetailPage> createState() => _TaskDetailPageState();
}

class _TaskDetailPageState extends State<_TaskDetailPage> {
  /// 任务本体。列表带过来的那份只是**初值**：标记完成 / 重新打开之后，按
  /// 服务端重新给的一份整份换掉。状态与关闭时间是服务端的事实，不在这里就地
  /// 改一份「我以为的」出来 —— 改了就是第二套口径，与「新建成功后重取列表」
  /// 是同一条规矩。
  late TaskView _task = widget.task;

  /// 列表接口不带日志条（契约里说好了「只有展开时才带」），故详情自己拉一次。
  List<JournalEntryView> _entries = const [];
  bool _loading = true;
  String? _error;

  /// 那个动作正跑着。期间把那颗按钮置灰：完成与重开都是写操作，连点两下
  /// 第二下必然被服务端拒（「该任务已经是已关闭状态」），那不是用户想看的。
  bool _acting = false;

  /// 动作失败时服务端说的那句话。**原样摆出来**，不换成本地拼的一句 ——
  /// 判这一条成不成的是服务端，本页在权限上没有判断权（见 [_createdByMe]）。
  String? _actionError;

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

  /// 标记完成 / 重新打开。一个动作的两个方向：任务开着就关掉，关着就重开 ——
  /// 与 `POST /api/tasks/{id}/finish` 与 `/reopen` 一一对应。
  ///
  /// 成不成由服务端说了算（只有创建者能标记完成），本页不自己判这一条：
  /// 被拒了就把服务端那句话摆出来，任务的状态一个字都不动。
  Future<void> _toggleFinished() async {
    if (_acting) return;
    final taskId = _task.id;
    if (taskId == null) {
      setState(() => _actionError = '这条任务没有 id，标记不了完成。');
      return;
    }

    final session = SessionScope.of(context);
    final closed = _isClosed(_task);
    setState(() {
      _acting = true;
      _actionError = null;
    });

    final res = await _dispatch(
      session,
      () => closed
          ? session.api.apiTasksIdReopenPost(id: taskId)
          : session.api.apiTasksIdFinishPost(id: taskId),
    );
    if (!mounted) return;
    if (res == null) {
      // 会话已交回登录页，这一页不必再说什么。
      setState(() => _acting = false);
      return;
    }
    if (res.body?.success != true) {
      setState(() {
        _acting = false;
        _actionError = _failureOf(res, res.body?.error);
      });
      return;
    }

    // 成功了也只是**重取**：这条任务重新问一次服务端，外层那份列表也一样。
    await _reloadTask();
    if (!mounted) return;
    await widget.onTaskChanged();
  }

  /// 把这条任务重新问一次服务端，用它的那份换掉手里这份。
  ///
  /// 标记完成只回「成功」，改成了什么样以这次重取的为准 —— 客户端的任务是
  /// 如实呈现，不是替服务端记住状态。
  Future<void> _reloadTask() async {
    final taskId = _task.id;
    if (taskId == null) return;

    final session = SessionScope.of(context);
    final res = await _dispatch(
      session,
      () => session.api.apiTasksIdGet(id: taskId),
    );
    if (!mounted) return;
    if (res == null) {
      setState(() => _acting = false);
      return;
    }
    if (res.body?.success != true) {
      setState(() {
        _acting = false;
        _actionError = _failureOf(res, res.body?.error);
      });
      return;
    }
    setState(() {
      _acting = false;
      _task = res.body?.data ?? _task;
    });
  }

  @override
  Widget build(BuildContext context) {
    final task = _task;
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
            // 创建者的那个动作。别人看这一页时这一块根本不出现 —— 见
            // [_createdByMe]：只按服务端给的那句话决定摆不摆。
            if (_createdByMe(task)) ...[
              const SizedBox(height: 12),
              _actionButton(),
            ],
            if (_actionError != null) ...[
              const SizedBox(height: 12),
              _actionErrorCard(_actionError!),
            ],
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

  /// 那个动作本身。任务关着就是「重新打开」，开着就是「标记完成」——
  /// 两个方向不会同时出现，故只有一颗按钮。
  ///
  /// 关掉是这一页的正事，给实心那颗；重新打开是把关掉撤回，用描边那颗 ——
  /// 两个方向轻重不同，形态上就该看得出来。文案不随 `_acting` 变（只置灰），
  /// 免得按钮上的字在点按过程中跳一下。
  Widget _actionButton() {
    final closed = _isClosed(_task);
    final icon = _acting
        ? const SizedBox(
            height: 16,
            width: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : Icon(closed ? Icons.refresh : Icons.check_circle_outline, size: 18);
    final label = Text(closed ? '重新打开' : '标记完成');
    return SizedBox(
      width: double.infinity,
      child: closed
          ? OutlinedButton.icon(
              onPressed: _acting ? null : _toggleFinished,
              icon: icon,
              label: label,
            )
          : FilledButton.icon(
              onPressed: _acting ? null : _toggleFinished,
              icon: icon,
              label: label,
            ),
    );
  }

  /// 服务端把那一次动作拒了时它说的那句话。与编辑器里的报错同一形态 ——
  /// 这一页的报错只有这一种样子。
  Widget _actionErrorCard(String message) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      color: scheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Text(
          message,
          style: TextStyle(color: scheme.onErrorContainer),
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

/// 一节带标题的卡片。
class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.child, this.title});

  final Widget child;
  final String? title;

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
          Padding(padding: const EdgeInsets.all(16), child: child),
        ],
      ),
    );
  }
}

/// 一条任务。任务面用它 —— 点进去是该任务的详情。
///
/// 日志面的「与我相关的任务」不再用它：那边的行点开是**就地展开**（见
/// [_RelatedTaskTile]），与员工端主页的任务行是同一套交互。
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
        background: _isClosed(task)
            ? scheme.surfaceContainerHighest
            : scheme.primaryContainer,
        foreground: _isClosed(task)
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

/// 这条任务关没关。状态只有「进行中 / 已关闭」两种取值（task-management），
/// 故不与「已关闭」相等的就是进行中，不存在第三种。
bool _isClosed(TaskView task) => (task.status ?? '').trim() == '已关闭';

/// 这条任务是不是我创建的 —— 直接读服务端给的「来源」。
///
/// task-management 把来源定成**相对当前用户的判定**：自己创建的 → 「个人」，
/// 他人派发的 → 「公司」，由服务端按**发起这次请求的人**算好放在这个字段上。
/// 所以「来源是个人」与「创建者是我」是同一件事，客户端不必、也不该自己拿
/// `creatorId` 与本地记的用户 id 再比一次 —— 那是第二套口径，本地那份用户
/// 信息没到位时还会判错。
///
/// ⚠️ 它只用来决定「标记完成 / 重新打开」那颗按钮**摆不摆出来**，不是权限
/// 实现：判权限的是服务端（`POST /api/tasks/{id}/finish` 自己认创建者，
/// 见 task-management 的「非创建者不能标记完成」）。这里判错（数据漂移、
/// 来源字段缺了）最坏是按钮少摆一颗或多摆一颗；真点下去时服务端若拒了，
/// 页面把它的那句话照实摆出来（见 [_TaskDetailPageState._toggleFinished]）。
bool _createdByMe(TaskView task) => (task.source ?? '').trim() == '个人';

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
