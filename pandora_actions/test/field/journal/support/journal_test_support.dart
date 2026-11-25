import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/task_status.dart';
import 'package:pandora_actions/field/features/annotations/annotation_repository.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_day.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_draft.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_entry.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_failure.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_page.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_repository.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_subordinate.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_task_ref.dart';
import 'package:pandora_actions/field/features/journal/journal_navigator.dart';

/// 测试固定的瞬时时刻：`2026-09-01T01:00Z` = 东八区 `2026-09-01 09:00` → 业务日 2026-09-01。
final DateTime journalTestInstant = DateTime.utc(2026, 9, 1, 1);

/// 与 [journalTestInstant] 对应的东八区业务日。
final DateTime journalTestBusinessDate = DateTime.utc(2026, 9, 1);

/// 与 [journalTestBusinessDate] 对应的统一日粒度文案（`AppDate.day`）。
const String journalTestBusinessDateLabel = '2026.09.01 周二';

/// 东八区业务日的次日（跨日用例）。
final DateTime journalNextBusinessDate = DateTime.utc(2026, 9, 2);

/// 测试时钟：固定时刻，跨日用例可改。
class TestJournalClock implements JournalClock {
  TestJournalClock(this.instant);

  DateTime instant;

  @override
  DateTime now() => instant;
}

/// 测试夹具：正常用 [body]；[worked]/[plan] 仅用于构造旧 v1 两段内容，
/// 由测试自动合并成单一正文，便于保留旧编码兼容用例。
JournalEntry sampleEntry({
  String id = 'jrn-1',
  DateTime? businessDate,
  DateTime? createdAt,
  String? body,
  String? worked,
  String? plan,
  List<JournalTaskRef> references = const <JournalTaskRef>[],
  JournalReportState reportState = JournalReportState.notRequested,
  String? reportMessage,
  bool isOwn = false,
}) {
  final String resolvedBody = body ?? _legacyTestBody(worked, plan);
  return JournalEntry(
    id: id,
    businessDate: businessDate ?? journalTestBusinessDate,
    createdAt:
        createdAt ??
        DateTime.utc(
          (businessDate ?? journalTestBusinessDate).year,
          (businessDate ?? journalTestBusinessDate).month,
          (businessDate ?? journalTestBusinessDate).day,
        ).subtract(const Duration(hours: 8)),
    body: resolvedBody,
    references: references,
    reportState: reportState,
    reportMessage: reportMessage,
    isOwn: isOwn,
  );
}

String _legacyTestBody(String? worked, String? plan) {
  if (worked == null && plan == null) return '完成日志页联调';
  final String workedText = worked ?? '';
  final String planText = plan ?? '';
  if (workedText.isEmpty) return planText;
  if (planText.isEmpty) return workedText;
  return '$workedText\n\n$planText';
}

JournalTaskRef sampleTask(
  String id, {
  String? title,
  TaskStatus? status,
  String? unknownStatusLabel,
  DateTime? startDate,
  DateTime? endDate,
}) {
  return JournalTaskRef(
    taskId: id,
    title: title ?? '任务 $id',
    status: status,
    unknownStatusLabel: unknownStatusLabel,
    startDate: startDate,
    endDate: endDate,
  );
}

JournalSummary sampleSummary(
  String id,
  DateTime businessDate, {
  String? preview,
}) {
  return JournalSummary(id: id, businessDate: businessDate, preview: preview);
}

/// 生成按日期倒序的假历史摘要（测试替身数据，只存在于测试里）。
List<JournalSummary> sampleHistory({
  int count = 3,
  DateTime? latest,
  String idPrefix = 'jrn-h',
}) {
  final DateTime start = latest ?? journalTestBusinessDate;
  return List<JournalSummary>.generate(
    count,
    (int index) => JournalSummary(
      id: '$idPrefix$index',
      businessDate: start.subtract(Duration(days: index)),
      preview: '第 $index 条历史摘要',
    ),
  );
}

/// 下级日志测试数据：默认三条，姓名与职位各异，日期逐日递减。
List<SubordinateJournalSummary> journalTestSubordinates({
  int count = 3,
  DateTime? latest,
  String idPrefix = 'jrn-s',
}) {
  const List<String> names = <String>['张三', '李四', '王五'];
  const List<String> positions = <String>['员工', '员工', '团队长'];
  final DateTime start = latest ?? journalTestBusinessDate;
  return List<SubordinateJournalSummary>.generate(
    count,
    (int index) => SubordinateJournalSummary(
      id: '$idPrefix$index',
      businessDate: start.subtract(Duration(days: index)),
      creatorName: names[index % names.length],
      positionName: positions[index % positions.length],
      preview: '第 $index 条下级日志摘要',
    ),
  );
}

