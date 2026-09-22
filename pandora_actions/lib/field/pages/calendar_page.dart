import 'dart:convert';

import 'package:flutter/material.dart';

import '../../core/api/generated/openapi.swagger.dart';
import '../../core/session/session_scope.dart';

/// 员工端视图页 —— 默认月视图：**月标题 + 星期表头 + 整月日期网格**，
/// 网格里每一天格不再只是日号加小圆点，而是**把任务画成横条**。
///
/// 骨架照视图草图左块：大号月份标题、一行星期表头（一…日）、以及**静态铺开
/// 的整月网格** —— 七列，每一行就是一周（周一起）。草图上被标为「周视图」的
/// 右块（带时间轴的按周翻页）**不做**：openspec/specs/calendar-view 明说只
/// 提供月与日两种粒度，年视图与周视图不作数。故本页没有按周翻页、没有粒度
/// 切换控件，也没有草图上底部那排「年 / 月 / 周 / 日」。
///
/// 格子里的横条照的是草图**中间那一块**：一整月铺开成若干行，每行是一周，
/// 一条任务按它**真实的起止**横跨对应的天数列 —— 跨天的条是一根连续的条，
/// 不是每天各画一个；同一周里时间上不重叠的任务共用一条车道（草图上周一
/// 「写日报」、周二「聚会」、周三「去美术馆」正排在同一根横线上），重叠的
/// 往下错开一条车道。**这不是周视图**：整月仍在一屏里静态铺开、不翻页、
/// 不提供周粒度，行只是月网格本来就有的行。
///
/// 草图上日期格里的农历小字**不做**：工程没有农历库也不引依赖。
///
/// 点某一日即进入该日的日视图 —— 规格「由月视图进入日视图」。可点的是**整
/// 个日列**（日号连同它下面那一列），不只是日号那块小方块。
///
/// 呈现内容是任务，且排期只做呈现 —— 这里没有、也不会有改动排期的入口。
/// 条本身也不可点：一格里的可点目标始终只有一个（那一列），点哪都进同一天
/// 的日视图，不因为按在条上还是按在日号上而分叉。
class FieldCalendarPage extends StatefulWidget {
  const FieldCalendarPage({super.key});

  @override
  State<FieldCalendarPage> createState() => _FieldCalendarPageState();
}

