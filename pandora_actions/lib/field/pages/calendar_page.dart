import 'dart:convert';

import 'package:flutter/material.dart';

import '../../core/api/generated/openapi.swagger.dart';
import '../../core/session/session_scope.dart';

/// 员工端视图页 —— 默认月视图：**月标题 + 周条 + 当日列表**。
///
/// 这个形态照的是需求材料里作为「月视图好实践」的那张参考图（见
/// openspec/specs/calendar-view 的「月视图的样子」）：大号月份标题、一条
/// 周一…周日的横向周条（日号 + 有安排的日带彩色圆点）、以及所选那一日的
/// 条目列表。参考图里的「日程 / 待办」双分栏与底部「专注 / 统计」入口是
/// 规格点名的「参考实现不构成要求」，本页没有。
///
/// 只有月与日两种粒度：周条是**月视图内部的导航**（按周前后翻），不是「周
/// 视图」，故本页不放粒度切换控件。点日期＝选中并就地刷新下方列表；进日视图
/// 另有两个入口 —— 列表头上的「查看当天」，以及再点一次已选中的日期。
///
/// 呈现内容是任务，且排期只做呈现 —— 这里没有、也不会有改动排期的入口。
class FieldCalendarPage extends StatefulWidget {
  const FieldCalendarPage({super.key});

  @override
  State<FieldCalendarPage> createState() => _FieldCalendarPageState();
}

class _FieldCalendarPageState extends State<FieldCalendarPage> {
  late int _year;
  late int _month;

  /// 周条上被选中的那一天（当天 00:00）。下方列表跟着它走。
  late DateTime _selected;

  /// 周条的第一天，恒为周一。按周翻页时整条向前/向后挪一周。
  late DateTime _weekStart;

  CalendarMonth? _monthData;
  bool _loading = true;
  String? _error;

