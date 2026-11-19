import 'dart:async';

import 'package:flutter/material.dart';
import 'package:pandora_actions/core/auth/auth_session_controller.dart';
import 'package:pandora_actions/core/auth/session_gate.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/time/business_time.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/core/avatar/user_avatar.dart';
import 'package:pandora_actions/core/people_lookup/people_lookup_repository.dart';

import '../../navigation/field_page_dependencies.dart';
import '../../navigation/field_page_visibility.dart';
import '../../navigation/session_bound_route.dart';
import '../../pages/field_task_detail_page.dart';
import '../annotations/annotation_repository.dart';
import '../calendar/calendar_clock.dart';
import '../calendar/calendar_controller.dart';
import '../calendar/calendar_continuous_month_view.dart';
import '../calendar/calendar_date_math.dart';
import '../calendar/calendar_day_view.dart';
import '../calendar/calendar_layout.dart';
import '../calendar/calendar_metrics.dart';
import '../calendar/calendar_models.dart';
import '../calendar/calendar_month_picker.dart';
import '../calendar/calendar_month_view.dart';
import '../calendar/calendar_period_transition.dart';
import '../calendar/calendar_repository.dart';
import '../calendar/calendar_week_time_layout.dart';
import '../calendar/calendar_week_view.dart';
import '../holiday/holiday_store.dart';
import '../journal/domain/journal_entry.dart';
import '../journal/domain/journal_failure.dart';
import '../journal/domain/journal_repository.dart';
import '../journal/ui/journal_day_marker.dart';
import '../journal/ui/journal_read_page.dart';
import 'person_calendar_overview.dart';

enum _PersonPhase { loading, ready, failed, denied }

/// 目标员工视图：身份头 + 单张横向联系方式/完成率卡 + 固定 358×396 日历区。
///
/// 单一 `selectedDay` 锚点；切换模式不改变锚点，月日期格只选日。日历区内
/// 复用本人月/周/日任务布局与日志 marker，外层整页滚动可到达资料卡与日志列表。
class FieldPersonCalendarPage extends StatelessWidget {
  const FieldPersonCalendarPage({
    super.key,
    required this.personId,
    this.person,
    this.calendarRepository,
    this.journalMonthRepository,
    this.overviewRepository,
    this.journalRepository,
    this.annotationRepository,
    this.onOpenJournal,
    this.onOpenTask,
    this.onBack,
    this.clock,
    this.businessTime,
    this.sessionController,
    this.holidayCalendarStore,
  });

  final String personId;

  /// 人员查找摘要；仅作为仍可用的来源提示，页面资料以概览为准。
  final LookupPerson? person;

  final FieldCalendarRepository? calendarRepository;
  final JournalMonthForPersonRepository? journalMonthRepository;
  final PersonCalendarOverviewRepository? overviewRepository;
  final JournalRepository? journalRepository;
  final AnnotationRepository? annotationRepository;
  final ValueChanged<String>? onOpenJournal;
  final ValueChanged<String>? onOpenTask;
  final VoidCallback? onBack;
  final CalendarClock? clock;
  final BusinessTime? businessTime;
  final AuthSessionController? sessionController;
  final HolidayCalendarStore? holidayCalendarStore;

  @override
  Widget build(BuildContext context) {
    final FieldPageDependencies dependencies = FieldPageDependencies.of(
      context,
    );
    final BusinessTime time =
        businessTime ??
        dependencies.businessTime ??
        BusinessTime.fromEnvironment();
    return _PersonCalendarView(
      // 同一宿主实例切换 personId 时，target-owned controller、日志缓存和
      // 资料/任务状态必须整体重建，不能沿用上一位员工的数据。
      key: ValueKey<String>('person-calendar-target-$personId'),
      personId: personId,
      person: person,
      calendarRepository:
          calendarRepository ??
          dependencies.personCalendarRepository(personId) ??
          const UnavailableCalendarRepository(),
      journalMonthRepository:
          journalMonthRepository ?? dependencies.personJournalMonthRepository,
      overviewRepository:
          overviewRepository ?? dependencies.personCalendarOverviewRepository,
      journalRepository: journalRepository ?? dependencies.journalRepository,
      annotationRepository:
          annotationRepository ??
          dependencies.dataSources?.annotationRepository,
      onOpenJournal: onOpenJournal,
      onOpenTask: onOpenTask,
      onBack: onBack,
      clock: clock ?? CalendarClock(time: time),
      businessTime: time,
      sessionController: sessionController ?? dependencies.sessionController,
      holidayCalendarStore:
          holidayCalendarStore ?? dependencies.holidayCalendarStore,
      dependencies: dependencies,
    );
  }
}

class _PersonCalendarView extends StatefulWidget {
  const _PersonCalendarView({
    super.key,
    required this.personId,
    this.person,
    required this.calendarRepository,
    required this.journalMonthRepository,
    required this.overviewRepository,
    required this.journalRepository,
    required this.annotationRepository,
    required this.clock,
    required this.businessTime,
    required this.dependencies,
    this.onOpenJournal,
    this.onOpenTask,
    this.onBack,
    this.sessionController,
    this.holidayCalendarStore,
  });

  final String personId;
  final LookupPerson? person;
  final FieldCalendarRepository calendarRepository;
  final JournalMonthForPersonRepository? journalMonthRepository;
  final PersonCalendarOverviewRepository? overviewRepository;
  final JournalRepository? journalRepository;
  final AnnotationRepository? annotationRepository;
  final CalendarClock clock;
  final BusinessTime businessTime;
  final FieldPageDependencies dependencies;
  final ValueChanged<String>? onOpenJournal;
  final ValueChanged<String>? onOpenTask;
  final VoidCallback? onBack;
  final AuthSessionController? sessionController;
  final HolidayCalendarStore? holidayCalendarStore;

  @override
  State<_PersonCalendarView> createState() => _PersonCalendarViewState();
}

enum _PersonCalendarMode { month, week, day }

