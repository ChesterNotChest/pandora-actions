import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:pandora_actions/core/auth/auth_session_controller.dart';
import 'package:pandora_actions/core/auth/session_gate.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/time/business_time.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/shared/people_lookup/people_lookup_repository.dart';

import '../../navigation/field_page_dependencies.dart';
import '../../navigation/field_page_visibility.dart';
import '../../navigation/session_bound_route.dart';
import '../../pages/field_task_detail_page.dart';
import '../annotations/annotation_repository.dart';
import '../calendar/calendar_clock.dart';
import '../calendar/calendar_controller.dart';
import '../calendar/calendar_metrics.dart';
import '../calendar/calendar_models.dart';
import '../calendar/calendar_month_picker.dart';
import '../calendar/calendar_month_view.dart';
import '../calendar/calendar_repository.dart';
import '../journal/domain/journal_entry.dart';
import '../journal/domain/journal_failure.dart';
import '../journal/domain/journal_repository.dart';
import '../journal/ui/journal_day_marker.dart';
import '../journal/ui/journal_read_page.dart';
import 'person_calendar_overview.dart';

enum _PersonPhase { loading, ready, failed, denied }

/// 目标员工视图：根覆盖层上的**月历 + 2×2 信息区**。
///
/// 不支持周/日视图或层级切换；任务条直接进既有详情，`+n` 打开当日简单
/// 任务列表。日志 marker 与日志首页共用 [JournalDayMarker]；2×2 只展示
/// 姓名/电话/邮箱与所选月完成率，不读身份证号/生日/MBTI。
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
      personId: personId,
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
      dependencies: dependencies,
    );
  }
}

class _PersonCalendarView extends StatefulWidget {
  const _PersonCalendarView({
    required this.personId,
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
  });

  final String personId;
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

  @override
  State<_PersonCalendarView> createState() => _PersonCalendarViewState();
}

class _PersonCalendarViewState extends State<_PersonCalendarView> {
  late final CalendarController _controller = CalendarController(
    repository: widget.calendarRepository,
    clock: widget.clock,
  );

  _PersonPhase _phase = _PersonPhase.loading;
  String? _error;
  PersonCalendarOverview? _overview;
  Map<DateTime, String> _journalIds = const <DateTime, String>{};
  int _generation = 0;
  String? _loadingKey;
  bool _visible = true;
  bool _sessionClosed = false;
  AuthSessionController? _observedSession;
  String? _observedUserId;
  bool _started = false;