/// 日志 repository 的测试替身（**只在测试中使用**，不是生产回退）。
///
/// 默认按真实语义工作：每人每天一条（同一天保存更新同一条，不新建），
/// 历史分页按 offset/limit 切片并由数据长度给出 `hasMore`。
class FakeJournalRepository
    implements
        JournalRepository,
        JournalMonthRepository,
        JournalDateRepository,
        JournalRewriteRepository {
  FakeJournalRepository({
    JournalEntry? todayEntry,
    List<JournalEntry>? entries,
    List<JournalSummary>? history,
    List<JournalTaskRef>? tasks,
    List<SubordinateJournalSummary>? subordinates,
    this.businessDate,
    this.todayFailure,
    this.historyFailure,
    this.subordinateFailure,
    this.tasksFailure,
    this.saveFailure,
    this.readFailure,
    this.reportStateAfterSave = JournalReportState.notRequested,
    this.reportMessageAfterSave,
    this.saveDelay = Duration.zero,
    this.loadDelay = Duration.zero,
    this.readDelay = Duration.zero,
    this.historyDelay = Duration.zero,
    this.subordinateDelay = Duration.zero,
    this.saveGate,
  }) : _today = todayEntry,
       _history = history ?? <JournalSummary>[],
       _subordinates = subordinates ?? <SubordinateJournalSummary>[],
       _tasks = tasks ?? <JournalTaskRef>[] {
    if (todayEntry != null) {
      _byId[todayEntry.id] = todayEntry;
    }
    for (final JournalEntry entry in entries ?? const <JournalEntry>[]) {
      _byId[entry.id] = entry;
    }
  }

  JournalEntry? _today;
  final List<JournalSummary> _history;
  final List<SubordinateJournalSummary> _subordinates;
  final List<JournalTaskRef> _tasks;
  final Map<String, JournalEntry> _byId = <String, JournalEntry>{};

  /// 新建日志时使用的业务日期。
  DateTime? businessDate;

  /// 非空时 `loadTodayJournal` / `loadJournal` 等按类别抛出。
  JournalFailure? todayFailure;
  JournalFailure? historyFailure;
  JournalFailure? subordinateFailure;
  JournalFailure? tasksFailure;
  JournalFailure? saveFailure;
  JournalFailure? readFailure;

  /// 保存成功后返回的报告状态（用于「报告失败不回滚」用例）。
  JournalReportState reportStateAfterSave;
  String? reportMessageAfterSave;

  /// 用例可指定首次保存的时刻；更新始终沿用已有记录的创建时刻。
  DateTime? createdAtAfterSave;
  DateTime Function() now = () => journalTestInstant;

  Duration saveDelay;
  Duration loadDelay;
  Duration readDelay;
  Duration historyDelay;
  Duration subordinateDelay;

  /// 非空时保存请求先等待该 Completer，用于测试“保存过程中继续编辑”。
  Completer<void>? saveGate;

  int todayLoadCount = 0;
  int saveCount = 0;
  int historyCallCount = 0;
  final subordinateFilters =
      <({String? creatorKeyword, DateTime? start, DateTime? end})>[];
  int subordinateCallCount = 0;
  int readCount = 0;
  int taskCallCount = 0;
  final List<int> historyOffsets = <int>[];
  final List<int> subordinateOffsets = <int>[];
  final List<int> taskOffsets = <int>[];
  final List<JournalDraft> savedDrafts = <JournalDraft>[];
  final List<List<int>?> savedInitialTagIds = <List<int>?>[];

  int _sequence = 0;

  /// 当前当天日志（测试可改写，模拟另一台设备或服务端新建当天记录）。
  JournalEntry? get todayEntry => _today;

  set todayEntry(JournalEntry? entry) {
    _today = entry;
    if (entry != null) {
      _byId[entry.id] = entry;
    }
  }

  /// 模拟服务端在保存成功后返回的最新历史摘要（仅测试夹具使用）。
  void addHistorySummary(JournalSummary summary) {
    _history.removeWhere(
      (JournalSummary existing) => existing.id == summary.id,
    );
    _history.insert(0, summary);
  }

  /// 存储里的日志条数（断言「每人每天一条」用）。
  int get storedEntryCount => _byId.length;

  /// 存储里全部的日志。
  List<JournalEntry> get storedEntries => _byId.values.toList(growable: false);

  final monthReads = <DateTime>[];
  Future<List<JournalSummary>> Function(DateTime month)? monthHook;
  @override
  Future<List<JournalSummary>> loadJournalMonth(DateTime month) async {
    monthReads.add(month);
    if (monthHook != null) return monthHook!(month);
    if (historyFailure != null) throw historyFailure!;
    final result = <String, JournalSummary>{
      for (final entry in _history) entry.id: entry,
      for (final entry in _byId.values)
        entry.id: JournalSummary(
          id: entry.id,
          businessDate: entry.businessDate,
          preview: entry.body,
        ),
    };
    return result.values
        .where(
          (entry) =>
              entry.businessDate.year == month.year &&
              entry.businessDate.month == month.month,
        )
        .toList();
  }

  @override
  Future<JournalEntry?> loadJournalForDate(DateTime date) async {
    todayLoadCount++;
    if (todayFailure != null) throw todayFailure!;
    if (loadDelay > Duration.zero) await Future<void>.delayed(loadDelay);
    for (final entry in _byId.values) {
      if (JournalBusinessDay.isSameDay(entry.businessDate, date)) return entry;
    }
    return null;
  }

  @override
  Future<JournalSaveResult> saveJournalForDate(
    DateTime date,
    JournalDraft draft, {
    List<int>? initialTagIds,
  }) {
    businessDate = date;
    return saveTodayJournal(draft, initialTagIds: initialTagIds);
  }

  final List<String> rewrittenIds = [];

  @override
  Future<JournalSaveResult> rewriteJournal(String id, JournalDraft draft) {
    rewrittenIds.add(id);
    final entry = _byId[id];
    if (entry == null) {
      throw const JournalFailure(JournalFailureKind.notFound, '日志不存在');
    }
    _today = entry;
    return saveJournalForDate(entry.businessDate, draft);
  }

  @override
  Future<JournalEntry?> loadTodayJournal() async {
    todayLoadCount++;
    if (loadDelay > Duration.zero) {
      await Future<void>.delayed(loadDelay);
    }
    if (todayFailure != null) throw todayFailure!;
    return _today;
  }

  @override
  Future<JournalEntry> loadJournal(String journalId) async {
    readCount++;
    if (readDelay > Duration.zero) {
      await Future<void>.delayed(readDelay);
    }
    if (readFailure != null) throw readFailure!;
    final JournalEntry? entry = _byId[journalId];
    if (entry == null) {
      throw JournalFailure(
        JournalFailureKind.notFound,
        '按标识读取的日志不存在（$journalId）。',
      );
    }
    return entry;
  }

  @override
  Future<JournalPage<JournalSummary>> listJournalHistory({
    required int offset,
    required int limit,
  }) async {
    historyCallCount++;
    historyOffsets.add(offset);
    if (historyDelay > Duration.zero) {
      await Future<void>.delayed(historyDelay);
    }
    if (historyFailure != null) throw historyFailure!;
    final int end = math.min(offset + limit, _history.length);
    final List<JournalSummary> items = offset >= _history.length
        ? <JournalSummary>[]
        : _history.sublist(offset, end);
    return JournalPage<JournalSummary>(
      items: items,
      hasMore: end < _history.length,
      total: _history.length,
    );
  }

  @override
  Future<JournalPage<SubordinateJournalSummary>> listSubordinateJournals({
    required int offset,
    required int limit,
    String? creatorKeyword,
    DateTime? start,
    DateTime? end,
  }) async {
    subordinateCallCount++;
    subordinateFilters.add((
      creatorKeyword: creatorKeyword,
      start: start,
      end: end,
    ));
    subordinateOffsets.add(offset);
    if (subordinateDelay > Duration.zero) {
      await Future<void>.delayed(subordinateDelay);
    }
    if (subordinateFailure != null) throw subordinateFailure!;
    DateTime day(DateTime value) =>
        DateTime.utc(value.year, value.month, value.day);
    final keyword = creatorKeyword?.trim().toLowerCase() ?? '';
    final filtered = _subordinates
        .where(
          (row) =>
              (keyword.isEmpty ||
                  row.creatorName.toLowerCase().contains(keyword)) &&
              (start == null || !day(row.businessDate).isBefore(day(start))) &&
              (end == null || !day(row.businessDate).isAfter(day(end))),
        )
        .toList();
    final int pageEnd = math.min(offset + limit, filtered.length);
    final List<SubordinateJournalSummary> items = offset >= filtered.length
        ? <SubordinateJournalSummary>[]
        : filtered.sublist(offset, pageEnd);
    return JournalPage<SubordinateJournalSummary>(
      items: items,
      hasMore: pageEnd < filtered.length,
      total: filtered.length,
    );
  }

  @override
  Future<JournalSaveResult> saveTodayJournal(
    JournalDraft draft, {
    List<int>? initialTagIds,
  }) async {
    saveCount++;
    savedInitialTagIds.add(initialTagIds);
    if (saveGate != null) await saveGate!.future;
    if (saveDelay > Duration.zero) {
      await Future<void>.delayed(saveDelay);
    }
    if (saveFailure != null) throw saveFailure!;
    savedDrafts.add(draft);
    final JournalEntry? existing = _today;
    final JournalEntry entry = JournalEntry(
      // 生产 journal id 是正整数字符串；annotation target 需要 int。
      id: existing?.id ?? '${1000 + ++_sequence}',
      businessDate:
          existing?.businessDate ?? businessDate ?? journalTestBusinessDate,
      // 更新沿用首次创建时刻，新建按用例指定的服务端时钟回传。
      createdAt: existing?.createdAt ?? createdAtAfterSave ?? now(),
      // 原文按提交原样落库：测试替身也不 trim、不改写，以免掩盖「原文不 trim」的要求。
      body: draft.body,
      references: List<JournalTaskRef>.unmodifiable(draft.references),
      reportState: reportStateAfterSave,
      reportMessage: reportMessageAfterSave,
    );
    _today = entry;
    _byId[entry.id] = entry;
    return JournalSaveResult(
      entry: entry,
      reportState: reportStateAfterSave,
      reportMessage: reportMessageAfterSave,
    );
  }

  @override
  Future<JournalPage<JournalTaskRef>> listReferenceableTasks({
    required int offset,
    required int limit,
  }) async {
    taskCallCount++;
    taskOffsets.add(offset);
    if (tasksFailure != null) throw tasksFailure!;
    final int end = math.min(offset + limit, _tasks.length);
    final List<JournalTaskRef> items = offset >= _tasks.length
        ? <JournalTaskRef>[]
        : _tasks.sublist(offset, end);
    return JournalPage<JournalTaskRef>(
      items: items,
      hasMore: end < _tasks.length,
      total: _tasks.length,
    );
  }
}