class _PersonCalendarViewState extends State<_PersonCalendarView>
    with TickerProviderStateMixin {
  final GlobalKey<CalendarContinuousMonthViewState> _continuousMonthKey =
      GlobalKey<CalendarContinuousMonthViewState>();
  late final CalendarController _controller = CalendarController(
    repository: widget.calendarRepository,
    clock: widget.clock,
  );

  late final AnimationController _swipeSettle;
  double _swipeOffset = 0;
  double _swipeTravel = 0;
  double _swipeSettleFrom = 0;
  double _swipeExtent = 1;
  bool _swiping = false;
  bool _reduceMotion = false;

  _PersonPhase _phase = _PersonPhase.loading;
  _PersonCalendarMode _mode = _PersonCalendarMode.month;
  late DateTime _selectedDay;
  PersonCalendarOverview? _overview;
  DateTime? _overviewLoadedMonth;
  Map<DateTime, List<JournalSummary>> _journalMonths =
      <DateTime, List<JournalSummary>>{};
  String? _error;
  String? _refreshError;
  String? _loadingKey;
  int _generation = 0;
  bool _visible = true;
  bool _sessionClosed = false;
  bool _started = false;
  bool _windowReady = false;
  bool _windowLoading = false;
  Set<DateTime> _visibleJournalMonths = <DateTime>{};
  bool _continuousLoadScheduled = false;
  AuthSessionController? _observedSession;
  String? _observedUserId;

  DateTime get _weekStart => CalendarDateMath.startOfWeek(_selectedDay);

  DateTime get _anchorMonth {
    switch (_mode) {
      case _PersonCalendarMode.month:
        return CalendarDateMath.startOfMonth(_selectedDay);
      case _PersonCalendarMode.week:
        return CalendarDateMath.startOfMonth(_weekStart);
      case _PersonCalendarMode.day:
        return CalendarDateMath.startOfMonth(_selectedDay);
    }
  }

  CalendarLevel get _level => switch (_mode) {
    _PersonCalendarMode.month => CalendarLevel.month,
    _PersonCalendarMode.week => CalendarLevel.week,
    _PersonCalendarMode.day => CalendarLevel.day,
  };

  String get _windowKey {
    final DateTime start = switch (_mode) {
      _PersonCalendarMode.month => _anchorMonth,
      _PersonCalendarMode.week => _weekStart,
      _PersonCalendarMode.day => _selectedDay,
    };
    final String visible = _mode == _PersonCalendarMode.month
        ? (_visibleJournalMonths.toList()..sort())
              .map((m) => m.toIso8601String())
              .join(',')
        : '';
    return '${_mode.name}:${start.toIso8601String()}:$visible';
  }

  List<DateTime> get _requiredLogMonths {
    if (_mode == _PersonCalendarMode.month) {
      return <DateTime>{
        _monthKey(_anchorMonth),
        ..._visibleJournalMonths,
      }.toList(growable: false)..sort();
    }
    if (_mode == _PersonCalendarMode.week) {
      final DateTime end = CalendarDateMath.addDays(
        _weekStart,
        CalendarDateMath.daysPerWeek - 1,
      );
      return <DateTime>[
        _monthKey(_weekStart),
        if (!CalendarDateMath.isSameMonth(_weekStart, end)) _monthKey(end),
      ];
    }
    return <DateTime>[_monthKey(_anchorMonth)];
  }

  List<JournalSummary> get _selectedMonthLogs {
    if (!_currentWindowReady) return const <JournalSummary>[];
    final Map<DateTime, JournalSummary> byDate = <DateTime, JournalSummary>{};
    for (final JournalSummary row
        in _journalMonths[_monthKey(_selectedDay)] ??
            const <JournalSummary>[]) {
      byDate.putIfAbsent(_dateKey(row.businessDate), () => row);
    }
    return byDate.values.toList(growable: false)..sort(
      (JournalSummary a, JournalSummary b) =>
          b.businessDate.compareTo(a.businessDate),
    );
  }

  Map<DateTime, String> get _journalIds {
    if (!_currentWindowReady) return const <DateTime, String>{};
    final Map<DateTime, String> ids = <DateTime, String>{};
    for (final DateTime month in _requiredLogMonths) {
      for (final JournalSummary row
          in _journalMonths[month] ?? const <JournalSummary>[]) {
        ids[_dateKey(row.businessDate)] = row.id;
      }
    }
    return ids;
  }

  bool get _hasJournalAction =>
      widget.onOpenJournal != null || widget.journalRepository != null;

  /// 当前窗口所需的日志月份是否全部已经取到（空结果也算取到）。
  ///
  /// 周跨月时两个月都齐备才展示 marker/列表，避免一半新月份、一半旧缓存。
  bool get _journalsReadyForCurrentWindow =>
      _requiredLogMonths.every(_journalMonths.containsKey);

  /// 当前窗口的任务、日志与概览是否全部成功。加载中只显示局部占位，
  /// 不把旧窗口内容带进新日期。
  bool get _currentWindowReady =>
      _windowReady && _journalsReadyForCurrentWindow;

  bool get _completionLoading =>
      _overviewLoadedMonth != _monthKey(_anchorMonth);

  @override
  void initState() {
    super.initState();
    _selectedDay = _controller.today;
    _swipeSettle = AnimationController(
      vsync: this,
      duration: CalendarPeriodMotion.dragReturnDuration,
    );
    _controller.addListener(_onControllerChanged);
    widget.holidayCalendarStore?.addListener(_onHolidayChanged);
    _observeSession();
    scheduleMicrotask(() => _loadWindow());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final bool reduceMotion =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduceMotion && !_reduceMotion) {
      _swipeSettle.stop();
      _swipeOffset = 0;
      _swipeTravel = 0;
      _swipeSettleFrom = 0;
      _swiping = false;
    }
    _reduceMotion = reduceMotion;
    _visible = FieldPageVisibilityScope.isPageVisible(context);
    if (!_visible) {
      // 被详情/其他路由遮挡时中止跟手态；回到页面后按当前窗口重新读取。
      _swipeSettle.stop();
      _swipeOffset = 0;
      _swipeTravel = 0;
      _swipeSettleFrom = 0;
      _swiping = false;
      _windowLoading = false;
    }
    if (_visible && !_started) {
      _started = true;
      scheduleMicrotask(() => _loadWindow());
    } else if (_visible && (_phase != _PersonPhase.ready || !_windowReady)) {
      scheduleMicrotask(() => _loadWindow());
    }
  }

  @override
  void dispose() {
    _generation++;
    _swipeSettle.dispose();
    _observedSession?.removeListener(_onSessionControllerChanged);
    widget.holidayCalendarStore?.removeListener(_onHolidayChanged);
    _controller.removeListener(_onControllerChanged);
    _controller.dispose();
    super.dispose();
  }

  CalendarFailure? get _currentTaskFailure => _mode == _PersonCalendarMode.day
      ? _controller.dayFailure ?? _controller.failure
      : _controller.failure;

  bool get _currentTaskDenied =>
      _currentTaskFailure?.kind == CalendarFailureKind.denied ||
      _controller.phase == CalendarPagePhase.denied ||
      (_mode == _PersonCalendarMode.day &&
          _controller.dayPhase == CalendarPagePhase.denied);

  void _onControllerChanged() {
    if (!mounted) return;
    if (_phase == _PersonPhase.ready && _currentTaskDenied) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _phase == _PersonPhase.ready) {
          _deny('没有查看该员工日志、任务或完成率的权限。');
        }
      });
      return;
    }
    setState(() {});
  }

  void _onHolidayChanged() {
    if (mounted) setState(() {});
  }

  void _observeSession() {
    final AuthSessionController? next = widget.sessionController;
    if (identical(next, _observedSession)) return;
    _observedSession?.removeListener(_onSessionControllerChanged);
    _observedSession = next;
    _observedUserId = next?.state.session?.user.id;
    next?.addListener(_onSessionControllerChanged);
  }

  void _onSessionControllerChanged() {
    if (!mounted || _sessionClosed) return;
    final String? current = _observedSession?.state.session?.user.id;
    if (current == _observedUserId) return;
    _sessionClosed = true;
    _generation++;
    _deny('会话已变化，请重新进入员工视图。', exitToRoot: true);
  }

  /// 清空目标数据并切换到拒绝态。
  ///
  /// 服务端拒绝只关闭目标页自己的数据，**不关闭下面的查找栈**：用户返回时
  /// 仍应先回到原人员查找层级。只有会话变化才需要退出到根。
  void _deny(String message, {bool exitToRoot = false}) {
    if (!mounted) return;
    _sessionClosed = true;
    _generation++;
    _loadingKey = null;
    _windowLoading = false;
    _windowReady = false;
    setState(() {
      _phase = _PersonPhase.denied;
      _overview = null;
      _overviewLoadedMonth = null;
      _journalMonths = <DateTime, List<JournalSummary>>{};
      _refreshError = null;
      _error = message;
    });
    if (!exitToRoot) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final NavigatorState navigator = Navigator.of(
        context,
        rootNavigator: true,
      );
      if (navigator.canPop()) {
        navigator.popUntil((Route<dynamic> route) => route.isFirst);
      }
    });
  }

  Future<void> _loadWindow({bool refresh = false}) async {
    if (!mounted || _sessionClosed || !_visible) return;
    final String key = _windowKey;
    if (!refresh && _windowLoading && _loadingKey == key) {
      return;
    }
    final bool preserve = refresh && _phase == _PersonPhase.ready;
    // 同一人员已授权页面上的窗口切换不替换整页：保留资料卡/滚动容器，
    // 只把当前窗口标记为尚未完成，由各数据区域表达加载。
    final bool warmSwitch = !preserve && _phase == _PersonPhase.ready;
    final PersonCalendarOverview? oldOverview = _overview;
    final Map<DateTime, List<JournalSummary>> oldMonths = _journalMonths;

    final int generation = ++_generation;
    _loadingKey = key;
    _windowLoading = true;
    if (!preserve) {
      _windowReady = false;
    }
    _controller.showTargetWindow(level: _level, selectedDay: _selectedDay);
    final DateTime anchor = _anchorMonth;
    final List<DateTime> months = _requiredLogMonths;
    if (mounted) {
      setState(() {
        if (!preserve && !warmSwitch) {
          _phase = _PersonPhase.loading;
        }
        _error = null;
        _refreshError = null;
      });
    }

    Object? taskThrown;
    Object? journalThrown;
    Object? overviewThrown;
    final Map<DateTime, List<JournalSummary>> fetched =
        <DateTime, List<JournalSummary>>{};
    PersonCalendarOverview? overview;

    final Future<void> taskFuture = () async {
      try {
        await (refresh ? _controller.refresh() : _controller.ensureLoaded());
      } catch (error) {
        taskThrown = error;
      }
    }();
    final Future<void> journalFuture = () async {
      final JournalMonthForPersonRepository? repository =
          widget.journalMonthRepository;
      if (repository == null) {
        journalThrown = const JournalFailure(
          JournalFailureKind.backendUnavailable,
          '目标日志月历读取未接入。',
        );
        return;
      }
      try {
        final List<DateTime> targets = refresh
            ? months
            : months
                  .where((DateTime month) => !oldMonths.containsKey(month))
                  .toList(growable: false);
        for (final DateTime month in targets) {
          fetched[month] = await repository.loadJournalMonthForPerson(
            month,
            widget.personId,
          );
        }
      } catch (error) {
        journalThrown = error;
      }
    }();
    final Future<void> overviewFuture = () async {
      if (!refresh &&
          oldOverview != null &&
          _overviewLoadedMonth == _monthKey(anchor)) {
        overview = oldOverview;
        return;
      }
      final PersonCalendarOverviewRepository? repository =
          widget.overviewRepository;
      if (repository == null) {
        overviewThrown = StateError('目标月概览读取未接入。');
        return;
      }
      try {
        overview = await repository.loadOverview(widget.personId, anchor);
      } catch (error) {
        overviewThrown = error;
      }
    }();

    await Future.wait<void>(<Future<void>>[
      taskFuture,
      journalFuture,
      overviewFuture,
    ]);
    if (!mounted ||
        generation != _generation ||
        !_visible ||
        _sessionClosed ||
        key != _windowKey) {
      return;
    }
    _loadingKey = null;
    _windowLoading = false;

    final CalendarFailure? taskFailure = _currentTaskFailure;
    final bool taskDenied = _currentTaskDenied;
    final bool taskFailed =
        (_controller.phase == CalendarPagePhase.failed ||
            (_mode == _PersonCalendarMode.day &&
                _controller.dayPhase == CalendarPagePhase.failed)) &&
        !taskDenied;
    final bool journalDenied = _isJournalDenied(journalThrown);
    final CalendarFailure? overviewFailure = overviewThrown is CalendarFailure
        ? overviewThrown as CalendarFailure
        : null;
    final bool overviewDenied =
        overviewFailure?.kind == CalendarFailureKind.denied;

    if (taskDenied || journalDenied || overviewDenied) {
      _deny('没有查看该员工日志、任务或完成率的权限。');
      return;
    }

    final bool failed =
        taskThrown != null ||
        taskFailure != null ||
        taskFailed ||
        journalThrown != null ||
        overviewThrown != null ||
        overview == null;
    if (failed) {
      final String message = _failureMessage(
        taskFailure: taskFailure,
        taskThrown: taskThrown,
        journalThrown: journalThrown,
        overviewThrown: overviewThrown,
      );
      if (preserve) {
        setState(() {
          _phase = _PersonPhase.ready;
          _overview = oldOverview;
          _journalMonths = oldMonths;
          _refreshError = message;
          _error = null;
        });
      } else {
        setState(() {
          _phase = _PersonPhase.failed;
          _windowReady = false;
          _overview = null;
          _overviewLoadedMonth = null;
          _journalMonths = <DateTime, List<JournalSummary>>{};
          _refreshError = null;
          _error = message;
        });
      }
      return;
    }

    final Map<DateTime, List<JournalSummary>> nextMonths =
        Map<DateTime, List<JournalSummary>>.of(oldMonths);
    for (final DateTime month in months) {
      nextMonths[month] =
          fetched[month] ?? oldMonths[month] ?? const <JournalSummary>[];
    }
    setState(() {
      _phase = _PersonPhase.ready;
      _windowReady = true;
      _overview = overview;
      _overviewLoadedMonth = _monthKey(anchor);
      _journalMonths = nextMonths;
      _error = null;
      _refreshError = null;
    });
    // 滚动可能在同一月份请求进行时扩大了可见范围；完成当前批次后补齐。
    if (_mode == _PersonCalendarMode.month &&
        !_requiredLogMonths.every(_journalMonths.containsKey)) {
      _scheduleContinuousWindowLoad();
    }
  }

  bool _isJournalDenied(Object? error) =>
      error is JournalFailure &&
      error.kind == JournalFailureKind.permissionDenied;

  String _failureMessage({
    required CalendarFailure? taskFailure,
    required Object? taskThrown,
    required Object? journalThrown,
    required Object? overviewThrown,
  }) {
    if (journalThrown is JournalFailure) return journalThrown.message;
    if (overviewThrown is CalendarFailure) return overviewThrown.userMessage;
    if (overviewThrown != null) return '员工资料与完成率读取失败，请重试。';
    if (taskFailure != null) return taskFailure.userMessage;
    if (taskThrown != null) return '目标日历任务读取失败，请重试。';
    return '员工视图读取失败，请重试。';
  }

  void _setMode(_PersonCalendarMode mode) {
    if (_mode == mode) return;
    _stopSwipeMotion();
    setState(() {
      _mode = mode;
    });
    unawaited(_loadWindow());
  }

  void _onContinuousRange(DateTime first, DateTime last) {
    if (_mode != _PersonCalendarMode.month) return;
    _controller.ensureContinuousRange(first, last);
    final HolidayCalendarStore? store = widget.holidayCalendarStore;
    if (store != null) {
      unawaited(
        store.ensureRange(
          CalendarDateMath.addDays(first, -14),
          CalendarDateMath.addDays(last, 15),
        ),
      );
    }
    final Set<DateTime> months = <DateTime>{};
    DateTime month = _monthKey(first);
    final DateTime end = _monthKey(last);
    while (!month.isAfter(end)) {
      months.add(month);
      month = CalendarDateMath.addMonths(month, 1);
    }
    if (months.length == _visibleJournalMonths.length &&
        months.containsAll(_visibleJournalMonths)) {
      return;
    }
    _visibleJournalMonths = months;
    _scheduleContinuousWindowLoad();
  }

  void _onContinuousMonth(DateTime month) {
    if (_mode != _PersonCalendarMode.month ||
        CalendarDateMath.isSameMonth(month, _selectedDay)) {
      return;
    }
    final int lastDay = DateTime.utc(month.year, month.month + 1, 0).day;
    setState(() {
      _selectedDay = DateTime.utc(
        month.year,
        month.month,
        _clampDay(_selectedDay.day, lastDay),
      );
    });
    _scheduleContinuousWindowLoad();
  }

  void _scheduleContinuousWindowLoad() {
    if (_continuousLoadScheduled) return;
    _continuousLoadScheduled = true;
    scheduleMicrotask(() {
      _continuousLoadScheduled = false;
      if (mounted && _mode == _PersonCalendarMode.month) {
        unawaited(_loadWindow());
      }
    });
  }

  void _selectMonthDay(DateTime day) {
    final DateTime value = _dateKey(day);
    if (value == _selectedDay) return;
    _stopSwipeMotion();
    final bool monthChanged = !CalendarDateMath.isSameMonth(
      value,
      _selectedDay,
    );
    setState(() {
      _selectedDay = value;
    });
    _controller.selectDay(value);
    if (monthChanged) unawaited(_loadWindow());
  }

  void _openDayFromCalendar(DateTime day) {
    _stopSwipeMotion();
    setState(() {
      _mode = _PersonCalendarMode.day;
      _selectedDay = _dateKey(day);
    });
    unawaited(_loadWindow());
  }

  void _shiftPeriod({required bool forward, bool fromSwipe = false}) {
    if (!fromSwipe) _stopSwipeMotion();
    final int step = forward ? 1 : -1;
    final DateTime next;
    switch (_mode) {
      case _PersonCalendarMode.month:
        final DateTime month = CalendarDateMath.addMonths(
          CalendarDateMath.startOfMonth(_selectedDay),
          step,
        );
        final int lastDay = DateTime.utc(month.year, month.month + 1, 0).day;
        next = DateTime.utc(
          month.year,
          month.month,
          _clampDay(_selectedDay.day, lastDay),
        );
        break;
      case _PersonCalendarMode.week:
        next = CalendarDateMath.addDays(_selectedDay, step * 7);
        break;
      case _PersonCalendarMode.day:
        next = CalendarDateMath.addDays(_selectedDay, step);
        break;
    }
    setState(() {
      _selectedDay = next;
    });
    if (_mode == _PersonCalendarMode.month) {
      _continuousMonthKey.currentState?.scrollToMonth(next, focusDay: next);
    }
    unawaited(_loadWindow());
  }

  void _goToday() {
    final DateTime today = _controller.today;
    if (CalendarDateMath.isSameDay(today, _selectedDay)) return;
    _stopSwipeMotion();
    setState(() {
      _selectedDay = today;
    });
    if (_mode == _PersonCalendarMode.month) {
      _continuousMonthKey.currentState?.scrollToMonth(today, focusDay: today);
    }
    unawaited(_loadWindow());
  }

  Future<void> _pickMonth() async {
    if (_mode != _PersonCalendarMode.month) return;
    final DateTime? selected = await CalendarMonthPickerDialog.show(
      context,
      initialMonth: _anchorMonth,
      today: _controller.today,
    );
    if (!mounted || selected == null) return;
    _stopSwipeMotion();
    final int lastDay = DateTime.utc(selected.year, selected.month + 1, 0).day;
    final DateTime day = DateTime.utc(
      selected.year,
      selected.month,
      _clampDay(_selectedDay.day, lastDay),
    );
    setState(() {
      _selectedDay = day;
    });
    _continuousMonthKey.currentState?.scrollToMonth(day, focusDay: day);
    unawaited(_loadWindow());
  }

  // ---- 日历区横向跟手翻阅 ------------------------------------------------

  double get _visualSwipeOffset {
    if (_swiping) return _swipeOffset;
    if (!_swipeSettle.isAnimating) return 0;
    return _swipeSettleFrom *
        (1 - CalendarPeriodMotion.curve.transform(_swipeSettle.value));
  }

  void _stopSwipeMotion() {
    _swipeSettle.stop();
    _swipeSettleFrom = 0;
    _swipeOffset = 0;
    _swipeTravel = 0;
    _swiping = false;
  }

  void _startSwipe(DragStartDetails details) {
    if (_phase != _PersonPhase.ready) return;
    _swipeSettle.stop();
    _swipeSettleFrom = 0;
    setState(() {
      _swiping = true;
      _swipeTravel = 0;
      _swipeOffset = 0;
    });
  }

  void _updateSwipe(DragUpdateDetails details) {
    if (!_swiping) return;
    final double delta = details.primaryDelta ?? 0;
    _swipeTravel += delta;
    if (_reduceMotion) return;
    final double limit = _swipeExtent * CalendarPeriodMotion.maxDragFraction;
    final double next = _swipeTravel.clamp(-limit, limit).toDouble();
    if (next == _swipeOffset) return;
    setState(() => _swipeOffset = next);
  }

  void _endSwipe(DragEndDetails details) {
    if (!_swiping) return;
    final double travel = _swipeTravel;
    final double velocity = details.primaryVelocity ?? 0;
    _swipeTravel = 0;
    final bool commit =
        travel.abs() >= CalendarPeriodMotion.swipeCommitDistance ||
        (travel.abs() >= CalendarPeriodMotion.swipeInertiaDistance &&
            velocity.abs() >= CalendarPeriodMotion.swipeCommitVelocity);
    if (!commit) {
      _settleSwipeBack();
      return;
    }

    final double from = _swipeOffset;
    _swipeOffset = 0;
    _swiping = false;
    _swipeSettleFrom = 0;
    if (!_reduceMotion && from.abs() >= 0.5) {
      _swipeSettleFrom = from;
      _swipeSettle.duration = CalendarPeriodMotion.duration;
      _swipeSettle.forward(from: 0);
    }
    // 新窗口内容从抬手附近的局部偏移滑回原位；页面外壳与资料卡不动。
    _shiftPeriod(forward: travel < 0, fromSwipe: true);
  }

  void _cancelSwipe() {
    if (!_swiping) return;
    _settleSwipeBack();
  }

  void _settleSwipeBack() {
    final double from = _swipeOffset;
    _swipeTravel = 0;
    _swipeOffset = 0;
    _swiping = false;
    _swipeSettleFrom = 0;
    if (_reduceMotion || from.abs() < 0.5) {
      if (mounted) setState(() {});
      return;
    }
    _swipeSettleFrom = from;
    _swipeSettle.duration = CalendarPeriodMotion.dragReturnDuration;
    _swipeSettle.forward(from: 0);
    if (mounted) setState(() {});
  }

  String get _periodLabel {
    final String month = AppDate.month(_anchorMonth);
    switch (_mode) {
      case _PersonCalendarMode.month:
        return month;
      case _PersonCalendarMode.week:
        final DateTime end = CalendarDateMath.addDays(
          _weekStart,
          CalendarDateMath.daysPerWeek - 1,
        );
        return '${_shortDay(_weekStart)}–${_shortDay(end)}';
      case _PersonCalendarMode.day:
        return '${_shortDay(_selectedDay)} '
            '${AppDate.weekdayLabel(_selectedDay.weekday)}';
    }
  }

  String _shortDay(DateTime date) =>
      '${date.month.toString().padLeft(2, '0')}.'
      '${date.day.toString().padLeft(2, '0')}';

  int _clampDay(int day, int lastDay) =>
      day < 1 ? 1 : (day > lastDay ? lastDay : day);

  DateTime _dateKey(DateTime value) =>
      DateTime.utc(value.year, value.month, value.day);

  DateTime _monthKey(DateTime value) => DateTime.utc(value.year, value.month);

  String? _journalIdFor(DateTime day) => _journalIds[_dateKey(day)];

  bool _hasJournal(DateTime day) => _journalIds.containsKey(_dateKey(day));

  JournalSummary? _summaryFor(DateTime day) {
    if (!_currentWindowReady) return null;
    final DateTime target = _dateKey(day);
    for (final JournalSummary row
        in _journalMonths[_monthKey(day)] ?? const <JournalSummary>[]) {
      if (_dateKey(row.businessDate) == target) return row;
    }
    return null;
  }

  void _openJournalDay(DateTime day) {
    final DateTime target = _dateKey(day);
    if (!mounted) return;
    setState(() {
      _selectedDay = target;
    });
    _controller.selectDay(target);
    final String? id = _journalIdFor(target);
    if (id != null) unawaited(_openJournal(id));
  }

  Future<void> _openJournal(String journalId) async {
    final ValueChanged<String>? explicit = widget.onOpenJournal;
    if (explicit != null) {
      explicit(journalId);
      return;
    }
    final JournalRepository? repository = widget.journalRepository;
    if (repository == null) return;
    final AuthSessionController? session = widget.sessionController;
    await Navigator.of(context, rootNavigator: true).push<void>(
      MaterialPageRoute(
        builder: (BuildContext routeContext) {
          final Widget page = JournalReadPage(
            journalId: journalId,
            repository: repository,
            businessTime: widget.businessTime,
            annotationRepository: widget.annotationRepository,
          );
          final Widget content = session == null
              ? page
              : SessionGate(controller: session, child: page);
          return FieldPageDependenciesScope(
            dependencies: widget.dependencies,
            child: session == null
                ? content
                : SessionBoundRoute(controller: session, child: content),
          );
        },
      ),
    );
  }

  void _openTaskDetail(String taskId) {
    final ValueChanged<String>? explicit = widget.onOpenTask;
    if (explicit != null) {
      explicit(taskId);
      return;
    }
    unawaited(_pushTaskDetail(taskId));
  }

  Future<void> _pushTaskDetail(String taskId) async {
    final AuthSessionController? session = widget.sessionController;
    await Navigator.of(context, rootNavigator: true).push<void>(
      MaterialPageRoute(
        builder: (BuildContext routeContext) {
          final Widget page = FieldTaskDetailPage(
            taskId: taskId,
            repository: widget.dependencies.taskDetailRepository,
            assigneeDirectory: widget.dependencies.assigneeDirectory,
            onBack: () => Navigator.of(routeContext).pop(),
          );
          final Widget content = session == null
              ? page
              : SessionGate(controller: session, child: page);
          return FieldPageDependenciesScope(
            dependencies: widget.dependencies,
            child: session == null
                ? content
                : SessionBoundRoute(controller: session, child: content),
          );
        },
      ),
    );
  }

  Future<void> _showDayTasks(DateTime day) async {
    final List<CalendarTask> tasks =
        (_mode == _PersonCalendarMode.month
                ? _controller.continuousTasks
                : _controller.rangeTasks)
            .where((CalendarTask task) => task.covers(day))
            .toList(growable: false);
    if (tasks.isEmpty) return;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (BuildContext sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                AppDate.day(day),
                style: Theme.of(sheetContext).textTheme.titleMedium,
              ),
            ),
            SizedBox(
              height: 320,
              child: ListView(
                children: <Widget>[
                  for (final CalendarTask task in tasks)
                    Builder(
                      builder: (BuildContext tileContext) {
                        final AppColors colors = AppTheme.colors(tileContext);
                        final Color fill = CalendarTaskTint.fill(
                          tileContext,
                          task,
                        );
                        final Color ink = AppColors.readableInk(
                          fill,
                          colors.ink,
                        );
                        final Color mutedInk = AppColors.readableInk(
                          fill,
                          colors.inkMuted,
                        );
                        return ListTile(
                          key: ValueKey('person-calendar-day-task-${task.id}'),
                          tileColor: fill,
                          leading: CircleAvatar(
                            backgroundColor: fill,
                            radius: 8,
                          ),
                          title: Text(
                            task.title,
                            maxLines: 2,
                            style: AppTheme.text(tileContext).body
                                .copyWith(color: ink),
                          ),
                          subtitle: Text(
                            task.statusLabel,
                            style: AppTheme.text(tileContext).dense
                                .copyWith(color: mutedInk),
                          ),
                          trailing: PaperIcon(
                            PaperGlyph.chevronRight,
                            color: mutedInk,
                          ),
                          onTap: () {
                            Navigator.of(sheetContext).pop();
                            _openTaskDetail(task.id);
                          },
                        );
                      },
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  CalendarMonthDayDecorator _dayDecorator(BuildContext context) =>
      (
        BuildContext context, {
        required DateTime day,
        required bool inMonth,
        required bool isToday,
        required bool isSelected,
      }) => JournalDayMarker(
        key: ValueKey('person-calendar-day-marker-${day.day}'),
        day: day,
        hasJournal: _hasJournal(day),
        isToday: isToday,
        inMonth: inMonth,
        diameter: CalendarMetrics.compactMonthDateRowHeight(context),
        fontSize: CalendarMetrics.compactMonthDateFontSize,
      );

  CalendarWeekDayDecorator _weekDayDecorator(BuildContext context) =>
      (
        BuildContext context, {
        required DateTime day,
        required bool isToday,
        required bool isSelected,
      }) => JournalDayMarker(
        key: ValueKey('person-calendar-week-marker-${day.day}'),
        day: day,
        hasJournal: _hasJournal(day),
        isToday: isToday,
        inMonth: true,
        diameter: CalendarMetrics.monthDateRowHeight(context),
      );

  Widget? _identity(BuildContext context) {
    final String? name = _overview?.name;
    final String? position = widget.person?.position;
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    return Row(
      key: const Key('person-detail-identity'),
      children: <Widget>[
        UserAvatar(
          key: const Key('person-detail-avatar'),
          userId: widget.personId,
          name: name ?? '',
          radius: 18,
          fallbackTextKey: const Key('person-detail-avatar-initial'),
        ),
        const SizedBox(width: AppSpace.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Text(
                name ?? '—',
                key: const Key('person-detail-name'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.section.copyWith(color: colors.ink, height: 1),
              ),
              if (position != null && position.trim().isNotEmpty)
                Text(
                  position,
                  key: const Key('person-detail-position'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.dense.copyWith(color: colors.inkMuted, height: 1),
                ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return FieldPageFrame(
      artMotif: CheerfulMotif.calendar,
      key: const Key('person-calendar-frame'),
      header: PageHeader(
        key: const Key('person-calendar-header'),
        contextWidget: _phase == _PersonPhase.ready ? _identity(context) : null,
        showBack: true,
        onBack: widget.onBack ?? () => Navigator.of(context).maybePop(),
        automaticallyImplyLeading: false,
      ),
      isVisible: _visible,
      onRefresh: () => _loadWindow(refresh: true),
      child: _phase == _PersonPhase.ready
          ? _readyBody(context)
          : _phase == _PersonPhase.loading
          ? _loadingBody(context)
          : AsyncRegion(
              key: const Key('person-calendar-state'),
              phase: switch (_phase) {
                _PersonPhase.loading => AsyncPhase.loading,
                _PersonPhase.denied => AsyncPhase.denied,
                _PersonPhase.failed => AsyncPhase.failed,
                _PersonPhase.ready => AsyncPhase.ready,
              },
              loadingLabel: '正在读取该员工的日志、任务与完成率',
              errorTitle: '员工视图读取失败',
              errorMessage: _error,
              deniedTitle: '没有访问权限',
              deniedMessage: _error ?? '当前账号没有查看该员工日志或任务的权限。',
              onRetry: _phase == _PersonPhase.loading
                  ? null
                  : () => unawaited(_loadWindow()),
            ),
    );
  }

  Widget _loadingBody(BuildContext context) {
    return SingleChildScrollView(
      key: const PageStorageKey<String>('person-calendar-scroll'),
      padding: const EdgeInsets.fromLTRB(
        AppSpace.fieldPage,
        AppSpace.xs,
        AppSpace.fieldPage,
        AppSpace.lg,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Align(
            alignment: Alignment.center,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 358),
              child: SizedBox(height: 396, child: _calendarCard(context)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _readyBody(BuildContext context) {
    return SingleChildScrollView(
      key: const PageStorageKey<String>('person-calendar-scroll'),
      padding: const EdgeInsets.fromLTRB(
        AppSpace.fieldPage,
        AppSpace.xs,
        AppSpace.fieldPage,
        AppSpace.lg,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (_refreshError != null)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.sm),
              child: _RefreshErrorBanner(
                message: _refreshError!,
                onRetry: () => unawaited(_loadWindow(refresh: true)),
              ),
            ),
          PersonContactCompletionCard(
            overview: _overview,
            month: _anchorMonth,
            completionLoading: _completionLoading,
          ),
          const SizedBox(height: AppSpace.sm),
          Align(
            alignment: Alignment.center,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 358),
              child: SizedBox(height: 396, child: _calendarCard(context)),
            ),
          ),
          const SizedBox(height: AppSpace.md),
          _MonthJournalSection(
            month: _selectedDay,
            rows: _selectedMonthLogs,
            loading: !_currentWindowReady,
            onOpen: _openJournal,
          ),
        ],
      ),
    );
  }

  Widget _calendarCard(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    return PaperCard(
      key: const Key('person-calendar-card'),
      padding: EdgeInsets.zero,
      child: ClipRRect(
        borderRadius: AppRadius.cardBorder,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 8, 0),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      '工作日历',
                      style: AppTheme.text(context).body.copyWith(
                        color: colors.ink,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  _ModeSwitch(mode: _mode, onChanged: _setMode),
                ],
              ),
            ),
            _PeriodBar(
              label: _periodLabel,
              mode: _mode,
              onPrevious: () => _shiftPeriod(forward: false),
              onNext: () => _shiftPeriod(forward: true),
              onPickMonth: _mode == _PersonCalendarMode.month
                  ? () => unawaited(_pickMonth())
                  : null,
              onToday:
                  CalendarDateMath.isSameDay(_selectedDay, _controller.today)
                  ? null
                  : _goToday,
            ),
            Divider(height: AppStroke.hair, color: colors.hairline),
            Expanded(
              child: LayoutBuilder(
                builder: (BuildContext context, BoxConstraints constraints) {
                  _swipeExtent = constraints.maxWidth > 0
                      ? constraints.maxWidth
                      : 1;
                  return GestureDetector(
                    key: const Key('person-calendar-swipe'),
                    behavior: HitTestBehavior.opaque,
                    onHorizontalDragStart: _startSwipe,
                    onHorizontalDragUpdate: _updateSwipe,
                    onHorizontalDragEnd: _endSwipe,
                    onHorizontalDragCancel: _cancelSwipe,
                    child: Stack(
                      children: <Widget>[
                        Positioned.fill(
                          child: ClipRect(
                            child: AnimatedBuilder(
                              animation: _swipeSettle,
                              builder: (BuildContext context, Widget? child) =>
                                  Transform.translate(
                                    key: const Key(
                                      'person-calendar-swipe-offset',
                                    ),
                                    offset: Offset(_visualSwipeOffset, 0),
                                    child: child,
                                  ),
                              child: _phase == _PersonPhase.loading
                                  ? const AsyncRegion(
                                      phase: AsyncPhase.loading,
                                      loadingLabel: '正在读取该员工的日志与任务',
                                    )
                                  : _calendarView(context),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _calendarView(BuildContext context) {
    final bool ready =
        _currentWindowReady &&
        (_mode != _PersonCalendarMode.month ||
            (_controller.phase == CalendarPagePhase.ready ||
                _controller.phase == CalendarPagePhase.refreshing ||
                (_refreshError != null && !_currentTaskDenied)));
    switch (_mode) {
      case _PersonCalendarMode.month:
        return CalendarContinuousMonthView(
          key: _continuousMonthKey,
          anchorMonth: _anchorMonth,
          visibleMonth: _anchorMonth,
          today: _controller.today,
          selectedDay: _selectedDay,
          initialFocusDay: _selectedDay,
          weekBands: ready
              ? _controller.continuousWeekBands
              : (DateTime weekStart) => CalendarTaskLayout.monthBandLayout(
                  grid: CalendarMonthGrid(
                    month: CalendarDateMath.startOfMonth(weekStart),
                    days: CalendarDateMath.weekDays(weekStart),
                  ),
                  tasks: const <CalendarTask>[],
                ).weeks.single,
          phase: _controller.phase,
          failure: _controller.failure,
          truncated: _controller.rangeTruncated,
          onOpenWeek: null,
          onVisibleMonthChanged: _onContinuousMonth,
          onVisibleRangeChanged: _onContinuousRange,
          onSelectDay: _selectMonthDay,
          onOpenTask: _openTaskDetail,
          onOpenDayTasks: (DateTime day) => unawaited(_showDayTasks(day)),
          onRetry: () => unawaited(_loadWindow()),
          dayDecorator: _dayDecorator(context),
          holidayMarkFor: widget.holidayCalendarStore?.markFor,
          hasJournalDay: ready ? _hasJournal : null,
          onOpenJournalDay: ready && _hasJournalAction ? _openJournalDay : null,
          compact: true,
        );
      case _PersonCalendarMode.week:
        return CalendarWeekView(
          weekStart: _controller.weekStart,
          today: _controller.today,
          selectedDay: _selectedDay,
          layout: CalendarWeekTimeLayout.compute(
            weekStart: _controller.weekStart,
            tasks: ready ? _controller.rangeTasks : const <CalendarTask>[],
            minVisibleMinutes: CalendarMetrics.weekMinBlockMinutes(context),
          ),
          phase: ready ? _controller.phase : CalendarPagePhase.loading,
          failure: ready ? _controller.failure : null,
          truncated: ready && _controller.rangeTruncated,
          onRetry: () => unawaited(_controller.retry()),
          onOpenDay: _openDayFromCalendar,
          onOpenTask: _openTaskDetail,
          onOpenDayTasks: (DateTime day) => unawaited(_showDayTasks(day)),
          dayDecorator: _weekDayDecorator(context),
          hasJournalDay: ready ? _hasJournal : null,
          onOpenJournalDay: ready && _hasJournalAction ? _openJournalDay : null,
          initialScrollMinute: 9 * 60,
        );
      case _PersonCalendarMode.day:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _DayJournalHeader(
              day: _selectedDay,
              summary: ready ? _summaryFor(_selectedDay) : null,
              loading: !ready,
              isToday: CalendarDateMath.isSameDay(
                _selectedDay,
                _controller.today,
              ),
              onOpen: ready && _hasJournalAction ? _openJournal : null,
            ),
            Expanded(
              child: PageStorage(
                bucket: PageStorageBucket(),
                child: CalendarDayView(
                  key: ValueKey<String>(
                    'person-day-${AppDate.dayShort(_selectedDay)}',
                  ),
                  compact: true,
                  tasks: ready ? _controller.dayTasks : const <CalendarTask>[],
                  hasMore: ready && _controller.dayHasMore,
                  isLoadingMore: ready && _controller.isLoadingMoreDay,
                  failure: ready ? _controller.dayFailure : null,
                  phase: ready
                      ? _controller.dayPhase
                      : CalendarPagePhase.loading,
                  isEmpty: ready && _controller.dayIsEmpty,
                  onOpenTask: _openTaskDetail,
                  onRetry: () => unawaited(_controller.retryDay()),
                  onLoadMore: () => unawaited(_controller.loadMoreDay()),
                ),
              ),
            ),
          ],
        );
    }
  }
}

class _ModeSwitch extends StatelessWidget {
  const _ModeSwitch({required this.mode, required this.onChanged});

  final _PersonCalendarMode mode;
  final ValueChanged<_PersonCalendarMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    Widget item(_PersonCalendarMode value, String label, String keyName) {
      final bool selected = mode == value;
      return Semantics(
        button: true,
        selected: selected,
        label: '切换到$label视图',
        child: InkWell(
          key: ValueKey<String>(keyName),
          borderRadius: AppRadius.fieldBorder,
          onTap: () => onChanged(value),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: selected ? colors.butter : null,
              borderRadius: AppRadius.fieldBorder,
            ),
            child: Text(
              label,
              style: text.dense.copyWith(
                color: selected ? colors.ink : colors.inkMuted,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadius.fieldBorder,
        border: Border.all(color: colors.hairline, width: AppStroke.hair),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          item(_PersonCalendarMode.month, '月', 'person-calendar-mode-month'),
          item(_PersonCalendarMode.week, '周', 'person-calendar-mode-week'),
          item(_PersonCalendarMode.day, '日', 'person-calendar-mode-day'),
        ],
      ),
    );
  }
}

class _PeriodBar extends StatelessWidget {
  const _PeriodBar({
    required this.label,
    required this.mode,
    required this.onPrevious,
    required this.onNext,
    required this.onPickMonth,
    required this.onToday,
  });

  final String label;
  final _PersonCalendarMode mode;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback? onPickMonth;
  final VoidCallback? onToday;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    final Widget title = onPickMonth == null
        ? Text(
            label,
            key: const Key('person-calendar-period-label'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: text.body.copyWith(
              color: colors.ink,
              fontWeight: FontWeight.w600,
            ),
          )
        : InkWell(
            key: CalendarKeys.monthTitle,
            borderRadius: AppRadius.fieldBorder,
            onTap: onPickMonth,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Flexible(
                    child: Text(
                      label,
                      key: const Key('person-calendar-period-label'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.body.copyWith(
                        color: colors.ink,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 2),
                  CheerfulMaterialIcon(
                    Icons.keyboard_arrow_down,
                    size: 18,
                    color: colors.inkMuted,
                  ),
                ],
              ),
            ),
          );

    Widget control(
      String keyName,
      IconData icon,
      String semanticLabel,
      String visibleLabel,
      VoidCallback? onPressed,
    ) => IconButton(
      key: ValueKey<String>(keyName),
      icon: CheerfulMaterialIcon(icon, size: 20),
      tooltip: semanticLabel,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints.tightFor(width: 34, height: 34),
      onPressed: onPressed,
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 2, 6, 2),
      child: Row(
        children: <Widget>[
          Expanded(child: title),
          if (onToday != null)
            control(
              'calendar-back-to-current-month',
              Icons.today_outlined,
              '回到今天',
              '今天',
              onToday,
            ),
          control(
            'calendar-previous-month',
            Icons.chevron_left,
            mode == _PersonCalendarMode.month ? '上一个月' : '上一段',
            mode == _PersonCalendarMode.month ? '上月' : '上段',
            onPrevious,
          ),
          control(
            'calendar-next-month',
            Icons.chevron_right,
            mode == _PersonCalendarMode.month ? '下一个月' : '下一段',
            mode == _PersonCalendarMode.month ? '下月' : '下段',
            onNext,
          ),
        ],
      ),
    );
  }
}

class _RefreshErrorBanner extends StatelessWidget {
  const _RefreshErrorBanner({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    return Container(
      key: const Key('person-calendar-refresh-error'),
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadius.fieldBorder,
        border: Border.all(color: colors.hairline, width: AppStroke.hair),
      ),
      child: Row(
        children: <Widget>[
          CheerfulMaterialIcon(
            Icons.error_outline,
            size: 18,
            color: colors.danger,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: text.dense.copyWith(color: colors.ink),
            ),
          ),
          TextButton(
            key: const Key('person-calendar-refresh-retry'),
            onPressed: onRetry,
            child: const Text('重试'),
          ),
        ],
      ),
    );
  }
}

class _DayJournalHeader extends StatelessWidget {
  const _DayJournalHeader({
    required this.day,
    required this.summary,
    required this.loading,
    required this.isToday,
    required this.onOpen,
  });

  final DateTime day;
  final JournalSummary? summary;
  final bool loading;
  final bool isToday;
  final Future<void> Function(String journalId)? onOpen;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    final JournalSummary? row = summary;
    final String preview = loading
        ? '正在读取当天任务与日志'
        : (row?.preview?.trim().isNotEmpty ?? false)
        ? row!.preview!.trim()
        : '已保存日志';
    return Container(
      key: const Key('person-calendar-day-journal'),
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(
          bottom: BorderSide(color: colors.hairline, width: AppStroke.hair),
        ),
      ),
      child: Row(
        children: <Widget>[
          JournalDayMarker(
            key: const Key('person-calendar-day-view-marker'),
            day: day,
            hasJournal: !loading && row != null,
            isToday: isToday,
            inMonth: true,
            diameter: CalendarMetrics.monthDateRowHeight(context),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  loading
                      ? '${AppDate.day(day)} · 读取中'
                      : '${AppDate.day(day)} · ${row == null ? '未记录' : '已记录'}',
                  key: const Key('person-calendar-day-journal-status'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.body.copyWith(
                    color: colors.ink,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  loading
                      ? preview
                      : row == null
                      ? '当天暂无已保存的日志'
                      : preview,
                  key: const Key('person-calendar-day-journal-preview'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: text.dense.copyWith(color: colors.inkMuted),
                ),
              ],
            ),
          ),
          if (!loading && row != null && onOpen != null)
            TextButton(
              key: const Key('person-calendar-day-journal-open'),
              onPressed: () => onOpen!(row.id),
              child: const Text('查看全文'),
            ),
        ],
      ),
    );
  }
}

class _MonthJournalSection extends StatelessWidget {
  const _MonthJournalSection({
    required this.month,
    required this.rows,
    required this.loading,
    required this.onOpen,
  });

  final DateTime month;
  final List<JournalSummary> rows;
  final bool loading;
  final Future<void> Function(String journalId) onOpen;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    return Column(
      key: const Key('person-calendar-journal-list'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                '${month.year}年${month.month}月 · 日志',
                style: text.section.copyWith(color: colors.ink),
              ),
            ),
            Text(
              loading
                  ? '读取中'
                  : '${rows.map((JournalSummary row) => row.businessDate.year * 10000 + row.businessDate.month * 100 + row.businessDate.day).toSet().length} 天',
              style: text.dense.copyWith(color: colors.inkMuted),
            ),
          ],
        ),
        const SizedBox(height: 4),
        if (loading)
          Padding(
            key: const Key('person-calendar-journal-loading'),
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: colors.inkMuted,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '正在读取本月日志',
                  style: text.dense.copyWith(color: colors.inkMuted),
                ),
              ],
            ),
          )
        else if (rows.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(
              '本月暂无已保存日志',
              textAlign: TextAlign.center,
              style: text.dense.copyWith(color: colors.inkMuted),
            ),
          )
        else
          for (final JournalSummary row in rows)
            InkWell(
              key: ValueKey<String>('person-calendar-journal-row-${row.id}'),
              onTap: () => onOpen(row.id),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    SizedBox(
                      width: 58,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            '${row.businessDate.month.toString().padLeft(2, '0')}.'
                            '${row.businessDate.day.toString().padLeft(2, '0')}',
                            style: text.body.copyWith(
                              color: colors.ink,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            AppDate.weekdayLabel(row.businessDate.weekday),
                            style: text.dense.copyWith(color: colors.inkMuted),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        (row.preview?.trim().isNotEmpty ?? false)
                            ? row.preview!.trim()
                            : '已保存日志',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: text.body.copyWith(color: colors.ink),
                      ),
                    ),
                    const SizedBox(width: 4),
                    CheerfulMaterialIcon(
                      Icons.chevron_right,
                      size: 18,
                      color: colors.inkMuted,
                    ),
                  ],
                ),
              ),
            ),
        Divider(height: AppStroke.hair, color: colors.hairline),
      ],
    );
  }
}

