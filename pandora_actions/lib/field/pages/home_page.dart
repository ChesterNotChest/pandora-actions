import 'dart:convert';

import 'package:flutter/material.dart';

import '../../core/api/generated/openapi.swagger.dart';
import '../../core/session/session_scope.dart';

/// 员工端主页 —— 四个板块的只读总览。
///
/// 板块口径（「他人派发 / 自己创建」× 「高 / 低」）由服务端 `/api/tasks/home`
/// 直接给出，本页不自己分桶：分桶是业务判定，客户端再判一次只会多出第二套
/// 口径。排序同理 —— 服务端已按时间优先级排好并截到十条，本页原样呈现。
///
/// 见 openspec/specs/home-dashboard。
class FieldHomePage extends StatefulWidget {
  const FieldHomePage({super.key});

  @override
  State<FieldHomePage> createState() => _FieldHomePageState();
}

class _FieldHomePageState extends State<FieldHomePage> {
  HomePanels? _panels;
  bool _loading = true;
  String? _error;

  /// 本页被 IndexedStack 保活，切走再切回不会重走 initState，而任务可能在
  /// 别处已经变了。用「重新可见」当刷新时机，规格的「新增任务后自动出现」
  /// 便落在这里。首帧的 visible 可能是 false（初始选中的不是本页），故首次
  /// 取数也一并交给它。
  bool _visible = false;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final visible = Visibility.of(context);
    final cameBack = visible && !_visible;
    _visible = visible;
    if (!visible) return;
    if (_started) {
      if (cameBack) _load(silent: true);
      return;
    }
    _started = true;
    // 推迟到本帧结束再取：didChangeDependencies 处在构建期，此刻发起只会让
    // 加载态和数据在同一帧里打架。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  /// 取四板块数据。[silent] 用于刷新：不置加载态，失败也不清掉已有数据。
  Future<void> _load({bool silent = false}) async {
    final session = SessionScope.of(context);
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final res = await session.api.apiTasksHomeGet();
      if (!mounted) return;
      if (res.statusCode == 401) {
        // 令牌已失效：交给会话清空并回登录页，本页不再报错。
        await session.handleUnauthorized();
        return;
      }
      if (!res.isSuccessful) {
        setState(() {
          _loading = false;
          _error = _failureText(res.statusCode, res.error);
        });
        return;
      }
      setState(() {
        _loading = false;
        _error = null;
        _panels = res.body?.data;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '无法连接服务端：$e';
      });
    }
  }

  /// 进某一格的完整内容。主页每格只有十条，全部在这里。
  void _openAll(String title, {required bool mine, required bool high}) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => _PanelTasksPage(title: title, mine: mine, high: high),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: scheme.primaryContainer,
        title: const Text('主页'),
        actions: [
          IconButton(
            tooltip: '刷新',
            onPressed: _loading ? null : () => _load(silent: true),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => _load(silent: true),
        child: _content(),
      ),
    );
  }

  Widget _content() {
    final panels = _panels;
    if (panels == null) {
      if (_loading) return const Center(child: CircularProgressIndicator());
      return _RetryView(
        message: _error ?? '没有取到主页数据',
        onRetry: () => _load(),
      );
    }
    return ListView(
      // 内容不满一屏时也要能下拉刷新。
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
      children: [
        if (_error != null) _ErrorBanner(message: _error!),
        _panelRow(
          left: _Panel(
            title: '他人派发 · 高',
            tasks: panels.dispatchedHigh ?? const <TaskView>[],
            onOpenAll: () => _openAll('他人派发 · 高', mine: false, high: true),
          ),
          right: _Panel(
            title: '他人派发 · 低',
            tasks: panels.dispatchedLow ?? const <TaskView>[],
            onOpenAll: () => _openAll('他人派发 · 低', mine: false, high: false),
          ),
        ),
        const SizedBox(height: 12),
        _panelRow(
          left: _Panel(
            title: '自己创建 · 高',
            tasks: panels.createdHigh ?? const <TaskView>[],
            onOpenAll: () => _openAll('自己创建 · 高', mine: true, high: true),
          ),
          right: _Panel(
            title: '自己创建 · 低',
            tasks: panels.createdLow ?? const <TaskView>[],
            onOpenAll: () => _openAll('自己创建 · 低', mine: true, high: false),
          ),
        ),
      ],
    );
  }

  /// 一横排两格。IntrinsicHeight 让两格等高 —— 否则内容多的一格会把另一格
  /// 比成半截，四格看着就不成阵了。
  Widget _panelRow({required Widget left, required Widget right}) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: left),
          const SizedBox(width: 12),
          Expanded(child: right),
        ],
      ),
    );
  }
}