  /// 本页被 IndexedStack 保活，切回可见时补一次静默刷新 —— 任务可能在别处
  /// 已经改了。见 home_page.dart 里同一处说明。
  bool _visible = false;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _year = now.year;
    _month = now.month;
    _resetSelection();
  }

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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  /// 换月之后选中哪一天：回到本月就选今天，否则选当月 1 号。
  void _resetSelection() {
    final now = DateTime.now();
    final isCurrent = now.year == _year && now.month == _month;
    _selected = isCurrent
        ? DateTime(now.year, now.month, now.day)
        : DateTime(_year, _month, 1);
    _weekStart = _weekStartFor(_selected);
  }

  /// 含 [date] 的那一周，并夹在本月的几周之内。**结果恒为周一** —— 夹的是
  /// 选中的那一天所属的周，而不是把周一本身夹到月初（那样会得到一个月中
  /// 日期，七列的星期标签就全错位了）。
  DateTime _weekStartFor(DateTime date) {
    var monday = _mondayOf(date);
    if (monday.isBefore(_firstMonday)) monday = _firstMonday;
    if (monday.isAfter(_lastMonday)) monday = _lastMonday;
    return monday;
  }

  Future<void> _load({bool silent = false}) async {
    final session = SessionScope.of(context);
    final year = _year;
    final month = _month;
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final res = await session.api.apiTasksCalendarGet(
        year: year,
        month: month,
      );
      if (!mounted) return;
      // 等回来的路上又换了月，这次的结果已经过期，丢掉。
      if (year != _year || month != _month) return;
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
      setState(() {
        _loading = false;
        _error = null;
        _monthData = res.body?.data;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '无法连接服务端：$e';
      });
    }
  }

  void _shiftMonth(int delta) {
    final shifted = DateTime(_year, _month + delta, 1);
    setState(() {
      _year = shifted.year;
      _month = shifted.month;
      // 换月了，旧数据不再对应当前标题，先清掉免得张冠李戴。
      _monthData = null;
      _loading = true;
      _error = null;
      _resetSelection();
    });
    _load();
  }

  /// 在月内前后翻一周。选中日跟着挪到新一周的同一列 —— 否则列表里还是上一周
  /// 那一天，与眼睛看到的周条对不上。
  void _shiftWeek(int delta) {
    final index = _weekIndex + delta;
    if (index < 0 || index > _weekCount - 1) return;
    final first = _firstMonday;
    final start = DateTime(first.year, first.month, first.day + index * 7);
    final offset = _selected.weekday - 1;
    final moved = DateTime(start.year, start.month, start.day + offset);
    setState(() {
      _weekStart = start;
      // 同一列落在本月之外时（月末那一周的下月几日）退回本月边界日。
      _selected = _clampTo(_year, _month, moved);
    });
  }

  /// 点日期＝选中并就地刷新下方列表；再点一次已选中的那一天＝进日视图。
  void _selectDate(DateTime date) {
    if (_isSameDay(date, _selected)) {
      _openDay(date);
      return;
    }
    setState(() => _selected = date);
  }

  void _openDay(DateTime date) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => _DayTasksPage(date: date)),
    );
  }

  DateTime get _firstMonday => _mondayOf(DateTime(_year, _month, 1));

  DateTime get _lastMonday =>
      _mondayOf(DateTime(_year, _month + 1, 0)); // 0 号即上月最后一天

  int get _weekCount =>
      ((_lastMonday.difference(_firstMonday).inDays) / 7).round() + 1;

  int get _weekIndex =>
      ((_weekStart.difference(_firstMonday).inDays) / 7).round();

  /// 服务端已按月给好每天的条目（`CalendarMonth.days`），这里只把它摊平成
  /// 「日期 → 当天任务」，周条的圆点与下方列表都取自这一份。
  Map<String, List<TaskView>> get _tasksByDate {
    final map = <String, List<TaskView>>{};
    for (final day in _monthData?.days ?? const <CalendarDay>[]) {
      final key = day.date;
      if (key == null) continue;
      map[key] = day.tasks ?? const <TaskView>[];
    }
    return map;
  }

  List<TaskView> _tasksOf(DateTime date) =>
      _tasksByDate[_dateKey(date)] ?? const <TaskView>[];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: scheme.primaryContainer,
        title: const Text('视图'),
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
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
          children: [
            _monthHeader(),
            const SizedBox(height: 10),
            _weekStrip(),
            const SizedBox(height: 10),
            _daySection(),
          ],
        ),
      ),
    );
  }

  /// 大号月份标题 + 月分页。分页做成一颗圆角药丸，位置与参考图右侧那颗
  /// 控件相同；参考图那颗是分类筛选，规格没有分类一说，故这里放分页。
  Widget _monthHeader() {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isCurrent =
        DateTime.now().year == _year && DateTime.now().month == _month;
    return Row(
      children: [
        // 标题套 Expanded：它左边的「回到本月」是按需出现的，多一个元素就可能
        // 把这一行撑破，交给它先让位（窄到放不下时省略号收尾）。
        Expanded(
          child: Text(
            '$_year.${_two(_month)}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.headlineSmall
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
        if (!isCurrent)
          TextButton(
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              minimumSize: const Size(0, 32),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            onPressed: () {
              final now = DateTime.now();
              _shiftMonth(
                (now.year - _year) * 12 + (now.month - _month),
              );
            },
            child: const Text('回到本月'),
          ),
        const Spacer(),
        Container(
          decoration: BoxDecoration(
            border: Border.all(color: scheme.outlineVariant),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: '上个月',
                visualDensity: VisualDensity.compact,
                onPressed: () => _shiftMonth(-1),
                icon: const Icon(Icons.chevron_left, size: 20),
              ),
              Container(width: 1, height: 18, color: scheme.outlineVariant),
              IconButton(
                tooltip: '下个月',
                visualDensity: VisualDensity.compact,
                onPressed: () => _shiftMonth(1),
                icon: const Icon(Icons.chevron_right, size: 20),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// 周条：按周翻页 + 七天各一列（星期、日号、有安排则带彩色圆点）。
  Widget _weekStrip() {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final byDate = _tasksByDate;
    final end = DateTime(_weekStart.year, _weekStart.month, _weekStart.day + 6);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 2, 4, 8),
        child: Column(
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: '上一周',
                  visualDensity: VisualDensity.compact,
                  onPressed:
                      _weekIndex > 0 ? () => _shiftWeek(-1) : null,
                  icon: const Icon(Icons.chevron_left, size: 20),
                ),
                Expanded(
                  child: Center(
                    child: Text(
                      '${_weekStart.month}月${_weekStart.day}日 – '
                      '${end.month}月${end.day}日',
                      style: theme.textTheme.labelMedium
                          ?.copyWith(color: scheme.outline),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: '下一周',
                  visualDensity: VisualDensity.compact,
                  onPressed: _weekIndex < _weekCount - 1
                      ? () => _shiftWeek(1)
                      : null,
                  icon: const Icon(Icons.chevron_right, size: 20),
                ),
              ],
            ),
            Row(
              children: [
                for (var i = 0; i < 7; i++) Expanded(child: _cell(i, byDate)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// 周条里第 [offset] 列（0 = 周一）。
  Widget _cell(int offset, Map<String, List<TaskView>> byDate) {
    final date = DateTime(
      _weekStart.year,
      _weekStart.month,
      _weekStart.day + offset,
    );
    final inMonth = date.year == _year && date.month == _month;
    return _DayCell(
      date: date,
      // 本月之外的那几列没有数据可取，按「无安排」画，且不可点 ——
      // 免得给出一个假的「这一天没有任务」。
      tasks: inMonth
          ? (byDate[_dateKey(date)] ?? const <TaskView>[])
          : const <TaskView>[],
      inMonth: inMonth,
      selected: _isSameDay(date, _selected),
      today: _isSameDay(date, DateTime.now()),
      onTap: inMonth ? () => _selectDate(date) : null,
    );
  }

  /// 所选那一日的条目列表。
  Widget _daySection() {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final data = _monthData;
    final tasks = _tasksOf(_selected);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 8, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${_selected.month} 月 ${_selected.day} 日 '
                        '${_weekdayName(_selected)}',
                        style: theme.textTheme.titleSmall,
                      ),
                      if (data != null)
                        Text(
                          tasks.isEmpty ? '这一天没有任务' : '共 ${tasks.length} 项任务',
                          style: theme.textTheme.labelSmall
                              ?.copyWith(color: scheme.outline),
                        ),
                    ],
                  ),
                ),
                // 进日视图的显式入口。日视图是独立一页，有自己的刷新，
                // 故这里不做成「展开」，而是照旧 push。
                TextButton.icon(
                  onPressed: () => _openDay(_selected),
                  iconAlignment: IconAlignment.end,
                  icon: const Icon(Icons.chevron_right, size: 16),
                  label: const Text('查看当天'),
                ),
              ],
            ),
            // 有旧数据、只是这次刷新失败时才挂横幅；首取就失败的话下面
            // 那屏「重试」已经把话说完了，不必重复一遍。
            if (data != null && _error != null)
              _ErrorBanner(message: _error!),
            if (data == null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 28),
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : _RetryView(
                        message: _error ?? '没有取到本月任务',
                        onRetry: () => _load(),
                      ),
              )
            else
              for (final task in tasks) _TaskCard(task: task),
          ],
        ),
      ),
    );
  }
}