/// 初始标签/只读标签区的测试替身。
///
/// 只提供服务端目录与既有选择；不创建/改名/改色/删除标签定义。
class FakeAnnotationRepository implements AnnotationRepository {
  FakeAnnotationRepository({
    List<TagLabel>? catalog,
    bool editable = true,
    List<TagLabel>? selected,
  }) : catalog =
           catalog ??
           <TagLabel>[
             const TagLabel(1, '研发', '#AABBCC'),
             const TagLabel(2, '运营', '#CCBBAA'),
           ],
       canEdit = editable,
       selectedTags = selected ?? <TagLabel>[];

  final List<TagLabel> catalog;
  final List<TagLabel> selectedTags;
  bool canEdit;
  int tagPageCalls = 0;

  @override
  Future<AnnotationPage<TagLabel>> tags(int page) async {
    tagPageCalls++;
    return AnnotationPage<TagLabel>(
      page == 0 ? catalog : const <TagLabel>[],
      true,
    );
  }

  @override
  Future<List<TagLabel>> selected(AnnotationTarget type, int id) async =>
      selectedTags;

  @override
  Future<bool> editable(AnnotationTarget type, int id) async => canEdit;

  @override
  Future<List<TagLabel>> mark(
    AnnotationTarget type,
    int id,
    int tag,
    bool add,
  ) async => selectedTags;