/// 一个板块。标题可点，进该格的完整内容 ——
/// openspec/specs/field-navigation 要求每个板块都有这个入口。
class _Panel extends StatelessWidget {
  const _Panel({
    required this.title,
    required this.tasks,
    required this.onOpenAll,
  });

  final String title;
  final List<TaskView> tasks;
  final VoidCallback onOpenAll;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: onOpenAll,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall,
                    ),
                  ),
                  Text(
                    '全部',
                    style: theme.textTheme.labelSmall
                        ?.copyWith(color: scheme.primary),
                  ),
                  Icon(Icons.chevron_right, size: 16, color: scheme.primary),
                ],
              ),
            ),
          ),
          const Divider(height: 1),
          if (tasks.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Text(
                '暂无任务',
                textAlign: TextAlign.center,
                style: theme.textTheme.labelSmall
                    ?.copyWith(color: scheme.outline),
              ),
            )
          else
            for (var i = 0; i < tasks.length; i++) ...[
              _TaskTile(task: tasks[i]),
              if (i < tasks.length - 1)
                const Divider(height: 1, indent: 10, endIndent: 10),
            ],
        ],
      ),
    );
  }
}

/// 一条任务。点一下就地向下展开：详情 + 挂在该任务下的日志条。
///
/// 主页接口为了四格各十条把日志条省掉了，只给了条数，故展开时单独取一次
/// `/api/tasks/:id/entries`；取过一次就留着，反复展开不再请求。
class _TaskTile extends StatefulWidget {
  const _TaskTile({required this.task});

  final TaskView task;

  @override
  State<_TaskTile> createState() => _TaskTileState();
}

class _TaskTileState extends State<_TaskTile> {
  bool _expanded = false;

  /// null 表示还没取过 —— 与「取到但是空的」是两回事，前者要说话，后者不
  /// 占版面。
  List<JournalEntryView>? _entries;
  bool _loadingEntries = false;
  String? _entriesError;

  void _toggle() {
    setState(() => _expanded = !_expanded);
    if (_expanded && _entries == null && !_loadingEntries) _loadEntries();
  }