class _FieldCalendarPageState extends State<FieldCalendarPage> {
  late int _year;
  late int _month;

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
    });
    _load();
  }

  void _openDay(DateTime date) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => _DayTasksPage(date: date)),
    );
  }

  /// 本月 1 号在一周里排第几列（周一为第 0 列），也就是网格头上要留几个
  /// 上月补齐格。
  int get _leading => DateTime(_year, _month, 1).weekday - 1;

  int get _dayCount => DateTime(_year, _month + 1, 0).day; // 0 号即上月最后一天

  /// 网格行数：补齐格数加本月天数，向上取整到整周。四到六行 —— 二月正好
  /// 从周一开始时是四行，三十一天且不占满时是六行。
  int get _rowCount => ((_leading + _dayCount) / 7).ceil();

  /// 网格第 [index] 格是哪一天。构造法自己规范化跨月，不受时区影响。
  DateTime _gridDate(int index) => DateTime(_year, _month, 1 - _leading + index);

  /// 服务端已按月给好每天的条目（`CalendarMonth.days`），这里把它摊平成
  /// 「日期 → 当天任务」。
  ///
  /// 这份表**不再决定条怎么画** —— 服务端把一条任务只放进它起始日的那个桶里
  /// （TaskService.dateOf），跨天的任务在桶里只出现一次，而条要横跨它占的
  /// 每一天。桶只用来回答「这个月有哪些任务」，跨度得按真实起止另算
  /// （见 [_spanOf]）。
  Map<String, List<TaskView>> get _tasksByDate {
    final map = <String, List<TaskView>>{};
    for (final day in _monthData?.days ?? const <CalendarDay>[]) {
      final key = day.date;
      if (key == null) continue;
      map[key] = day.tasks ?? const <TaskView>[];
    }
    return map;
  }

  /// 本月要摆上网格的全部任务，按 id 去重。桶里同一条任务只该出现一次，但
  /// 服务端将来若改成「跨天就进每天的桶」，这里也不会把它画成两根条。
  List<TaskView> _monthTasks(Map<String, List<TaskView>> byDate) {
    final seen = <String>{};
    final all = <TaskView>[];
    for (final tasks in byDate.values) {
      for (final task in tasks) {
        if (seen.add(_taskKey(task))) all.add(task);
      }
    }
    return all;
  }

  /// 一条任务在网格上占的真实区间，已裁到本月；与本月不沾边的返回 null。
  ///
  /// 起止取「开始时间，没有则取结束时间」，与服务端决定它落在哪一天的判据
  /// 一致（TaskService.dateOf）——两处判据若分叉，条会从它被归的那天旁边
  /// 长出来。裁到本月是因为条画在本月的格子里：跨到上月或下月的部分没有
  /// 列可占，只以「被切断的端口」表示（见 [_BarSegment.cutLeft]）。
  _TaskSpan? _spanOf(TaskView task) {
    final first = DateTime(_year, _month, 1);
    final last = DateTime(_year, _month, _dayCount);
    final rawStart = _dayOf(task.startTime) ?? _dayOf(task.endTime);
    if (rawStart == null) return null;
    final rawEnd = _dayOf(task.endTime) ?? rawStart;
    if (rawStart.isAfter(last) || rawEnd.isBefore(first)) return null;
    final start = rawStart.isBefore(first) ? first : rawStart;
    var end = rawEnd.isAfter(last) ? last : rawEnd;
    // 结束早于开始是数据漂移。退化成一整天，总比画出一根负长度的条好。
    if (end.isBefore(start)) end = start;
    return _TaskSpan(task: task, start: start, end: end);
  }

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
            _monthGrid(),
            // 有旧数据、只是这次刷新失败时才挂横幅；首取就失败的话下面那屏
            // 「重试」已经把话说完了，不必重复一遍。
            if (_monthData != null && _error != null)
              _ErrorBanner(message: _error!),
            if (_monthData == null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 28),
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : _RetryView(
                        message: _error ?? '没有取到本月任务',
                        onRetry: () => _load(),
                      ),
              ),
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

  /// 星期表头 + 整月网格。网格**静态铺开整月**：不按周翻页、不横向滑动，
  /// 六月行也在同一屏里（草图上正是如此）。
  ///
  /// 行内先是一排日号，日号下面按**车道**摆任务条。高度随条数长 —— 一个月
  /// 忙起来，网格就更高，这是刻意的：把条压到看不见等于没画。
  Widget _monthGrid() {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final byDate = _tasksByDate;
    final today = DateTime.now();
    final spans = <_TaskSpan>[];
    for (final task in _monthTasks(byDate)) {
      final span = _spanOf(task);
      if (span != null) spans.add(span);
    }
    return Card(
      margin: EdgeInsets.zero,
      // 日列上的水波纹是整列高的，不裁会溢出到卡片圆角外。
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 10, 4, 6),
        child: Column(
          children: [
            Row(
              children: [
                for (var i = 0; i < 7; i++)
                  Expanded(
                    child: Center(
                      child: Text(
                        _weekdayChars[i],
                        style: theme.textTheme.labelSmall
                            ?.copyWith(color: scheme.outline),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 2),
            for (var row = 0; row < _rowCount; row++)
              _weekRow(row, spans, byDate, today),
          ],
        ),
      ),
    );
  }

  /// 网格的一行（一周）。
  ///
  /// 两层叠在一起：底下是七个**整列高**的日列（本月的可点，点了进日视图），
  /// 上面是任务条那一层。条那层套 [IgnorePointer] —— 按在条上等同于按在它
  /// 底下那一天上，一格里的可点目标始终只有一个。两层共用同一套七等分，
  /// 条因此与日号逐列对齐。
  Widget _weekRow(
    int row,
    List<_TaskSpan> spans,
    Map<String, List<TaskView>> byDate,
    DateTime today,
  ) {
    final weekStart = _gridDate(row * 7);
    final weekEnd =
        DateTime(weekStart.year, weekStart.month, weekStart.day + 6);
    final segments = <_BarSegment>[];
    for (final span in spans) {
      if (span.start.isAfter(weekEnd) || span.end.isBefore(weekStart)) continue;
      final from = span.start.isBefore(weekStart) ? weekStart : span.start;
      final to = span.end.isAfter(weekEnd) ? weekEnd : span.end;
      segments.add(
        _BarSegment(
          span: span,
          col: _dayDiff(from, weekStart),
          days: _dayDiff(to, from) + 1,
          start: from,
          end: to,
          // 被周界切断的那一端：真身还在上一行 / 下一行，端口不做圆角，
          // 左右也不留缝，两段看上去就是一根条断成了两截。
          cutLeft: span.start.isBefore(weekStart),
          cutRight: span.end.isAfter(weekEnd),
        ),
      );
    }
    final packed = _packLanes(segments);
    final height = _dayHeaderHeight +
        packed.lanes.length * _laneStride +
        (packed.dropped > 0 ? _overflowStrip : 0);
    return SizedBox(
      height: height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Row(
            children: [
              for (var col = 0; col < 7; col++)
                Expanded(child: _dayColumn(_gridDate(row * 7 + col), today)),
            ],
          ),
          Positioned(
            left: 0,
            right: 0,
            top: _dayHeaderHeight,
            child: IgnorePointer(
              child: Column(
                children: [
                  for (final lane in packed.lanes) _laneRow(row, lane),
                  if (packed.dropped > 0) _overflowNote(packed.dropped),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 车道分配：先按优先级与时间排好序（高在前；同档开始早的在前；再同则跨度
  /// 长的在前），再逐条放进**第一条容得下它的车道** —— 车道上已占到的最后
  /// 一天早于本条开始即可共用。相邻两天的任务因此排在同一根横线上，与草图
  /// 一致。
  ///
  /// 车道数封顶 [_maxLanes] 条，装不下的按同一顺序丢掉并计数。封顶的理由是
  /// 高度：一行十条任务就是十条车道，一行高过一屏，整月反而看不出形状了。
  /// 丢掉的是排完序之后排在末尾的那些 —— 即「低优先级、且开始更晚」，取舍
  /// 落在高优先级与先到的任务上。
  ({List<List<_BarSegment>> lanes, int dropped}) _packLanes(
    List<_BarSegment> segments,
  ) {
    final sorted = [...segments]..sort((a, b) {
        final highA = a.span.task.priority == '高' ? 0 : 1;
        final highB = b.span.task.priority == '高' ? 0 : 1;
        if (highA != highB) return highA - highB;
        final byStart = _dayDiff(a.start, b.start);
        if (byStart != 0) return byStart;
        return b.days - a.days;
      });
    final lanes = <List<_BarSegment>>[];
    final laneEnd = <DateTime>[];
    var dropped = 0;
    for (final segment in sorted) {
      var placed = false;
      for (var i = 0; i < lanes.length; i++) {
        if (_dayDiff(segment.start, laneEnd[i]) >= 1) {
          lanes[i].add(segment);
          laneEnd[i] = segment.end;
          placed = true;
          break;
        }
      }
      if (placed) continue;
      if (lanes.length < _maxLanes) {
        lanes.add([segment]);
        laneEnd.add(segment.end);
      } else {
        dropped++;
      }
    }
    return (lanes: lanes, dropped: dropped);
  }

  /// 一条车道上的一段横条。空白格与条都按七等分占位，横向因此与日号对齐。
  Widget _laneRow(int row, List<_BarSegment> lane) {
    final sorted = [...lane]..sort((a, b) => a.col - b.col);
    final children = <Widget>[];
    var cursor = 0;
    for (final segment in sorted) {
      if (segment.col > cursor) {
        children.add(
          Expanded(flex: segment.col - cursor, child: const SizedBox.shrink()),
        );
      }
      children.add(Expanded(flex: segment.days, child: _bar(row, segment)));
      cursor = segment.col + segment.days;
    }
    if (cursor < 7) {
      children.add(Expanded(flex: 7 - cursor, child: const SizedBox.shrink()));
    }
    return SizedBox(
      height: _laneStride,
      child: Padding(
        padding: const EdgeInsets.only(bottom: _barGap),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    );
  }

  Widget _bar(int row, _BarSegment segment) {
    final scheme = Theme.of(context).colorScheme;
    final high = segment.span.task.priority == '高';
    final color = high ? scheme.error : scheme.primary;
    final name = segment.span.task.name?.trim();
    return Padding(
      // 被切断的那一端不留缝：与相邻行的同一根条接得上。
      padding: EdgeInsets.only(
        left: segment.cutLeft ? 0 : 1.5,
        right: segment.cutRight ? 0 : 1.5,
      ),
      child: Container(
        // 一行的同一条任务只画一段，行号入键才不重复。
        key: ValueKey<String>('bar-${_taskKey(segment.span.task)}-w$row'),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.horizontal(
            left: segment.cutLeft ? Radius.zero : const Radius.circular(4),
            right: segment.cutRight ? Radius.zero : const Radius.circular(4),
          ),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 4),
        alignment: Alignment.centerLeft,
        child: Text(
          (name == null || name.isEmpty) ? '未命名任务' : name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: high ? scheme.onError : scheme.onPrimary,
            fontSize: 10,
            height: 1.1,
          ),
        ),
      ),
    );
  }

  /// 这一行装不下的那些：不静默吞掉，在行尾说明白。
  Widget _overflowNote(int dropped) {
    final theme = Theme.of(context);
    return SizedBox(
      height: _overflowStrip,
      child: Align(
        alignment: Alignment.centerRight,
        child: Padding(
          padding: const EdgeInsets.only(right: 4),
          child: Text(
            '另有 $dropped 条未显示',
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.outline,
              fontSize: 9,
            ),
          ),
        ),
      ),
    );
  }

  /// 一根日列。本月的可点（点了进日视图），上下月补齐格不可点 —— 点了会取到
  /// 另一个月的任务，与眼睛看到的本月对不上。
  Widget _dayColumn(DateTime date, DateTime today) {
    final inMonth = date.year == _year && date.month == _month;
    return _DayColumn(
      date: date,
      today: inMonth && _isSameDay(date, today),
      onTap: inMonth ? () => _openDay(date) : null,
    );
  }
}

/// 网格里的一列日。整列可点（点了进该日的日视图），日号落在列的顶端 ——
/// 上面那层任务条是 `IgnorePointer`，按在条上也落到这里，一天只有一个目标。
///
/// 上下月补齐格（[onTap] 为 null）只把列铺满整周、显个淡日号：它不承载本月
/// 的安排，也不可点。
class _DayColumn extends StatelessWidget {
  const _DayColumn({
    required this.date,
    required this.today,
    required this.onTap,
  });

  final DateTime date;
  final bool today;

  /// 本月的列可点；补齐格为 null。
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final filler = onTap == null;
    final badge = Container(
      width: 32,
      height: 32,
      alignment: Alignment.center,
      // 今天照草图那颗实心圆角方块（草图上落在 18 号那一格），白字反白 ——
      // 整月里一眼找到「今天」。
      decoration: today
          ? BoxDecoration(
              color: scheme.primary,
              borderRadius: BorderRadius.circular(10),
            )
          : null,
      child: Text(
        '${date.day}',
        style: filler
            ? theme.textTheme.bodySmall
                ?.copyWith(color: scheme.outlineVariant)
            : theme.textTheme.titleSmall?.copyWith(
                color: today ? scheme.onPrimary : scheme.onSurface,
                fontWeight: FontWeight.w600,
              ),
      ),
    );
    final head = SizedBox(
      height: _dayHeaderHeight,
      child: Center(child: badge),
    );
    if (filler) {
      return Column(children: [head, const Spacer()]);
    }
    return InkWell(
      // 日号在整月里唯一，但补齐格里会出现同样的数字（如 30 号），故用日期
      // 当键 —— 测试与语义都靠它把「哪一列」说清楚。
      key: ValueKey<String>('day-${_dateKey(date)}'),
      onTap: onTap,
      child: Column(children: [head, const Spacer()]),
    );
  }
}

/// 一条任务在本月占的真实区间（只到日，已裁到本月）。
class _TaskSpan {
  const _TaskSpan({required this.task, required this.start, required this.end});

  final TaskView task;
  final DateTime start;
  final DateTime end;
}

/// 一根任务条落在**某一行（某一周）**里的那一段。
///
/// 跨周的条会被切成若干段：每行一段，行内以 [col] 与 [days] 定位。两端用
/// [cutLeft] / [cutRight] 记下「这一端不是任务的真正端点，而是被周界切开的」。
class _BarSegment {
  const _BarSegment({
    required this.span,
    required this.col,
    required this.days,
    required this.start,
    required this.end,
    required this.cutLeft,
    required this.cutRight,
  });

  final _TaskSpan span;

  /// 起始列，0..6（周一为 0）。
  final int col;

  /// 占几列。
  final int days;

  /// 本行内的起止（已裁到本周），车道复用与排序按它算。
  final DateTime start;
  final DateTime end;

  final bool cutLeft;
  final bool cutRight;
}

/// 日号那一行的高度。条那一层从这一高度往下摆。
const double _dayHeaderHeight = 34;

/// 一根条的净高，与条之间的缝。
const double _barHeight = 14;
const double _barGap = 3;
const double _laneStride = _barHeight + _barGap;

/// 一行最多几条车道。封顶是为了高度：一天十条任务就是十条车道，一行高过
/// 一屏，整月反而看不出形状。装不下的按 [State._packLanes] 的顺序丢掉并
/// 在行尾说明。
const int _maxLanes = 4;

/// 行尾那句「另有 N 条未显示」占的高度。
const double _overflowStrip = 13;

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
      margin: const EdgeInsets.only(top: 8),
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

/// 网格表头。**周一起** —— 与草图一致（草图上本月 1 号在第二列，头一格留白，
/// 2026 年 9 月 1 日正是周二）。
const List<String> _weekdayChars = ['一', '二', '三', '四', '五', '六', '日'];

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

/// 一条任务在页面上的稳定标识。id 缺席时退回「名字 + 开始时间」——夹具和
/// 真服务端都必然给 id，这一路只是不让 null 把键撞成一个。
String _taskKey(TaskView task) =>
    task.id?.toString() ?? '${task.name}@${task.startTime}';

/// 把时间截到「哪一天」。日历是日期维度的，时分不参与。
DateTime? _dayOf(DateTime? value) =>
    value == null ? null : DateTime(value.year, value.month, value.day);

/// 两个「只到日」的日期相差几天。按 UTC 相减：本地时区若实行夏令时，
/// 差 24 小时会算成 23 小时，整天数跟着少一天 —— 网格里差一天就是差了
/// 一整列。
int _dayDiff(DateTime a, DateTime b) => DateTime.utc(a.year, a.month, a.day)
    .difference(DateTime.utc(b.year, b.month, b.day))
    .inDays;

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