/// 周条里的一列：星期、日号、有安排则带彩色圆点。
class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.date,
    required this.tasks,
    required this.inMonth,
    required this.selected,
    required this.today,
    this.onTap,
  });

  final DateTime date;
  final List<TaskView> tasks;
  final bool inMonth;
  final bool selected;
  final bool today;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final labelColor = selected
        ? scheme.primary
        : (inMonth ? scheme.onSurfaceVariant : scheme.outlineVariant);
    final numberColor = selected
        ? scheme.onPrimaryContainer
        : (inMonth ? scheme.onSurface : scheme.outlineVariant);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          children: [
            Text(
              _weekdayName(date),
              maxLines: 1,
              style: theme.textTheme.labelSmall?.copyWith(
                color: labelColor,
                fontWeight: selected ? FontWeight.w700 : null,
              ),
            ),
            const SizedBox(height: 4),
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: selected ? scheme.primaryContainer : null,
                border: (!selected && today)
                    ? Border.all(color: scheme.primary, width: 1.2)
                    : null,
              ),
              child: Text(
                '${date.day}',
                style: theme.textTheme.titleSmall?.copyWith(
                  color: numberColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(height: 5),
            SizedBox(height: 6, child: Row(mainAxisSize: MainAxisSize.min, children: _dots(scheme))),
          ],
        ),
      ),
    );
  }

  /// 最多三个点，按当天任务的优先级着色（高＝红、低＝蓝），与任务卡左侧
  /// 那根色条同一套颜色。
  List<Widget> _dots(ColorScheme scheme) {
    final shown = tasks.length > 3 ? 3 : tasks.length;
    return [
      for (var i = 0; i < shown; i++)
        Container(
          width: 5,
          height: 5,
          margin: const EdgeInsets.symmetric(horizontal: 1.5),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: tasks[i].priority == '高' ? scheme.error : scheme.primary,
          ),
        ),
    ];
  }
}

/// 某日的日视图。内容同样只是任务。
///
/// 任务落在哪一天由服务端判定（先看开始时间，没有则看结束时间），客户端不
/// 重算 —— 所以这里按年月取整月，再挑出那一天。
class _DayTasksPage extends StatefulWidget {
  const _DayTasksPage({required this.date});

  final DateTime date;

  @override
  State<_DayTasksPage> createState() => _DayTasksPageState();
}