  Future<void> _loadEntries() async {
    final taskId = widget.task.id;
    if (taskId == null) {
      // 没有 id 就没有可取的日志条，按「一条都没有」处理。
      setState(() => _entries = const <JournalEntryView>[]);
      return;
    }
    final session = SessionScope.of(context);
    setState(() {
      _loadingEntries = true;
      _entriesError = null;
    });
    try {
      final res = await session.api.apiTasksIdEntriesGet(id: taskId);
      if (!mounted) return;
      if (res.statusCode == 401) {
        await session.handleUnauthorized();
        return;
      }
      if (!res.isSuccessful) {
        setState(() {
          _loadingEntries = false;
          _entriesError = _failureText(res.statusCode, res.error);
        });
        return;
      }
      setState(() {
        _loadingEntries = false;
        _entries = res.body?.data ?? const <JournalEntryView>[];
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingEntries = false;
        _entriesError = '无法连接服务端：$e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final task = widget.task;
    final name = task.name?.trim();
    final priority = task.priority;
    return InkWell(
      onTap: _toggle,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 8, 6, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    (name == null || name.isEmpty) ? '未命名任务' : name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium,
                  ),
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
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (priority != null)
                  _Tag(text: priority, emphasis: priority == '高'),
                if (task.status != null) _Tag(text: task.status!),
                Text(
                  _deadlineText(task),
                  style: theme.textTheme.labelSmall
                      ?.copyWith(color: scheme.outline),
                ),
              ],
            ),
            if (_expanded) _detail(context),
          ],
        ),
      ),
    );
  }

  Widget _detail(BuildContext context) {
    final theme = Theme.of(context);
    final task = widget.task;
    final detail = task.detail?.trim();
    final assignees = <String>[
      for (final a in task.assignees ?? const <NamedRef>[])
        if ((a.name ?? '').isNotEmpty) a.name!,
    ];
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            (detail == null || detail.isEmpty) ? '无详情' : detail,
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 6),
          _field(context, '来源', task.source),
          _field(context, '创建者', task.creatorName),
          _field(context, '开始', _dateTimeText(task.startTime)),
          _field(context, '截止', _dateTimeText(task.endTime)),
          _field(context, '关联人', assignees.isEmpty ? '无' : assignees.join('、')),
          _field(context, '日志条', '${task.entryCount ?? 0} 条'),
          _entriesSection(context),
        ],
      ),
    );
  }

  Widget _field(BuildContext context, String label, String? value) {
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

  /// 日志条：有则展示、无则不展示（规格原话）。任务可以先建、日志后到，
  /// 故两者各自独立。
  Widget _entriesSection(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    if (_loadingEntries) {
      return const Padding(
        padding: EdgeInsets.only(top: 6),
        child: Row(
          children: [
            SizedBox(
              width: 12,
              height: 12,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            SizedBox(width: 8),
            Text('正在取日志条…', style: TextStyle(fontSize: 11)),
          ],
        ),
      );
    }
    final error = _entriesError;
    if (error != null) {
      return Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Row(
          children: [
            Expanded(
              child: Text(
                error,
                style: theme.textTheme.labelSmall
                    ?.copyWith(color: scheme.error),
              ),
            ),
            TextButton(
              onPressed: _loadEntries,
              child: const Text('重试'),
            ),
          ],
        ),
      );
    }
    final entries = _entries;
    if (entries == null || entries.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 8),
        Text('日志条', style: theme.textTheme.labelMedium),
        for (final entry in entries) _entryCard(context, entry),
      ],
    );
  }

  Widget _entryCard(BuildContext context, JournalEntryView entry) {
    final theme = Theme.of(context);
    final content = entry.content?.trim();
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _dateTimeText(entry.createdAt),
            style: theme.textTheme.labelSmall
                ?.copyWith(color: theme.colorScheme.outline),
          ),
          const SizedBox(height: 2),
          Text(
            (content == null || content.isEmpty) ? '（无内容）' : content,
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

/// 某一格的完整内容。
///
/// `/api/tasks/home` 每格只回十条（截断在服务端），要看全部得另取：
/// `/api/tasks` 给的是当前用户可见的全部任务，本页按与板块同一口径
/// （来源 × 优先级）在本地筛，于是「完整内容」恒为那一格的超集。
///
/// 判据用的是 source 与 priority 两个展示值 —— 契约里没有枚举码，
/// 「公司 / 个人」与「高 / 低」是仅有的信号。
class _PanelTasksPage extends StatefulWidget {
  const _PanelTasksPage({
    required this.title,
    required this.mine,
    required this.high,
  });

  final String title;
  final bool mine;
  final bool high;

  @override
  State<_PanelTasksPage> createState() => _PanelTasksPageState();
}

class _PanelTasksPageState extends State<_PanelTasksPage> {
  List<TaskView>? _tasks;
  bool _loading = true;
  String? _error;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  Future<void> _load({bool silent = false}) async {
    final session = SessionScope.of(context);
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final res = await session.api.apiTasksGet();
      if (!mounted) return;
      if (res.statusCode == 401) {
        await session.handleUnauthorized();
        return;
      }
      if (!res.isSuccessful) {
        setState(() {
          _loading = false;
          _error = _failureText(res.statusCode, res.error);
        });
        return;
      }
      // 服务端给的就是时间优先级序，筛完仍是这个序，不重排。
      final all = res.body?.data ?? const <TaskView>[];
      setState(() {
        _loading = false;
        _error = null;
        _tasks = [
          for (final task in all)
            if (_isMine(task) == widget.mine &&
                _isHigh(task) == widget.high)
              task,
        ];
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '无法连接服务端：$e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: scheme.primaryContainer,
        title: Text(widget.title),
      ),
      body: RefreshIndicator(
        onRefresh: () => _load(silent: true),
        child: _content(),
      ),
    );
  }

  Widget _content() {
    final tasks = _tasks;
    if (tasks == null) {
      if (_loading) return const Center(child: CircularProgressIndicator());
      return _RetryView(
        message: _error ?? '没有取到任务',
        onRetry: () => _load(),
      );
    }
    if (tasks.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          const SizedBox(height: 120),
          Center(
            child: Text(
              '该板块暂无任务',
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(color: Theme.of(context).colorScheme.outline),
            ),
          ),
        ],
      );
    }
    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: tasks.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (_, index) => _TaskTile(task: tasks[index]),
    );
  }
}