/// 单张横向资料/完成率卡：左侧电话/邮箱，右侧锚点月完成率。
///
/// 390×844/1.0 基线内容宽 358、高 112；360 宽 1.3 字号可自然增高，不裁字。
/// 卡内不重复姓名，也不呈现四格拼卡。
class PersonContactCompletionCard extends StatelessWidget {
  const PersonContactCompletionCard({
    super.key,
    required this.overview,
    required this.month,
    this.completionLoading = false,
  });

  final PersonCalendarOverview? overview;
  final DateTime month;

  /// 当前锚点月的完成率尚未完成时，在完成率位置局部加载；
  /// 左侧联系方式仍来自同一人员的最近一次已授权概览。
  final bool completionLoading;

  String _value(String? value) {
    final String text = value?.trim() ?? '';
    return text.isEmpty ? '—' : text;
  }

  String get _monthLabel => '${month.year}年${month.month}月';

  String get _completionLabel => '$_monthLabel · 完成率';

  String get _completionValue {
    final int? percent = overview?.completionPercent;
    return percent == null ? '暂无可统计任务' : '$percent%';
  }

  String get _count {
    if (completionLoading) return '—';
    final PersonCalendarOverview? data = overview;
    if (data == null) return '—';
    return '${data.completed}/${data.executable}';
  }