  @override
  Future<AnnotationPage<TargetComment>> comments(
    AnnotationTarget type,
    int id,
    int page,
  ) async => const AnnotationPage<TargetComment>(<TargetComment>[], true);

  @override
  Future<TargetComment> publish(AnnotationTarget type, int id, String body) =>
      throw UnsupportedError('测试不发表评论');

  @override
  Future<TagLabel> saveTag(int? id, String name, String hex) =>
      throw UnsupportedError('测试不保存标签定义');

  @override
  Future<void> deleteTag(int id) async {}
}

/// 记录型导航替身：断言「点了什么、去了哪里」，不搭真实路由。
class RecordingJournalNavigator implements JournalNavigator {
  final List<String> calls = <String>[];

  @override
  void openHistory(BuildContext context) => calls.add('history');

  @override
  Future<void> openJournalRead(BuildContext context, String journalId) {
    calls.add('read:$journalId');
    return Future<void>.value();
  }

  @override
  void openSubordinates(BuildContext context) => calls.add('subordinates');

  @override
  void openTaskDetail(BuildContext context, String taskId) =>
      calls.add('task:$taskId');

  @override
  void back(BuildContext context) => calls.add('back');
}

/// 真实压栈的导航替身：验证「从子视图返回后草稿仍在」。
class PushingJournalNavigator implements JournalNavigator {
  const PushingJournalNavigator();