/// 任务是「自己创建」还是「他人派发」——服务端算好放在 source 上的相对判定。
bool _isMine(TaskView task) => task.source == '个人';

bool _isHigh(TaskView task) => task.priority == '高';

/// 一行里最要紧的是截止：排期比优先级更能说明「什么时候要」。
String _deadlineText(TaskView task) {
  final end = task.endTime;
  if (end == null) return '无截止';
  return '截止 ${end.month}-${end.day}';
}

/// 标签。优先级为「高」时着色 —— 四个板块只是按优先级分了上下，格内仍有
/// 高有低，不着色的话一眼看不出哪条更急。
class _Tag extends StatelessWidget {
  const _Tag({required this.text, this.emphasis = false});

  final String text;
  final bool emphasis;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final color = emphasis ? scheme.error : scheme.outline;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        border: Border.all(color: color),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        text,
        style: theme.textTheme.labelSmall?.copyWith(color: color),
      ),
    );
  }
}

/// 列表还能用、只是刷新失败时的一条提示横幅：不清屏，别把已经看到的数据
/// 换成一张错误页。
class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        message,
        style: TextStyle(color: scheme.onErrorContainer, fontSize: 12),
      ),
    );
  }
}

class _RetryView extends StatelessWidget {
  const _RetryView({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off, size: 48, color: scheme.outline),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton.tonal(
              onPressed: onRetry,
              child: const Text('重试'),
            ),
          ],
        ),
      ),
    );
  }
}

/// 把非 2xx 的响应翻成一句给人看的话。
///
/// 客户端的装配处没装 errorConverter，故失败时 `res.body` 恒为 null、
/// `res.error` 是原始响应体。服务端的错误体与成功体同构
/// （`{success, data, error}`），所以把它当 JSON 解一次就能拿到服务端写的
/// 那句话；解不开时退回状态码。
String _failureText(int statusCode, Object? error) {
  if (error is String && error.isNotEmpty) {
    try {
      final body = jsonDecode(error);
      if (body is Map) {
        final detail = body['error'];
        if (detail is Map) {
          final message = detail['message'];
          if (message is String && message.isNotEmpty) return message;
        }
      }
    } catch (_) {
      // 不是 JSON 就当作纯文本，例如网关回的错误页。
    }
  }
  return '请求失败（HTTP $statusCode）';
}

/// 时间一律按本地时区呈现：服务端给的是 LocalDateTime，没有时区可言。
String _dateTimeText(DateTime? value) {
  if (value == null) return '未设置';
  return '${value.year}-${_two(value.month)}-${_two(value.day)} '
      '${_two(value.hour)}:${_two(value.minute)}';
}

String _two(int value) => value.toString().padLeft(2, '0');