  String get _key =>
      '${_controller.visibleMonth.year}-${_controller.visibleMonth.month}';

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onControllerChanged);
    _observeSession();
    scheduleMicrotask(() => _load());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _visible = FieldPageVisibilityScope.isPageVisible(context);
    if (_visible && !_started) {
      _started = true;
      scheduleMicrotask(() => _load());
    } else if (_visible && _phase != _PersonPhase.ready) {
      scheduleMicrotask(() => _load());
    }
  }

  @override
  void dispose() {
    _generation++;
    _observedSession?.removeListener(_onSessionControllerChanged);
    _controller.removeListener(_onControllerChanged);
    _controller.dispose();
    super.dispose();
  }

  void _onControllerChanged() {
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
    _closeForSession();
  }

  void _closeForSession() {
    if (_sessionClosed) return;
    _sessionClosed = true;
    _generation++;
    setState(() {
      _overview = null;
      _journalIds = const <DateTime, String>{};
      _phase = _PersonPhase.denied;
      _error = '会话已变化，请重新进入员工视图。';
    });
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

  Future<void> _load({bool forceTasks = false}) async {
    if (!mounted || _sessionClosed || !_visible) return;
    final PersonCalendarOverviewRepository? overviewRepository =
        widget.overviewRepository;
    final JournalMonthForPersonRepository? journalRepository =
        widget.journalMonthRepository;
    final DateTime month = _controller.visibleMonth;
    final String key = _key;
    if (!forceTasks && _loadingKey == key && _phase == _PersonPhase.loading) {
      return;
    }
    final int generation = ++_generation;
    _loadingKey = key;
    setState(() {
      _phase = _PersonPhase.loading;
      _overview = null;
      _journalIds = const <DateTime, String>{};
      _error = null;
    });

    Object? taskThrown;
    Object? journalThrown;
    Object? overviewThrown;
    List<JournalSummary>? journals;
    PersonCalendarOverview? overview;

    final Future<void> taskFuture = () async {
      try {
        await (forceTasks ? _controller.refresh() : _controller.ensureLoaded());
      } catch (error) {
        taskThrown = error;
      }
    }();
    final Future<void> journalFuture = () async {
      if (journalRepository == null) {
        journalThrown = const JournalFailure(
          JournalFailureKind.backendUnavailable,
          '目标日志月历读取未接入。',
        );
        return;
      }
      try {
        journals = await journalRepository.loadJournalMonthForPerson(
          month,
          widget.personId,
        );
      } catch (error) {
        journalThrown = error;
      }
    }();
    final Future<void> overviewFuture = () async {
      if (overviewRepository == null) {
        overviewThrown = StateError('目标月概览读取未接入。');
        return;
      }
      try {
        overview = await overviewRepository.loadOverview(
          widget.personId,
          month,
        );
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
        key != _key ||
        _sessionClosed) {
      return;
    }
    _loadingKey = null;

    final CalendarFailure? taskFailure = _controller.failure;
    final bool taskDenied =
        taskFailure?.kind == CalendarFailureKind.denied ||
        _controller.phase == CalendarPagePhase.denied;
    final bool taskFailed =
        _controller.phase == CalendarPagePhase.failed && !taskDenied;
    final bool journalDenied = _isJournalDenied(journalThrown);
    final CalendarFailure? overviewFailure = overviewThrown is CalendarFailure
        ? overviewThrown as CalendarFailure
        : null;
    final bool overviewDenied =
        overviewFailure?.kind == CalendarFailureKind.denied;
    if (taskDenied || journalDenied || overviewDenied) {
      setState(() {
        _phase = _PersonPhase.denied;
        _overview = null;
        _journalIds = const <DateTime, String>{};
        _error = '没有查看该员工日志、任务或完成率的权限。';
      });
      return;
    }
    if (taskThrown != null ||
        taskFailure != null ||
        taskFailed ||
        journalThrown != null ||
        overviewThrown != null ||
        journals == null ||
        overview == null) {
      setState(() {
        _phase = _PersonPhase.failed;
        _overview = null;
        _journalIds = const <DateTime, String>{};
        _error = _failureMessage(
          taskFailure: taskFailure,
          taskThrown: taskThrown,
          journalThrown: journalThrown,
          overviewThrown: overviewThrown,
        );
      });
      return;
    }
    setState(() {
      _phase = _PersonPhase.ready;
      _error = null;
      _overview = overview;
      _journalIds = <DateTime, String>{
        for (final JournalSummary row in journals!)
          DateTime.utc(
            row.businessDate.year,
            row.businessDate.month,
            row.businessDate.day,
          ): row.id,
      };
    });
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
    if (taskThrown != null) return '目标月任务读取失败，请重试。';
    return '员工视图读取失败，请重试。';
  }

  void _changeMonth(int offset) {
    _controller.showMonth(
      DateTime.utc(
        _controller.visibleMonth.year,
        _controller.visibleMonth.month + offset,
      ),
    );
    unawaited(_load());
  }

  void _backToCurrentMonth() {
    _controller.backToCurrentMonth();
    unawaited(_load());
  }

  Future<void> _pickMonth() async {
    final DateTime? selected = await CalendarMonthPickerDialog.show(
      context,
      initialMonth: _controller.visibleMonth,
      today: _controller.today,
    );
    if (!mounted || selected == null) return;
    _controller.applyMonthSelection(selected.year, selected.month);
    await _load();
  }

  void _openJournalDay(DateTime day) {
    final String? id = _journalIds[DateTime.utc(day.year, day.month, day.day)];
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
    final session = widget.sessionController;
    await Navigator.of(context, rootNavigator: true).push<void>(
      MaterialPageRoute(
        builder: (routeContext) {
          final page = JournalReadPage(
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
    final session = widget.sessionController;
    await Navigator.of(context, rootNavigator: true).push<void>(
      MaterialPageRoute(
        builder: (routeContext) {
          final page = FieldTaskDetailPage(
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
    final List<CalendarTask> tasks = _controller.rangeTasks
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
                    ListTile(
                      key: ValueKey('person-calendar-day-task-${task.id}'),
                      leading: CircleAvatar(
                        backgroundColor: CalendarTaskTint.fill(
                          sheetContext,
                          task,
                        ),
                        radius: 8,
                      ),
                      title: Text(task.title, maxLines: 2),
                      subtitle: Text(task.statusLabel),
                      trailing: const PaperIcon(PaperGlyph.chevronRight),
                      onTap: () {
                        Navigator.of(sheetContext).pop();
                        _openTaskDetail(task.id);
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
        hasJournal: _journalIds.containsKey(
          DateTime.utc(day.year, day.month, day.day),
        ),
        isToday: isToday,
        inMonth: inMonth,
        diameter: CalendarMetrics.monthDateRowHeight(context),
      );

  bool get _hasJournalAction =>
      widget.onOpenJournal != null || widget.journalRepository != null;

  @override
  Widget build(BuildContext context) {
    return FieldPageFrame(
      key: const Key('person-calendar-frame'),
      header: PageHeader(
        key: const Key('person-calendar-header'),
        contextWidget: CalendarMonthHeader(
          month: _controller.visibleMonth,
          showsBackToCurrentMonth: _controller.showsBackToCurrentMonth,
          onPickMonth: () => unawaited(_pickMonth()),
          onPreviousMonth: () => _changeMonth(-1),
          onNextMonth: () => _changeMonth(1),
          onBackToCurrentMonth: _backToCurrentMonth,
        ),
        showBack: true,
        onBack: widget.onBack ?? () => Navigator.of(context).maybePop(),
        automaticallyImplyLeading: false,
      ),
      isVisible: _visible,
      onRefresh: () => _load(forceTasks: true),
      child: _phase == _PersonPhase.ready
          ? _readyBody(context)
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
                  : () => unawaited(_load(forceTasks: true)),
            ),
    );
  }

  Widget _readyBody(BuildContext context) {
    final CalendarController controller = _controller;
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double minMonthHeight =
            CalendarMetrics.monthWeekHeight(context) *
            controller.monthGrid.weekCount;
        final double available = math.max(
          0,
          constraints.maxHeight - AppSpace.fieldPage * 2,
        );
        final double monthHeight = math.max(minMonthHeight, available * 0.68);
        return SingleChildScrollView(
          key: const PageStorageKey<String>('person-calendar-scroll'),
          padding: const EdgeInsets.fromLTRB(
            AppSpace.fieldPage,
            AppSpace.xs,
            AppSpace.fieldPage,
            AppSpace.xs,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              SizedBox(
                height: monthHeight,
                child: CalendarMonthView(
                  month: controller.visibleMonth,
                  today: controller.today,
                  selectedDay: controller.today,
                  grid: controller.monthGrid,
                  bands: controller.monthBands,
                  phase: controller.phase,
                  failure: controller.failure,
                  truncated: controller.rangeTruncated,
                  onOpenTask: _openTaskDetail,
                  onOpenDayTasks: (DateTime day) =>
                      unawaited(_showDayTasks(day)),
                  onRetry: () => unawaited(_load(forceTasks: true)),
                  dayDecorator: _dayDecorator(context),
                  hasJournalDay: (DateTime day) => _journalIds.containsKey(
                    DateTime.utc(day.year, day.month, day.day),
                  ),
                  onOpenJournalDay: _hasJournalAction ? _openJournalDay : null,
                ),
              ),
              const SizedBox(height: AppSpace.xs),
              PersonOverviewGrid(overview: _overview),
            ],
          ),
        );
      },
    );
  }
}

/// 月历下方固定 2×2：姓名、电话、邮箱、所选月完成率。
class PersonOverviewGrid extends StatelessWidget {
  const PersonOverviewGrid({super.key, required this.overview});

  final PersonCalendarOverview? overview;

  String _value(String? value) {
    final String text = value?.trim() ?? '';
    return text.isEmpty ? '—' : text;
  }

  String get _completion {
    final int? percent = overview?.completionPercent;
    return percent == null ? '暂无可统计任务' : '$percent%';
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      key: const Key('person-overview-grid'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: _OverviewItem(
                key: const Key('person-overview-name'),
                label: '姓名',
                value: _value(overview?.name),
              ),
            ),
            const SizedBox(width: AppSpace.xs),
            Expanded(
              child: _OverviewItem(
                key: const Key('person-overview-phone'),
                label: '电话',
                value: _value(overview?.phone),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpace.xs),
        Row(
          children: <Widget>[
            Expanded(
              child: _OverviewItem(
                key: const Key('person-overview-email'),
                label: '邮箱',
                value: _value(overview?.email),
              ),
            ),
            const SizedBox(width: AppSpace.xs),
            Expanded(
              child: _OverviewItem(
                key: const Key('person-overview-completion'),
                label: '完成率',
                value: _completion,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _OverviewItem extends StatelessWidget {
  const _OverviewItem({super.key, required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    return PaperCard(
      padding: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(label, style: text.dense.copyWith(color: colors.inkMuted)),
            const SizedBox(height: 2),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: text.body.copyWith(color: colors.ink),
            ),
          ],
        ),
      ),
    );
  }
}