class _DayTasksPageState extends State<_DayTasksPage> {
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
    final date = widget.date;
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final res = await session.api.apiTasksCalendarGet(
        year: date.year,
        month: date.month,
      );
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
      final key = _dateKey(date);
      final days = res.body?.data?.days ?? const <CalendarDay>[];
      var found = const <TaskView>[];
      for (final day in days) {
        if (day.date == key) {
          found = day.tasks ?? const <TaskView>[];
          break;
        }
      }
      setState(() {
        _loading = false;
        _error = null;
        _tasks = found;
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
    final date = widget.date;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: scheme.primaryContainer,
        title: Text(
          '${date.month} 月 ${date.day} 日 ${_weekdayName(date)}',
          style: Theme.of(context).textTheme.titleMedium,
        ),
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
        message: _error ?? '没有取到当天的任务',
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
              '这一天没有任务',
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(color: Theme.of(context).colorScheme.outline),
            ),
          ),
        ],
      );
    }
    final date = widget.date;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            '${date.year} 年 ${date.month} 月 ${date.day} 日 · '
            '共 ${tasks.length} 项任务',
            style: Theme.of(context)
                .textTheme
                .labelMedium
                ?.copyWith(color: Theme.of(context).colorScheme.outline),
          ),
        ),
        for (final task in tasks) _TaskCard(task: task),
      ],
    );
  }
}

/// 一条任务。只读：改任务发生在任务自己那里，这里不做。
class _TaskCard extends StatelessWidget {
  const _TaskCard({required this.task});

  final TaskView task;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final name = task.name?.trim();
    final detail = task.detail?.trim();
    final priority = task.priority;
    final assignees = <String>[
      for (final a in task.assignees ?? const <NamedRef>[])
        if ((a.name ?? '').isNotEmpty) a.name!,
    ];
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: Container(
        decoration: BoxDecoration(
          border: Border(
            left: BorderSide(
              color: priority == '高' ? scheme.error : scheme.primary,
              width: 4,
            ),
          ),
        ),
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              (name == null || name.isEmpty) ? '未命名任务' : name,
              style: theme.textTheme.titleSmall,
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (priority != null)
                  _Tag(text: priority, emphasis: priority == '高'),
                if (task.status != null) _Tag(text: task.status!),
                if (task.source != null) _Tag(text: task.source!),
                Text(
                  '日志 ${task.entryCount ?? 0} 条',
                  style: theme.textTheme.labelSmall
                      ?.copyWith(color: scheme.outline),
                ),
              ],
            ),
            if (detail != null && detail.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                detail,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall,
              ),
            ],
            const SizedBox(height: 6),
            Text(
              '开始 ${_dateTimeText(task.startTime)} · '
              '截止 ${_dateTimeText(task.endTime)}',
              style: theme.textTheme.labelSmall
                  ?.copyWith(color: scheme.onSurfaceVariant),
            ),
            Text(
              '创建者 ${_orDash(task.creatorName)} · 关联人 '
              '${assignees.isEmpty ? '无' : assignees.join('、')}',
              style: theme.textTheme.labelSmall
                  ?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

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

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(top: 4, bottom: 8),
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
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.cloud_off, size: 40, color: scheme.outline),
          const SizedBox(height: 10),
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          FilledButton.tonal(
            onPressed: onRetry,
            child: const Text('重试'),
          ),
        ],
      ),
    );
  }
}

/// 所在周的周一。一律用「构造新日期」而不是加减 Duration —— 构造法由构造
/// 函数自己规范化，不受时区偏移影响。
DateTime _mondayOf(DateTime date) =>
    DateTime(date.year, date.month, date.day - (date.weekday - 1));

/// 把日期夹回指定的那一个月之内。
DateTime _clampTo(int year, int month, DateTime date) {
  final first = DateTime(year, month, 1);
  final last = DateTime(year, month + 1, 0);
  if (date.isBefore(first)) return first;
  if (date.isAfter(last)) return last;
  return date;
}

/// 星期表头。周一起 —— 中文日历的默认排法。
const List<String> _weekdayNames = [
  '周一',
  '周二',
  '周三',
  '周四',
  '周五',
  '周六',
  '周日',
];

String _weekdayName(DateTime date) => _weekdayNames[date.weekday - 1];

bool _isSameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// 与服务端 CalendarDay.date 的写法对齐（ISO 的 yyyy-MM-dd）。
String _dateKey(DateTime date) {
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return '${date.year}-$month-$day';
}

String _orDash(String? value) =>
    (value == null || value.isEmpty) ? '—' : value;

String _two(int value) => value.toString().padLeft(2, '0');

String _dateTimeText(DateTime? value) {
  if (value == null) return '未设置';
  final month = value.month.toString().padLeft(2, '0');
  final day = value.day.toString().padLeft(2, '0');
  final hour = value.hour.toString().padLeft(2, '0');
  final minute = value.minute.toString().padLeft(2, '0');
  return '$month-$day $hour:$minute';
}

/// 把非 2xx 的响应翻成一句给人看的话。见 home_page.dart 里同一处说明。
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
