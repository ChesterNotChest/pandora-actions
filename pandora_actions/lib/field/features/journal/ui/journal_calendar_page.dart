import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:pandora_actions/core/auth/session_gate.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/time/business_time.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/navigation/field_page_dependencies.dart';
import 'package:pandora_actions/field/navigation/field_page_visibility.dart';

import '../../calendar/calendar_compact_action.dart';
import '../../calendar/calendar_metrics.dart';
import '../../holiday/holiday_models.dart';
import '../../holiday/holiday_store.dart';
import '../../holiday/ui/calendar_holiday_badge.dart';
import '../domain/journal_day.dart';
import '../domain/journal_draft_store.dart';
import '../domain/journal_entry.dart';
import '../domain/journal_failure.dart';
import '../domain/journal_repository.dart';
import '../journal_draft_scope.dart';
import '../journal_navigator.dart';
import '../journal_repository_scope.dart';
import 'journal_day_marker.dart';
import '../../../../core/ui/cheerful_art.dart';

/// 本人日志月历；已写标记只来自服务端已保存摘要。
class JournalCalendarPage extends StatefulWidget {
  const JournalCalendarPage({
    super.key,
    this.repository,
    this.navigator,
    this.clock,
    this.businessTime,
    this.holidayCalendarStore,
    required this.editorBuilder,
  });

  final JournalRepository? repository;
  final JournalNavigator? navigator;
  final JournalClock? clock;
  final BusinessTime? businessTime;
  final HolidayCalendarStore? holidayCalendarStore;
  final Widget Function(DateTime date) editorBuilder;

  @override
  State<JournalCalendarPage> createState() => _JournalCalendarPageState();
}