  double get _progress {
    if (completionLoading) return 0;
    final int? percent = overview?.completionPercent;
    return percent == null ? 0 : (percent / 100).clamp(0, 1).toDouble();
  }

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    final String? phone = overview?.phone;
    final String? email = overview?.email;

    Widget contactRow(
      String label,
      String value,
      Key valueKey, {
      required double valueSize,
      bool email = false,
    }) {
      final Widget valueWidget = Text(
        value,
        key: valueKey,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: text.body.copyWith(
          color: colors.ink,
          fontSize: valueSize,
          height: 1.1,
        ),
      );
      return Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          SizedBox(
            width: 32,
            child: Text(
              label,
              maxLines: 1,
              style: text.dense.copyWith(
                color: colors.inkMuted,
                fontSize: 10,
                height: 1.1,
              ),
            ),
          ),
          Expanded(
            child: email && value != '—'
                ? Tooltip(
                    message: value,
                    child: Semantics(
                      label: value,
                      excludeSemantics: true,
                      child: valueWidget,
                    ),
                  )
                : valueWidget,
          ),
        ],
      );
    }

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 358, minHeight: 112),
      child: PaperCard(
        key: const Key('person-contact-completion-card'),
        padding: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text(
                      '联系方式',
                      key: const Key('person-contact-title'),
                      maxLines: 1,
                      style: text.dense.copyWith(
                        color: colors.inkMuted,
                        fontSize: 10,
                        height: 1.1,
                      ),
                    ),
                    const SizedBox(height: 4),
                    contactRow(
                      '电话',
                      _value(phone),
                      const Key('person-contact-phone'),
                      valueSize: 14,
                    ),
                    const SizedBox(height: 4),
                    contactRow(
                      '邮箱',
                      _value(email),
                      const Key('person-contact-email'),
                      valueSize: 12,
                      email: true,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Container(width: 1, height: 64, color: colors.hairline),
              const SizedBox(width: 10),
              SizedBox(
                width: 100,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      _completionLabel,
                      key: const Key('person-contact-month'),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: text.dense.copyWith(
                        color: colors.inkMuted,
                        fontSize: 10,
                        height: 1.15,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      completionLoading ? '正在读取' : _completionValue,
                      key: completionLoading
                          ? const Key('person-contact-completion-loading')
                          : const Key('person-contact-rate'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.section.copyWith(
                        color: completionLoading ? colors.inkMuted : colors.ink,
                        fontWeight: FontWeight.w700,
                        height: 1,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _count,
                      key: const Key('person-contact-count'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.dense.copyWith(
                        color: colors.inkMuted,
                        fontSize: 10,
                        height: 1,
                      ),
                    ),
                    const SizedBox(height: 5),
                    SizedBox(
                      width: 80,
                      height: 4,
                      child: LinearProgressIndicator(
                        key: const Key('person-contact-progress'),
                        value: _progress,
                        minHeight: 4,
                        backgroundColor: colors.hairline,
                        color: colors.ink,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