  @override
  void openHistory(BuildContext context) {
    Navigator.of(context)
        .push<void>(
          MaterialPageRoute<void>(
            builder: (BuildContext context) =>
                const Scaffold(body: Center(child: Text('历史列表子视图（测试）'))),
          ),
        )
        .ignore();
  }

  @override
  void openSubordinates(BuildContext context) {
    Navigator.of(context)
        .push<void>(
          MaterialPageRoute<void>(
            builder: (BuildContext context) =>
                const Scaffold(body: Center(child: Text('下级日志列表子视图（测试）'))),
          ),
        )
        .ignore();
  }

  @override
  Future<void> openJournalRead(BuildContext context, String journalId) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext context) =>
            Scaffold(body: Center(child: Text('只读全文 $journalId（测试）'))),
      ),
    );
  }

  @override
  void openTaskDetail(BuildContext context, String taskId) {
    Navigator.of(context)
        .push<void>(
          MaterialPageRoute<void>(
            builder: (BuildContext context) =>
                Scaffold(body: Center(child: Text('任务详情 $taskId（测试）'))),
          ),
        )
        .ignore();
  }

  @override
  void back(BuildContext context) {
    final NavigatorState navigator = Navigator.of(context);
    if (navigator.canPop()) navigator.pop();
  }
}

/// 页面测试宿主：真主题（浅/深）+ 一个 Scaffold。
Widget journalTestHost(Widget child, {ThemeData? theme}) {
  return MaterialApp(
    theme: theme ?? AppTheme.light(),
    home: Scaffold(body: child),
  );
}

// ---------------------------------------------------------------------------
// 列表滚动相关的共用测试动作（历史列表页与「真实导航壳」集成测试共用一份）。
// ---------------------------------------------------------------------------

/// 一段真实异步读取完成所需的**有限**帧。
///
/// 不用 `pumpAndSettle`：页面里存在会持续出帧的东西（单行文本自动滚动、
/// 按需加载的进行中提示、提交中的进度指示），等「永远静止」只会超时，
/// 反而掩盖真正的行为断言。
Future<void> pumpFrames(WidgetTester tester, {int frames = 3}) async {
  await tester.pump();
  for (int i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 30));
  }
}

/// 历史列表自己的滚动控制器（页面上唯一的纵向列表）。
ScrollController historyScrollController(WidgetTester tester) => tester
    .widget<ListView>(
      find.byKey(const PageStorageKey<String>('journal-history-list')),
    )
    .controller!;

/// 把历史列表推进到已加载末尾：由**真实滚动位置**驱动「按视口可见需求加载」。
///
/// 这里不用 `tester.drag`：列表条目里的摘要行是单行文本（`OverflowText`），
/// 其内部注册了竖向拖动识别器，落点在文本上的竖向拖动会被它接管
/// （公共 core 行为，已在 coverage 中给出复现报父）。推进滚动位置同样走
/// `NotificationListener` 的视口判定与列表尾部的按需加载，断言的是同一套接线。
Future<void> scrollHistoryToEnd(WidgetTester tester) async {
  final ScrollController controller = historyScrollController(tester);
  for (int round = 0; round < 16; round++) {
    await pumpFrames(tester);
    if (!controller.hasClients) return;
    final double max = controller.position.maxScrollExtent;
    if (controller.offset >= max) {
      // 已在末尾：再放几帧，让「按需加载」的末尾判定与追加都走完。
      await pumpFrames(tester, frames: 6);
      if (!controller.hasClients) return;
      if (controller.offset >= controller.position.maxScrollExtent) return;
      continue;
    }
    controller.jumpTo(
      math.min(controller.offset + 400, controller.position.maxScrollExtent),
    );
  }
}