class _JournalCalendarPageState extends State<JournalCalendarPage>
    with WidgetsBindingObserver {
  JournalRepository? _repository;
  HolidayCalendarStore? _holidayStore;
  late final JournalClock _clock = widget.clock ?? const SystemJournalClock();
  late BusinessTime _time;
  late DateTime _month;
  DateTime? _selected;
  DateTime? _observedToday;
  Map<int, JournalSummary> _entries = {};
  Map<DateTime, JournalSummary> _recentEntries = {};
  bool _initialized = false;
  bool _visible = true;
  bool _loading = false;
  bool _openingEditor = false;
  String? _error;
  int _generation = 0;
  Timer? _dayTimer;
  String? _accountId;

  DateTime get _today => _time.dateOfInstant(_clock.now());
  JournalNavigator get _navigator =>
      widget.navigator ?? const RouteJournalNavigator();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _dayTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (!mounted || !_initialized || !_visible) return;
      if (!JournalBusinessDay.isSameDay(_today, _observedToday!)) {
        unawaited(_load());
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _time =
        widget.businessTime ??
        FieldPageDependencies.of(context).businessTime ??
        BusinessTime.fromEnvironment();
    if (!_initialized) {
      final today = _today;
      _month = DateTime.utc(today.year, today.month);
      _observedToday = today;
      _initialized = true;
    }
    final dependencies = FieldPageDependencies.of(context);
    final HolidayCalendarStore? store =
        widget.holidayCalendarStore ?? dependencies.holidayCalendarStore;
    if (!identical(store, _holidayStore)) {
      _holidayStore?.removeListener(_onHolidayChanged);
      _holidayStore = store;
      _holidayStore?.addListener(_onHolidayChanged);
    }
    final repository =
        widget.repository ??
        JournalRepositoryScope.maybeOf(context) ??
        dependencies.journalRepository ??
        const UnavailableJournalRepository();
    final visible = FieldPageVisibilityScope.isPageVisible(context);
    final changed =
        !identical(repository, _repository) ||
        _accountId != dependencies.user?.id;
    final reload = changed || (visible && !_visible);
    if (changed) {
      _entries = {};
      _recentEntries = {};
      _error = null;
      _generation++;
    }
    _repository = repository;
    _accountId = dependencies.user?.id;
    _visible = visible;
    if (visible && reload) scheduleMicrotask(_load);
  }

  @override
  void didUpdateWidget(covariant JournalCalendarPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.repository, widget.repository)) {
      _repository =
          widget.repository ??
          JournalRepositoryScope.maybeOf(context) ??
          FieldPageDependencies.of(context).journalRepository ??
          const UnavailableJournalRepository();
      _generation++;
      _entries = {};
      _recentEntries = {};
      _error = null;
      if (_visible) scheduleMicrotask(_load);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _visible) {
      setState(() => _observedToday = _today);
      unawaited(_load());
    }
  }

  Future<void> _load() async {
    if (!mounted || !_visible) return;
    final generation = ++_generation;
    final month = _month;
    _ensureHolidayRange(month);
    setState(() {
      _loading = true;
      _error = null;
      _observedToday = _today;
    });
    try {
      final repository = _repository;
      if (repository is! JournalMonthRepository) {
        throw StateError('日志月历数据暂不可用。');
      }
      final today = _today;
      final recentDates = List.generate(
        3,
        (index) => DateTime.utc(today.year, today.month, today.day - index),
      );
      final months = <DateTime>{
        month,
        for (final date in recentDates) DateTime.utc(date.year, date.month),
      }.toList();
      final batches = await Future.wait([
        for (final requestedMonth in months)
          (repository as JournalMonthRepository).loadJournalMonth(
            requestedMonth,
          ),
      ]);
      if (!mounted || generation != _generation || !_visible) return;
      final rows = batches[months.indexOf(month)];
      setState(() {
        _entries = {
          for (final row in rows)
            if (row.businessDate.year == month.year &&
                row.businessDate.month == month.month)
              row.businessDate.day: row,
        };
        _recentEntries = {
          for (final batch in batches)
            for (final row in batch)
              if (recentDates.any(
                (date) => JournalBusinessDay.isSameDay(date, row.businessDate),
              ))
                DateTime.utc(
                  row.businessDate.year,
                  row.businessDate.month,
                  row.businessDate.day,
                ): row,
        };
      });
    } catch (error) {
      if (mounted && generation == _generation && _visible) {
        setState(
          () => _error = error is JournalFailure
              ? error.message
              : '日志月历读取失败，请重试。',
        );
      }
    } finally {
      if (mounted && generation == _generation) {
        setState(() => _loading = false);
      }
    }
  }

  void _onHolidayChanged() {
    if (mounted) setState(() {});
  }

  void _ensureHolidayRange(DateTime month) {
    final HolidayCalendarStore? store = _holidayStore;
    if (store == null) return;
    unawaited(
      store.ensureRange(
        DateTime.utc(month.year, month.month),
        DateTime.utc(month.year, month.month + 1),
      ),
    );
  }

  void _changeMonth(int offset) {
    final next = DateTime.utc(_month.year, _month.month + offset);
    if (next.year < 1000 || next.year > 9999) return;
    setState(() {
      _month = next;
      _selected = null;
      _entries = {};
    });
    unawaited(_load());
  }

  void _returnToCurrentMonth() {
    final today = _today;
    setState(() {
      _month = DateTime.utc(today.year, today.month);
      _selected = null;
      _entries = {};
    });
    unawaited(_load());
  }

  /// 年月、回到本月与日期翻页共处页眉固定的一行。
  ///
  /// 日期动作使用人员视图同款「图标 + 底部小字」；回到本月只在非当前月
  /// 出现，当前月不占位。该行放在 `PageHeader.bottom`，不再位于正文卡片。
  Widget _monthHeader(BuildContext context, bool currentMonth) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                '${_month.year}年${_month.month}月',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.body.copyWith(
                  color: colors.ink,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          if (!currentMonth)
            CalendarCompactLabeledAction(
              key: const ValueKey<String>('journal-back-to-current-month'),
              glyph: PaperGlyph.calendar,
              label: '回到本月',
              semanticLabel: '回到本月',
              tooltip: '回到本月',
              width: 64,
              onPressed: _returnToCurrentMonth,
            ),
          CalendarCompactLabeledAction(
            glyph: PaperGlyph.chevronLeft,
            label: '上个月',
            semanticLabel: '上个月',
            tooltip: '上个月',
            width: 48,
            onPressed: () => _changeMonth(-1),
          ),
          CalendarCompactLabeledAction(
            glyph: PaperGlyph.chevronRight,
            label: '下个月',
            semanticLabel: '下个月',
            tooltip: '下个月',
            width: 48,
            onPressed: () => _changeMonth(1),
          ),
        ],
      ),
    );
  }

  /// Overlay routes (read/editor) hide the calendar via `TickerMode`; the
  /// visibility callback can still report `false` on the first frame after the
  /// route pops. The calendar underneath is current again, so reload it
  /// directly instead of dropping the return refresh.
  Future<void> _reloadAfterOverlay() async {
    if (!mounted) return;
    if (!_visible) setState(() => _visible = true);
    await _load();
  }

  Future<void> _openDate(DateTime date) async {
    if (_loading || _error != null) return;
    setState(() => _selected = date);
    final entry = date.year == _month.year && date.month == _month.month
        ? _entries[date.day]
        : _recentEntries[DateTime.utc(date.year, date.month, date.day)];
    if (entry != null && !JournalBusinessDay.isToday(date, _today)) {
      final DateTime openedMonth = _month;
      await _navigator.openJournalRead(context, entry.id);
      if (!mounted ||
          _month.year != openedMonth.year ||
          _month.month != openedMonth.month) {
        return;
      }
      await _reloadAfterOverlay();
      return;
    }
    if (!JournalBusinessDay.isToday(date, _today) &&
        !JournalBusinessDay.canBackfill(date, _today)) {
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          content: const Text('该日期没有日志，仅可补写今天、昨天和前天。'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('知道了'),
            ),
          ],
        ),
      );
      return;
    }
    await _openEditor(date);
  }

  Future<void> _createToday() async {
    // 按日编辑器会重新读取今天已有记录；保存复用同一 id，不创建重复日志。
    if (_openingEditor || _repository is! JournalDateRepository) return;
    setState(() => _selected = _today);
    await _openEditor(_today);
  }

  Future<void> _openEditor(DateTime date) async {
    if (_openingEditor || _repository is! JournalDateRepository) return;
    setState(() => _openingEditor = true);
    final dependencies = FieldPageDependencies.of(context);
    final store =
        JournalDraftScope.maybeOf(context) ?? InMemoryJournalDraftStore.shared;
    final session = dependencies.sessionController;
    final userId = dependencies.user?.id;
    try {
      await Navigator.of(context, rootNavigator: true).push<void>(
        MaterialPageRoute(
          builder: (routeContext) {
            final page = FieldPageDependenciesScope(
              dependencies: dependencies,
              child: JournalRepositoryScope(
                repository: _repository!,
                child: JournalDraftScope(
                  store: store,
                  child: widget.editorBuilder(date),
                ),
              ),
            );
            if (session == null) return page;
            return AnimatedBuilder(
              animation: session,
              builder: (context, _) {
                if (session.state.session?.user.id != userId) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (routeContext.mounted) {
                      Navigator.of(routeContext)
                          .popUntil((route) => route.isFirst);
                    }
                  });
                  return const SizedBox.shrink();
                }
                return SessionGate(controller: session, child: page);
              },
            );
          },
        ),
      );
    } finally {
      if (mounted) setState(() => _openingEditor = false);
    }
    if (mounted) await _reloadAfterOverlay();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.colors(context);
    final today = _today;
    final leading = _month.weekday - 1;
    final count = DateTime.utc(_month.year, _month.month + 1, 0).day;
    final cells = ((leading + count + 6) ~/ 7) * 7;
    final currentMonth =
        today.year == _month.year && today.month == _month.month;
    return FieldPageFrame(
      artMotif: CheerfulMotif.journal,
      key: const Key('journal-calendar-frame'),
      header: PageHeader(
        key: const Key('journal-page-header'),
        contextLabel: '日志',
        showActionLabels: true,
        bottomHeight: 48,
        bottom: _monthHeader(context, currentMonth),
        actions: [
          HeaderAction(
            glyph: PaperGlyph.plus,
            semanticLabel: '创建日志',
            label: '写日志',
            tooltip: '创建日志',
            enabled: !_openingEditor && _repository is JournalDateRepository,
            onPressed: _createToday,
          ),
        ],
      ),
      // 外壳可见性与路由遮挡分开；不能把遮挡回调的 false 再作为
      // 框架的外部可见性，否则返回时会把页面永久锁在隐藏状态。
      isVisible: FieldPageVisibilityScope.isPageVisible(context),
      onVisibilityChanged: (visible) {
        final wasVisible = _visible;
        _visible = visible;
        if (visible && !wasVisible) unawaited(_load());
      },
      onRefresh: _load,
      child: LayoutBuilder(
        builder: (context, viewport) {
          final text = Theme.of(context).textTheme;
          double lineHeight(TextStyle? style) {
            final painter = TextPainter(
              text: TextSpan(text: '日志', style: style),
              textDirection: Directionality.of(context),
              textScaler: MediaQuery.textScalerOf(context),
            )..layout();
            return math.max(
              painter.height,
              MediaQuery.textScalerOf(context).scale(style?.fontSize ?? 14) *
                  (style?.height ?? 1.4),
            );
          }

          final bodyLine = lineHeight(text.bodyMedium?.copyWith(height: 1.4));
          final badgeLine = lineHeight(text.labelMedium) + 4;
          // 日期行按实际文字尺度增长：基准视觉圆点为 36dp，额外留 12dp
          // 呼吸/触点空间；最小值不低于 48dp。七列宽度仍由网格均分。
          final double dateCellHeight = math.max(
            48.0,
            MediaQuery.textScalerOf(context).scale(36) + 12,
          );
          // 三条摘要始终保留；每张卡按标题、12dp 间距、两行正文与外边距
          // 计算自然最小高度，不再用 Expanded 把它们挤进固定剩余空间。
          final double recentCardHeight =
              8 + badgeLine + 12 + bodyLine * 2 + 8 + 8;
          final double availableHeight = math.max(
            0.0,
            viewport.maxHeight - AppSpace.fieldPage * 2,
          );
          return SingleChildScrollView(
            key: const PageStorageKey('journal-calendar-scroll'),
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(AppSpace.fieldPage),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: availableHeight),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_loading) const LinearProgressIndicator(),
                  if (_error != null)
                    SizedBox(
                      height: 48,
                      child: Row(
                        children: [
                          Expanded(
                            child: Tooltip(
                              message: _error!,
                              child: Text(
                                _error!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: colors.danger),
                              ),
                            ),
                          ),
                          TextButton(onPressed: _load, child: const Text('重试')),
                        ],
                      ),
                    ),
                  const SizedBox(height: AppSpace.sm),
                  Row(
                    children: [
                      for (final name in ['一', '二', '三', '四', '五', '六', '日'])
                        Expanded(
                          child: Center(
                            child: Text(
                              name,
                              style: TextStyle(color: colors.inkMuted),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpace.sm),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      mainAxisExtent: dateCellHeight,
                      crossAxisCount: 7,
                    ),
                    itemCount: cells,
                    itemBuilder: (context, index) {
                      final number = index - leading + 1;
                      if (number < 1 || number > count) {
                        return const SizedBox.shrink();
                      }
                      final date = DateTime.utc(
                        _month.year,
                        _month.month,
                        number,
                      );
                      final written = _entries.containsKey(number);
                      final isToday = JournalBusinessDay.isSameDay(date, today);
                      final canBackfill = JournalBusinessDay.canBackfill(
                        date,
                        today,
                      );
                      final selected =
                          _selected != null &&
                          JournalBusinessDay.isSameDay(date, _selected!);
                      final CalendarHolidayMark? holidayMark = _holidayStore
                          ?.markFor(date);
                      return Semantics(
                        label:
                            '${AppDate.day(date)}${isToday ? '，今天' : ''}，${written ? '已写日志' : '未写日志'}'
                            '${holidayMark == null ? '' : '，${holidayMark.semanticsLabel}'}',
                        selected: selected,
                        button: true,
                        child: Tooltip(
                          message: written
                              ? '查看当天日志'
                              : isToday
                              ? '填写今天的日志'
                              : canBackfill
                              ? '补写当天日志（保存后 24 小时内仍可编辑）'
                              : '该日期没有日志',
                          child: InkWell(
                            key: ValueKey('journal-calendar-day-$number'),
                            onTap: _loading || _error != null
                                ? null
                                : () => _openDate(date),
                            borderRadius: BorderRadius.circular(12),
                            // 选中态只进入 Semantics，不画圆角矩形框；今天边框与
                            // 已写填充由 JournalDayMarker 自己承担。
                            child: Padding(
                              padding: const EdgeInsets.all(2),
                              child: SizedBox.expand(
                                child: Stack(
                                  children: <Widget>[
                                    Center(
                                      child: JournalDayMarker(
                                        key: ValueKey(
                                          'journal-day-marker-$number',
                                        ),
                                        day: date,
                                        hasJournal: written,
                                        isToday: isToday,
                                        diameter: 36,
                                      ),
                                    ),
                                    if (holidayMark != null)
                                      Positioned(
                                        top: 0,
                                        right: 0,
                                        child: CalendarHolidayBadge(
                                          key: CalendarKeys.holidayBadge(date),
                                          mark: holidayMark,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: AppSpace.sm),
                  const SizedBox(
                    height: 48,
                    child: Center(child: CheerfulDoodleDivider()),
                  ),
                  for (var index = 0; index < 3; index++)
                    SizedBox(
                      height: recentCardHeight,
                      child: _recentDay(index),
                    ),
                  const SizedBox(height: AppSpace.sm),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _recentDay(int index) {
    final today = _today;
    final date = DateTime.utc(today.year, today.month, today.day - index);
    final entry = _recentEntries[date];
    final colors = AppTheme.colors(context);
    final preview = _loading
        ? '读取中…'
        : _error != null
        ? '读取失败，请重试'
        : entry == null
        ? '未提交日志'
        : (entry.preview?.trim().isNotEmpty ?? false)
        ? entry.preview!.trim()
        : '已提交日志';
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: CheerfulSkin.enabled(context)
            ? colors.surface
            : index == 0
            ? Color.alphaBlend(
                colors.butter.withValues(alpha: .18),
                colors.surface,
              )
            : colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(
            CheerfulSkin.enabled(context) ? AppRadius.card : 16,
          ),
          side: BorderSide(
            color: CheerfulSkin.enabled(context)
                ? colors.hairline
                : colors.hairline.withValues(alpha: .12),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey('journal-recent-day-$index'),
          onTap: _loading || _error != null ? null : () => _openDate(date),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: LayoutBuilder(
              builder: (context, available) {
                final labelStyle = Theme.of(context).textTheme.labelMedium;
                final painter = TextPainter(
                  text: TextSpan(text: '今天', style: labelStyle),
                  textScaler: MediaQuery.textScalerOf(context),
                  textDirection: Directionality.of(context),
                )..layout();
                final headerHeight = math.min(
                  math.max(painter.height + 4, 16.0),
                  math.max(0.0, available.maxHeight - 12),
                );
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      height: headerHeight,
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: index == 0
                                  ? colors.butter
                                  : colors.mint.withValues(alpha: .55),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              ['今天', '昨天', '前天'][index],
                              style: Theme.of(context).textTheme.labelMedium
                                  ?.copyWith(fontWeight: FontWeight.w600),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              '${date.month}月${date.day}日',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.labelMedium
                                  ?.copyWith(color: colors.inkMuted),
                            ),
                          ),
                          if (CheerfulSkin.enabled(context) &&
                              MediaQuery.sizeOf(context).width >= 360 &&
                              MediaQuery.textScalerOf(context).scale(1) <= 1.3)
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: CheerfulArt(
                                size: const Size(20, 16),
                                motif: switch (index) {
                                  0 => CheerfulMotif.calendar,
                                  1 => CheerfulMotif.pencil,
                                  _ => CheerfulMotif.bookmark,
                                },
                              ),
                            ),
                          const PaperIcon(PaperGlyph.chevronRight, size: 16),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, box) {
                          final style = Theme.of(context).textTheme.bodyMedium!
                              .copyWith(color: colors.inkMuted, height: 1.4);
                          final lineHeight =
                              MediaQuery.textScalerOf(context)
                                  .scale(style.fontSize!) *
                              1.4;
                          return ClipRect(
                            child: CheerfulRuledPaper(
                              lineHeight: lineHeight,
                              child: Text(
                                preview,
                                style: style,
                                maxLines: (box.maxHeight / lineHeight)
                                    .floor()
                                    .clamp(1, 2),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _generation++;
    _holidayStore?.removeListener(_onHolidayChanged);
    _dayTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
