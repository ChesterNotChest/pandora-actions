import 'package:flutter/foundation.dart';
import 'package:pandora_actions/core/time/business_time.dart';

import '../../annotations/annotation_repository.dart';
import '../../daily_plans/daily_plans_repository.dart';
import '../domain/journal_day.dart';
import '../domain/journal_draft.dart';
import '../domain/journal_draft_store.dart';
import '../domain/journal_entry.dart';
import '../domain/journal_failure.dart';
import '../domain/journal_repository.dart';
import '../domain/journal_task_ref.dart';

/// 当天编辑区的状态。
enum JournalEditorPhase {
  /// 正在读取当天日志。
  loading,

  /// 可编辑（今天已有日志或还没有日志都在此状态）。
  ready,

  /// 读取失败，可重试。
  failed,

  /// 没有查看/写入权限。
  denied,

  /// 已跨过东八区业务日界：本页打开的业务日已不是当前业务日，保存被拒绝。
  dayRolledOver,
}

/// 一次保存尝试的结果类别。
enum JournalSubmitStatus {
  /// 原文保存成功，报告状态另行返回。
  saved,

  /// 原文保存成功、AI 报告后台任务已受理并仍在生成。
  reportGenerating,

  /// 原文保存成功，但 AI 报告生成任务未开始/投递失败（日志不回滚）。
  reportFailed,

  /// 服务端拒绝本次原文（字段级文字如实反馈，草稿保留）。
  validationFailed,

  /// 补写缺失历史日志前需要用户明确确认；本次未发起写入。
  confirmationRequired,

  /// 补写时服务端已有该日期日志；页面已改为读取先成功的原文。
  conflict,

  /// 已跨业务日界，未发起写入。
  dayRolledOver,

  /// 无写入权限。
  permissionDenied,

  /// 数据源未连接。
  unavailable,

  /// 其它失败。
  failed,

  /// 重复提交或状态不允许，本次未执行。
  ignored,
}

/// 保存尝试的结果（供页面与测试断言，不序列化）。
@immutable
class JournalSubmitOutcome {
  const JournalSubmitOutcome(
    this.status, {
    this.entry,
    this.message,
    this.reportMessage,
  });

  /// 结果类别。
  final JournalSubmitStatus status;

  /// 保存成功后的日志。
  final JournalEntry? entry;

  /// 结果说明文字。
  final String? message;

  /// 报告失败的独立说明。
  final String? reportMessage;

  /// 原文是否已保存（报告生成中或提交生成失败也算保存成功）。
  bool get isSaved =>
      status == JournalSubmitStatus.saved ||
      status == JournalSubmitStatus.reportGenerating ||
      status == JournalSubmitStatus.reportFailed;

  /// 报告是否仍在后台生成。
  bool get reportGenerating => status == JournalSubmitStatus.reportGenerating;

  /// 报告是否失败（含提交生成失败）。
  bool get reportFailed => status == JournalSubmitStatus.reportFailed;

  @override
  String toString() => 'JournalSubmitOutcome(${status.name})';
}

/// 当天日志编辑控制器。
///
/// 负责「每人每天一条」的当天编辑语义：
/// * 进入时读取当天已有日志（**不**新建第二条）；
/// * **不**自行规定正文是否必填：原文按输入原样提交，服务端的字段拒绝
///   如实反馈并保留草稿；
/// * 提交前按**东八区业务日**复核，跨日直接拒绝且不调用写入；
/// * 原文保存成功后报告失败：不回滚、分别反馈；
/// * 下拉刷新保留草稿，不隐式保存、不触发 AI 生成；
/// * 读取失败/离开可见范围不留常驻加载态，迟到响应不回写。
class JournalEditorController extends ChangeNotifier {
  JournalEditorController({
    required this.repository,
    this.dailyPlansRepository,
    this.clock = const SystemJournalClock(),
    BusinessTime? businessTime,
    this.draftStore,
    this.draftScopeKey = 'anonymous',
    this.targetDate,
  }) : businessTime = businessTime ?? BusinessTime.fromEnvironment(),
       _activeTargetDate = targetDate;

  /// 日志读写端口（页面注入；测试用替身，生产未连接时显式失败）。
  final JournalRepository repository;
  final DailyPlansRepository? dailyPlansRepository;
  final Set<DateTime> _seededDays = <DateTime>{};

  /// 补写页固定的业务日期；主页面省略时使用今天。
  final DateTime? targetDate;

  /// 当前会话实际绑定的目标日；今天页「载入今天」后会清空。
  DateTime? _activeTargetDate;

  DateTime get _loadDate => _activeTargetDate ?? currentBusinessDate;
  Future<JournalEntry?> _loadJournal() => _activeTargetDate == null
      ? repository.loadTodayJournal()
      : (repository as JournalDateRepository).loadJournalForDate(
          _activeTargetDate!,
        );

  /// 业务日时钟（UTC 瞬时来源）。
  final JournalClock clock;

  /// 业务时区编解码（默认读取 `PANDORA_TIME_ZONE`）。
  final BusinessTime businessTime;

  /// 本机草稿保存点：为 null 时草稿只活在当前实例里（测试与纯页面内场景）。
  final JournalDraftStore? draftStore;

  /// 草稿归属（账号标识）：不同账号的草稿互不可见。
  final String draftScopeKey;

  JournalEditorPhase _phase = JournalEditorPhase.loading;
  JournalEntry? _existingEntry;
  JournalDraft _draft = JournalDraft.empty;

  /// 创建表单选择的初始标签；仅首次创建时随日志原子提交。
  List<TagLabel> _initialTags = const <TagLabel>[];

  /// 本页打开时目标日是否就是当时的业务今天。
  ///
  /// 今天编辑器跨日后不得静默降级成补写；历史补写页则按新的窗口复核。
  bool _openedAsToday = true;

  /// 当前编辑业务日最近一次成功读取或保存的正文与引用。
  ///
  /// 草稿可以继续修改，但基线只在读取成功、保存成功或切换到新的业务日时更新；
  /// 保存失败与刷新失败都不改基线，因此「取消变更」始终回到最近的可信内容。
  JournalDraft _baseline = JournalDraft.empty;
  Map<JournalField, String> _fieldErrors = const <JournalField, String>{};
  String? _failureMessage;
  String? _statusMessage;
  String? _reportMessage;
  JournalSubmitStatus? _lastSubmitStatus;
  DateTime? _openBusinessDate;
  bool _submitting = false;
  bool _disposed = false;
  int _readEpoch = 0;

  /// 当前状态。
  JournalEditorPhase get phase => _phase;

  /// 读取失败/权限失败的说明文字。
  String? get failureMessage => _failureMessage;

  /// 最近一次读取到的当天日志；null 表示今天还没有日志（新建）。
  JournalEntry? get existingEntry => _existingEntry;

  /// 今天是否已有日志（据此决定「保存修改」而不是新建第二条）。
  bool get hasExistingEntry => _existingEntry != null;

  /// 本页是否按「今天编辑器」打开。
  ///
  /// 今天页跨日后仍为 true：保存必须被拒绝并提示载入今天，不能被悄悄当成
  /// 历史补写。按指定历史日期打开的页面为 false。
  bool get openedAsToday => _openedAsToday;

  /// 当前是否只读：已有日志且已离开「新建后 24 小时」窗口。
  ///
  /// 与业务日期、是否补写无关：昨天或前天补写的日志，只要新建未满 24 小时同样可编辑。
  bool get isReadOnly => hasExistingEntry && !_canEditExisting;

  /// 已有日志是否仍在编辑窗口内。
  ///
  /// 服务端响应缺少创建时刻时回退到旧的「今天可编辑」判断，避免旧接口下整页误判只读。
  bool get _canEditExisting {
    final JournalEntry? entry = _existingEntry;
    if (entry == null) return false;
    if (entry.createdAt == null) return _openedAsToday;
    return entry.editableAt(clock.now());
  }

  /// 当前是否是历史缺失日期的补写表单。
  bool get isBackfill => !_openedAsToday && !hasExistingEntry;

  /// 补写表单是否仍处于 D-1/D-2 窗口。
  bool get canBackfill =>
      isBackfill &&
      JournalBusinessDay.canBackfill(openBusinessDate, currentBusinessDate);

  /// 创建表单是否允许选择初始标签（只有确实会创建时才出现）。
  bool get canChooseInitialTags =>
      _phase == JournalEditorPhase.ready &&
      !_submitting &&
      !hasExistingEntry &&
      !isReadOnly &&
      !hasDayRolledOver &&
      (openedAsToday || canBackfill);

  /// 当前选择的初始标签（按首次选择顺序去重）。
  List<TagLabel> get initialTags => _initialTags;

  /// 当前草稿。
  JournalDraft get draft => _draft;

  /// 是否存在未保存修改（由内容推导：改回原样即视为已保存状态）。
  ///
  /// 创建表单新选的初始标签也是尚未提交的修改；已有日志的更新不提供该入口，
  /// 因此不会把旧标签误当成 dirty。
  bool get isDirty =>
      !_draft.hasSameContent(_baseline) ||
      (!hasExistingEntry && _initialTags.isNotEmpty);

  /// 字段级错误文字（保存校验失败时就地显示）。
  Map<JournalField, String> get fieldErrors => _fieldErrors;

  /// 最近一次操作的结果说明（保存/刷新失败等）。
  String? get statusMessage => _statusMessage;

  /// 报告生成的独立说明（与保存结果分开反馈）。
  String? get reportMessage => _reportMessage;

  /// 当前日志条目携带的报告状态；用于区分生成中与失败提示语气。
  JournalReportState get reportState =>
      _existingEntry?.reportState ?? JournalReportState.notRequested;

  /// 当前是否处于「原文已保存、报告生成中」。
  bool get reportGenerating => reportState == JournalReportState.generating;

  /// 最近一次提交的结果类别。
  JournalSubmitStatus? get lastSubmitStatus => _lastSubmitStatus;

  /// 是否正在提交（提交中不重复发写入）。
  bool get isSubmitting => _submitting;

  /// 本页正在编辑的业务日（打开/读取时按东八区确定）。
  DateTime get openBusinessDate => _openBusinessDate ?? _loadDate;

  /// 此刻的东八区业务日。
  DateTime get currentBusinessDate =>
      JournalBusinessDay.businessDateOf(clock.now(), time: businessTime);

  /// 是否已跨出可写窗口。
  ///
  /// * 今天页（含以今天日期显式打开的编辑页）一律按业务日界判定：本页打开的
  ///   业务日已不是当前业务日即视为跨日。即使已有日志仍在「新建后 24 小时」
  ///   窗口内，也不能把上一业务日的内容写成今天——服务端会按写入时的业务日期
  ///   拒绝。今天页跨日后只能载入今天，不得静默降级为历史补写。
  /// * 历史补写（无日志）只看 D-1/D-2 窗口。
  /// * 历史已有日志能否编辑只由「新建后 24 小时」决定，与业务日界无关。
  bool get hasDayRolledOver {
    if (_phase == JournalEditorPhase.dayRolledOver) return true;
    if (_openedAsToday) {
      return !JournalBusinessDay.isSameDay(
        openBusinessDate,
        currentBusinessDate,
      );
    }
    if (hasExistingEntry) return false;
    return !JournalBusinessDay.canBackfill(
      openBusinessDate,
      currentBusinessDate,
    );
  }

  /// 是否可以提交：只有真实改动可保存；跨日、只读、加载中、提交中都不允许。
  ///
  /// 只改变草稿再改回原文时 [isDirty] 会回到 false，保存按钮随之禁用。
  bool get canSubmit =>
      _phase == JournalEditorPhase.ready &&
      !_submitting &&
      !isReadOnly &&
      isDirty &&
      !hasDayRolledOver;

  /// 「取消变更」是否可用：有未保存内容且保存请求不在途。
  ///
  /// 撤销只是把草稿恢复为本页已加载/保存的基线，不是写入：跨日后仍可用来放弃
  /// 上一业务日的未保存编辑，因此这里只排除未就绪、无改动与保存中。
  bool get canCancelChanges =>
      (_phase == JournalEditorPhase.ready ||
          _phase == JournalEditorPhase.dayRolledOver) &&
      !_submitting &&
      isDirty;

  /// 兼容旧测试/调用方的整篇重写能力判断。
  ///
  /// 页面已不再暴露独立的“整篇重写”动作；正文改写通过编辑正文后保存完成。
  bool get canRewrite =>
      _phase == JournalEditorPhase.ready &&
      !_submitting &&
      hasExistingEntry &&
      !isReadOnly;

  /// 主按钮文案：今天已有日志是「保存修改」，否则是「保存日志」。
  String get submitLabel => hasExistingEntry ? '保存修改' : '保存日志';

  /// 首次读取（或失败后重试）。
  ///
  /// [force] 为 true 时忽略「已加载」的短路，重新读取。
  Future<void> load({bool force = false}) async {
    if (_submitting) return;
    if (!force &&
        _phase == JournalEditorPhase.ready &&
        _openBusinessDate != null) {
      return;
    }
    final int epoch = ++_readEpoch;
    _phase = JournalEditorPhase.loading;
    _failureMessage = null;
    _safeNotify();
    try {
      final JournalEntry? entry = await _loadJournal();
      if (_disposed || epoch != _readEpoch) return;
      _applyLoadedEntry(entry);
      await _seedDailyPlans(epoch);
    } on JournalFailure catch (failure) {
      if (_disposed || epoch != _readEpoch) return;
      _applyLoadFailure(failure);
      _safeNotify();
    } catch (error) {
      if (_disposed || epoch != _readEpoch) return;
      _applyLoadFailure(
        JournalFailure(
          JournalFailureKind.unexpected,
          journalErrorMessage(error),
        ),
      );
      _safeNotify();
    }
  }

  Future<void> _seedDailyPlans(int epoch) async {
    final source = dailyPlansRepository;
    final day = _loadDate;
    if (source == null ||
        hasExistingEntry ||
        isDirty ||
        _readStoredDraft() != null ||
        _seededDays.contains(day)) {
      return;
    }
    try {
      final start = businessTime.toInstant(
        DateTime.utc(day.year, day.month, day.day),
      );
      final end = businessTime.toInstant(
        DateTime.utc(day.year, day.month, day.day + 1),
      );
      final items = await source.readRange(start: start, end: end);
      if (_disposed ||
          epoch != _readEpoch ||
          isDirty ||
          hasExistingEntry ||
          _submitting) {
        return;
      }
      _seededDays.add(day);
      final covered =
          items
              .where(
                (item) =>
                    item.startInstant.isBefore(end) &&
                    !item.endInstant.isBefore(start),
              )
              .toList()
            ..sort((a, b) {
              final byTime = a.startInstant.compareTo(b.startInstant);
              return byTime == 0 ? a.id.compareTo(b.id) : byTime;
            });
      if (covered.isEmpty) return;
      updateBody(covered.map((item) => '• ${item.content}').join('\n'));
    } catch (_) {
      if (_disposed || epoch != _readEpoch) return;
      _statusMessage = '每日事项载入失败，可刷新重试；仍可填写日志。';
      _safeNotify();
    }
  }

  /// 下拉刷新：重新读取当天日志。
  ///
  /// 已有未保存编辑时**保留草稿**（只采纳服务端身份与报告状态），
  /// 不隐式保存、不触发 AI 生成；失败保留现有内容并给出可重试的提示。
  Future<void> refresh() async {
    if (_submitting) return;
    final int epoch = ++_readEpoch;
    final bool hadContent = _phase == JournalEditorPhase.ready;
    if (!hadContent) {
      _phase = JournalEditorPhase.loading;
      _failureMessage = null;
    }
    _safeNotify();
    try {
      final JournalEntry? entry = await _loadJournal();
      if (_disposed || epoch != _readEpoch) return;
      _applyLoadedEntry(entry);
      await _seedDailyPlans(epoch);
    } on JournalFailure catch (failure) {
      if (_disposed || epoch != _readEpoch) return;
      if (hadContent) {
        _statusMessage = '刷新失败，已保留当前内容：${failure.message}';
        _safeNotify();
      } else {
        _applyLoadFailure(failure);
        _safeNotify();
      }
    } catch (error) {
      if (_disposed || epoch != _readEpoch) return;
      if (hadContent) {
        _statusMessage = '刷新失败，已保留当前内容：${journalErrorMessage(error)}';
        _safeNotify();
      } else {
        _applyLoadFailure(
          JournalFailure(
            JournalFailureKind.unexpected,
            journalErrorMessage(error),
          ),
        );
        _safeNotify();
      }
    }
  }

  /// 修改日志的唯一正文。
  void updateBody(String text) {
    if (_draft.body == text) return;
    _draft = _draft.copyWith(body: text);
    _clearFieldError(JournalField.body);
    _statusMessage = null;
    _persistDraft();
    _safeNotify();
  }

  /// 以选择结果整体替换初始标签（按首次出现去重，保持选择顺序）。
  ///
  /// 只影响本机待提交草稿，不创建/改名/改色/删除任何标签定义。
  void setInitialTags(List<TagLabel> tags) {
    if (!canChooseInitialTags) return;
    final List<TagLabel> deduped = <TagLabel>[];
    final Set<int> seen = <int>{};
    for (final TagLabel tag in tags) {
      if (seen.add(tag.id)) deduped.add(tag);
    }
    if (listEquals(deduped, _initialTags)) return;
    _initialTags = List<TagLabel>.unmodifiable(deduped);
    _clearFieldError(JournalField.initialTags);
    _statusMessage = null;
    _safeNotify();
  }

  /// 移除一个尚未提交的初始标签。
  void removeInitialTag(int tagId) {
    if (!canChooseInitialTags) return;
    if (!_initialTags.any((TagLabel tag) => tag.id == tagId)) return;
    _initialTags = List<TagLabel>.unmodifiable(
      _initialTags.where((TagLabel tag) => tag.id != tagId),
    );
    _safeNotify();
  }

  /// 历史已有日志保留原引用；补写新日志与今天日志允许选择引用。
  bool get canEditReferences => !isReadOnly;

  /// 以选择结果整体替换引用任务（去重，保持选择顺序）。
  void setReferences(List<JournalTaskRef> references) {
    if (!canEditReferences) return;
    final List<JournalTaskRef> deduped = <JournalTaskRef>[];
    final Set<String> seen = <String>{};
    for (final JournalTaskRef ref in references) {
      if (ref.taskId.isEmpty) continue;
      if (seen.add(ref.taskId)) deduped.add(ref);
    }
    if (listEquals(deduped, _draft.references)) return;
    _draft = _draft.copyWith(references: deduped);
    _statusMessage = null;
    _persistDraft();
    _safeNotify();
  }

  /// 从当天日志中移除一条引用（任务与本人的业务关联不受影响）。
  void removeReference(String taskId) {
    if (!_draft.references.any((JournalTaskRef ref) => ref.taskId == taskId)) {
      return;
    }
    setReferences(
      _draft.references
          .where((JournalTaskRef ref) => ref.taskId != taskId)
          .toList(growable: false),
    );
  }

  /// 整篇重写当天日志：清空唯一正文（引用保留），**不**自动保存。
  ///
  /// 保存时更新当天同一条日志，不新建第二条。
  void beginRewrite() {
    _draft = _draft.copyWith(body: '');
    _fieldErrors = const <JournalField, String>{};
    _statusMessage = '已清空当天正文；保存后会覆盖当天日志。';
    _persistDraft();
    _safeNotify();
  }

  /// 取消变更：正文与引用一起恢复为当前编辑业务日最近的基线。
  ///
  /// 基线来自最近一次成功读取或保存，不是历史日志查询结果；本方法不发写入，
  /// 也不清任何历史。只清除**当前编辑业务日**的本机草稿，另一业务日的草稿
  /// 保持不动，避免跨日时误清今天的内容。
  ///
  /// 返回 `false` 表示当前没有可安全撤销的改动（无改动、保存中或状态未就绪），
  /// 草稿保持原样。
  bool cancelChanges() {
    if (!canCancelChanges) return false;
    _draft = _baseline;
    _fieldErrors = const <JournalField, String>{};
    _statusMessage = null;
    _lastSubmitStatus = null;
    _clearStoredDraft(openBusinessDate);
    _safeNotify();
    return true;
  }

  /// 保存日志（今天新建/更新，或已确认的 D-1/D-2 首次补写）。
  ///
  /// [backfillConfirmed] 只由页面在用户确认“补写成功后不可再编辑”后传入；
  /// 服务端从不接收该确认，它只是客户端交互门。
  Future<JournalSubmitOutcome> submit({bool backfillConfirmed = false}) async {
    if (_submitting) {
      return const JournalSubmitOutcome(
        JournalSubmitStatus.ignored,
        message: '正在保存，请稍候。',
      );
    }
    if (_phase != JournalEditorPhase.ready) {
      return const JournalSubmitOutcome(
        JournalSubmitStatus.ignored,
        message: '当前状态不可保存，请先读取日志。',
      );
    }
    if (isReadOnly) {
      return const JournalSubmitOutcome(
        JournalSubmitStatus.ignored,
        message: '该日期已有日志，只能阅读。',
      );
    }
    _restoreHistoricalReferences();
    if (!isDirty) {
      // 直接调用 controller 也不能在“没有实际改动”时重复发写。
      return const JournalSubmitOutcome(
        JournalSubmitStatus.ignored,
        message: '没有需要保存的改动。',
      );
    }

    // 前端不替服务端规定正文是否必填；任何输入（含空白）都原样提交。
    // 字段级拒绝由 _applySubmitFailure 如实反馈并保留草稿。
    final DateTime today = currentBusinessDate;
    if (_openedAsToday) {
      if (!JournalBusinessDay.isSameDay(openBusinessDate, today)) {
        _phase = JournalEditorPhase.dayRolledOver;
        _statusMessage = '已跨过当天零点：当前编辑的仍是上一天的内容，这次保存会被拒绝。请载入今天后重新填写。';
        _lastSubmitStatus = JournalSubmitStatus.dayRolledOver;
        _safeNotify();
        return JournalSubmitOutcome(
          JournalSubmitStatus.dayRolledOver,
          message: _statusMessage,
        );
      }
    } else {
      if (!hasExistingEntry &&
          !JournalBusinessDay.canBackfill(openBusinessDate, today)) {
        _phase = JournalEditorPhase.dayRolledOver;
        _statusMessage = '该日期已超出补写范围（仅限昨天、前天），输入内容已保留。';
        _lastSubmitStatus = JournalSubmitStatus.dayRolledOver;
        _safeNotify();
        return JournalSubmitOutcome(
          JournalSubmitStatus.dayRolledOver,
          message: _statusMessage,
        );
      }
      // 确认门只挡「创建一条历史日志」；补写成功后仍在 24 小时窗口内的更新是
      // 普通改写，不需要再确认一次日期。
      if (!hasExistingEntry && !backfillConfirmed) {
        _lastSubmitStatus = JournalSubmitStatus.confirmationRequired;
        _statusMessage = '补写后 24 小时内仍可编辑，请确认补写日期。';
        _safeNotify();
        return JournalSubmitOutcome(
          JournalSubmitStatus.confirmationRequired,
          message: _statusMessage,
        );
      }
    }

    // 保存请求期间不锁输入：捕获提交瞬间的不可变快照，返回后只把它当作
    // baseline。若用户在请求期间继续编辑，绝不能用旧响应覆盖当前 draft。
    final JournalDraft submittedDraft = JournalDraft(
      body: _draft.body,
      references: List<JournalTaskRef>.unmodifiable(_draft.references),
    );
    final List<int>? submittedInitialTagIds = hasExistingEntry
        ? null
        : _initialTags.isEmpty
        ? null
        : _initialTags.map((TagLabel tag) => tag.id).toList(growable: false);

    _submitting = true;
    _fieldErrors = const <JournalField, String>{};
    _statusMessage = null;
    _reportMessage = null;
    _safeNotify();

    try {
      if (!_openedAsToday &&
          _existingEntry != null &&
          repository is! JournalRewriteRepository) {
        throw journalBackendUnavailable;
      }
      final JournalSaveResult result = !_openedAsToday && _existingEntry != null
          ? await (repository as JournalRewriteRepository).rewriteJournal(
              _existingEntry!.id,
              submittedDraft,
            )
          : _activeTargetDate == null
          ? await repository.saveTodayJournal(
              submittedDraft,
              initialTagIds: submittedInitialTagIds,
            )
          : await (repository as JournalDateRepository).saveJournalForDate(
              openBusinessDate,
              submittedDraft,
              initialTagIds: submittedInitialTagIds,
            );
      if (_disposed) {
        return const JournalSubmitOutcome(
          JournalSubmitStatus.ignored,
          message: '页面已销毁，本次保存结果未回写。',
        );
      }
      final bool editedDuringSubmit = !_draft.hasSameContent(submittedDraft);
      final bool backfillJustSaved = !_openedAsToday;
      _existingEntry = result.entry;
      _baseline = _freezeDraft(result.entry.toDraft());
      _openBusinessDate = result.entry.businessDate;
      _phase = JournalEditorPhase.ready;
      _failureMessage = null;
      _initialTags = const <TagLabel>[];
      if (!editedDuringSubmit) {
        _draft = result.entry.toDraft();
        _clearStoredDraft(result.entry.businessDate);
      } else {
        // 后输入仍属于当前页面：保持 draft 与 dirty，并确保本机保存点继续
        // 保存这份尚未提交的内容。
        _persistDraft();
      }
      _applyReportState(result.entry);
      _statusMessage = editedDuringSubmit
          ? '本次保存已生效，但仍有未保存修改。'
          : backfillJustSaved
          ? '补写成功，已保存。'
          : '日志已保存。';
      if (result.reportGenerating) {
        _lastSubmitStatus = JournalSubmitStatus.reportGenerating;
        _reportMessage =
            result.reportMessage ?? '日志原文已保存，AI 报告正在生成，稍后可在 AI 页查看。';
      } else if (result.reportFailed) {
        _lastSubmitStatus = JournalSubmitStatus.reportFailed;
        _reportMessage =
            result.reportMessage ?? '日志原文已保存，但 AI 报告生成未开始；可在历史中查看原文。';
      } else {
        _lastSubmitStatus = JournalSubmitStatus.saved;
        _reportMessage = null;
      }
      _safeNotify();
      return JournalSubmitOutcome(
        _lastSubmitStatus!,
        entry: result.entry,
        message: _statusMessage,
        reportMessage: _reportMessage,
      );
    } on JournalFailure catch (failure) {
      if (_disposed) {
        return JournalSubmitOutcome(
          JournalSubmitStatus.ignored,
          message: failure.message,
        );
      }
      if (failure.kind == JournalFailureKind.dayChanged &&
          !_openedAsToday &&
          !hasExistingEntry) {
        // 并发补写：服务端已有先成功的日志。读取先成功原文并立即只读，
        // 绝不让本页正文/引用/初始标签覆盖它。
        await _reloadAfterBackfillConflict(failure);
        return JournalSubmitOutcome(
          JournalSubmitStatus.conflict,
          entry: _existingEntry,
          message: _statusMessage,
        );
      }
      return _applySubmitFailure(failure);
    } catch (error) {
      if (_disposed) {
        return JournalSubmitOutcome(
          JournalSubmitStatus.ignored,
          message: journalErrorMessage(error),
        );
      }
      return _applySubmitFailure(
        JournalFailure(
          JournalFailureKind.unexpected,
          journalErrorMessage(error),
        ),
      );
    } finally {
      _submitting = false;
      _safeNotify();
    }
  }

  /// 补写冲突后读取先成功的日志；失败时保留本页草稿并如实提示。
  Future<void> _reloadAfterBackfillConflict(JournalFailure conflict) async {
    final int epoch = ++_readEpoch;
    try {
      final JournalEntry? entry = await _loadJournal();
      if (_disposed || epoch != _readEpoch) return;
      if (entry == null) {
        _statusMessage = '该日期已有日志，但重新读取未返回内容，请重试。';
        _lastSubmitStatus = JournalSubmitStatus.conflict;
        _safeNotify();
        return;
      }
      _existingEntry = entry;
      _draft = entry.toDraft();
      _baseline = _freezeDraft(entry.toDraft());
      _openBusinessDate = entry.businessDate;
      _initialTags = const <TagLabel>[];
      _fieldErrors = const <JournalField, String>{};
      _phase = JournalEditorPhase.ready;
      _failureMessage = null;
      _statusMessage = '该日期已有先保存的日志，已载入先成功的原文并转为只读。';
      _lastSubmitStatus = JournalSubmitStatus.conflict;
      _clearStoredDraft(entry.businessDate);
      _applyReportState(entry);
      _safeNotify();
    } on JournalFailure catch (failure) {
      if (_disposed || epoch != _readEpoch) return;
      _statusMessage = '该日期已有日志；读取先成功原文失败：${failure.message}';
      _lastSubmitStatus = JournalSubmitStatus.conflict;
      _safeNotify();
    } catch (error) {
      if (_disposed || epoch != _readEpoch) return;
      _statusMessage = '该日期已有日志；读取先成功原文失败：${journalErrorMessage(error)}';
      _lastSubmitStatus = JournalSubmitStatus.conflict;
      _safeNotify();
    }
  }

  /// 跨日后的恢复入口：按新的业务日重新读取。
  ///
  /// 调用方必须先向用户确认：上一个业务日的未保存内容无法保存（服务端按写入时的
  /// 业务日期拒绝），因此这里会清空草稿（含本机保存点里的那一份）再读取，
  /// 不把昨天内容带进今天。
  Future<void> startNewBusinessDay() async {
    final DateTime? previousDay = _openBusinessDate;
    _draft = JournalDraft.empty;
    _baseline = JournalDraft.empty;
    _existingEntry = null;
    _initialTags = const <TagLabel>[];
    _activeTargetDate = null;
    _openedAsToday = true;
    _fieldErrors = const <JournalField, String>{};
    _statusMessage = null;
    _reportMessage = null;
    _lastSubmitStatus = null;
    _openBusinessDate = JournalBusinessDay.businessDateOf(
      clock.now(),
      time: businessTime,
    );
    if (previousDay != null) {
      _clearStoredDraft(previousDay);
    }
    _phase = JournalEditorPhase.loading;
    _safeNotify();
    await load(force: true);
  }

  /// 在编辑器内切换目标业务日（今天 / 昨天 / 前天）。
  ///
  /// 各日期的本机草稿互不影响：切换前当前草稿已按业务日写入保存点，切换后读取
  /// 目标日期的草稿与已有日志。已有日志能否编辑只由「新建后 24 小时」决定，
  /// 今天、昨天、前天一视同仁。
  Future<void> switchToDate(DateTime date) async {
    if (_submitting) return;
    final DateTime? previous = _openBusinessDate;
    if (previous != null && JournalBusinessDay.isSameDay(previous, date)) {
      return;
    }
    _activeTargetDate = date;
    _openedAsToday = JournalBusinessDay.isSameDay(date, currentBusinessDate);
    _openBusinessDate = date;
    _existingEntry = null;
    _draft = JournalDraft.empty;
    _baseline = JournalDraft.empty;
    _initialTags = const <TagLabel>[];
    _fieldErrors = const <JournalField, String>{};
    _statusMessage = null;
    _reportMessage = null;
    _lastSubmitStatus = null;
    _phase = JournalEditorPhase.loading;
    _safeNotify();
    await load(force: true);
  }

  /// 页面离开可见范围/销毁：作废在途读取，不留常驻加载态。
  ///
  /// 提交不在此作废：写入已经发出，丢弃结果只会让用户看不到真实结果。
  void cancelPending([String reason = 'hidden']) {
    _readEpoch++;
    if (_phase != JournalEditorPhase.loading) return;
    _phase = JournalEditorPhase.failed;
    _failureMessage = reason == 'disposed'
        ? '页面已关闭，本次读取已作废。'
        : '页面已切走，本次读取已作废；回到本页后可重新读取。';
    _safeNotify();
  }

  @override
  void dispose() {
    _disposed = true;
    _readEpoch++;
    super.dispose();
  }

  void _applyLoadedEntry(JournalEntry? entry) {
    final bool keepDraft = isDirty;
    final DateTime today = _loadDate;
    // 「打开时是不是今天」只在首次读取时确定：指定今天日期的编辑页仍是今天
    // 编辑器，跨日后必须拒绝而不是静默转为补写；指定 D-1/D-2 的编辑页仍按
    // 补写窗口复核。
    if (_openBusinessDate == null) {
      _openedAsToday =
          _activeTargetDate == null ||
          JournalBusinessDay.isSameDay(_activeTargetDate!, currentBusinessDate);
    }
    final DateTime? openDay = _openBusinessDate;
    final bool openDayRolledOver =
        openDay != null && !JournalBusinessDay.isSameDay(openDay, today);

    // 跨日刷新时页面上仍保留上一业务日的未保存草稿：读取结果只说明刷新成功，
    // 不得把下一业务日的服务端内容、本机草稿或报告状态带进正在编辑的旧业务日。
    // 否则会覆盖昨日 dirty 与基线，并把编辑锚点悄悄切到今天。要采用今天的内容，
    // 必须走显式的 startNewBusinessDay（它会先清旧业务日草稿再按今天读取）。
    if (openDayRolledOver && keepDraft) {
      _phase = JournalEditorPhase.ready;
      _failureMessage = null;
      _statusMessage = null;
      _lastSubmitStatus = null;
      _safeNotify();
      return;
    }

    final JournalDraft serverDraft = entry?.toDraft() ?? JournalDraft.empty;
    // 已跨日但本页没有未保存草稿时，刷新可以锚定到今天的服务端内容；但今天的
    // 本机草稿只能由显式 startNewBusinessDay 读取，不能借刷新隐式带回。
    final JournalDraft? stored = openDayRolledOver ? null : _readStoredDraft();
    _existingEntry = entry;
    if (entry != null) {
      // 已存在日志没有“初始标签”创建入口；普通标签由既有标签区按当天规则处理。
      _initialTags = const <TagLabel>[];
    }
    if (stored != null && !stored.hasSameContent(serverDraft)) {
      // 本机还有未保存草稿（页面可能刚被路由销毁重建）：恢复它而不是丢弃，
      // 让「从历史列表返回保留草稿」成立，并如实说明它尚未保存到服务端。
      _draft = stored;
      _fieldErrors = const <JournalField, String>{};
      _openBusinessDate = today;
      _baseline = _freezeDraft(serverDraft);
      _statusMessage = '已恢复上次未保存的内容。';
      _lastSubmitStatus = null;
    } else if (!keepDraft) {
      _draft = serverDraft;
      _fieldErrors = const <JournalField, String>{};
      // 草稿已被今天读到的原文替代：本页锚定到当前业务日。
      _openBusinessDate = today;
      _baseline = _freezeDraft(serverDraft);
      _statusMessage = null;
      _lastSubmitStatus = null;
    } else {
      // 保留未保存草稿时**不**改写业务日锚点：跨日后的写入仍会被拒绝并如实提示，
      // 不会把上一业务日的内容悄悄当成今天的日志保存。
      _openBusinessDate ??= today;
      // 同一业务日的刷新把基线前移到最近读取结果；已跨日时保留原业务日基线，
      // 不把今天读到的内容误当成上一业务日的“最近基线”。
      if (JournalBusinessDay.isSameDay(_openBusinessDate!, today)) {
        _baseline = _freezeDraft(serverDraft);
      }
      _statusMessage = null;
      _lastSubmitStatus = null;
    }
    _restoreHistoricalReferences();
    _phase = JournalEditorPhase.ready;
    _failureMessage = null;
    _applyReportState(entry);
    _safeNotify();
  }

  /// 历史日志只能改正文；恢复与提交共用此校正，覆盖编辑期间跨日。
  void _restoreHistoricalReferences() {
    if (canEditReferences) return;
    final JournalDraft corrected = _draft.copyWith(
      references: _baseline.references,
    );
    if (!_draft.hasSameContent(corrected)) {
      _draft = corrected;
      _persistDraft();
      _safeNotify();
    }
  }

  /// 复制一份草稿并固定引用列表，防止外部列表变化悄悄改写基线。
  JournalDraft _freezeDraft(JournalDraft draft) => JournalDraft(
    body: draft.body,
    references: List<JournalTaskRef>.unmodifiable(draft.references),
  );

  /// 把当前草稿写入本机保存点（按本页正在编辑的业务日）。
  void _persistDraft() {
    final JournalDraftStore? store = draftStore;
    if (store == null) return;
    store.write(draftScopeKey, openBusinessDate, _draft);
  }

  /// 读取本机保存点里**当前业务日**的草稿。
  ///
  /// 只在首次读取或页面已锚定当前业务日时调用；跨日刷新不读取，避免把下一
  /// 业务日的本机草稿带进仍在编辑的旧业务日。昨天的草稿不会带进今天。
  JournalDraft? _readStoredDraft() =>
      draftStore?.read(draftScopeKey, _loadDate);

  /// 清除某个业务日的本机草稿（保存成功后调用）。
  void _clearStoredDraft(DateTime businessDate) {
    draftStore?.clear(draftScopeKey, businessDate);
  }

  void _applyReportState(JournalEntry? entry) {
    if (entry == null) {
      _reportMessage = null;
      return;
    }
    switch (entry.reportState) {
      case JournalReportState.generating:
        _reportMessage =
            entry.reportMessage ?? '日志原文已保存，AI 报告正在生成，稍后可在 AI 页查看。';
      case JournalReportState.failed:
        _reportMessage =
            entry.reportMessage ?? '日志原文已保存，但 AI 报告生成未开始；可在历史中查看原文。';
      case JournalReportState.ready:
      case JournalReportState.notRequested:
        _reportMessage = null;
    }
  }

  void _applyLoadFailure(JournalFailure failure) {
    _failureMessage = failure.message;
    switch (failure.kind) {
      case JournalFailureKind.permissionDenied:
        _phase = JournalEditorPhase.denied;
        break;
      case JournalFailureKind.dayChanged:
        _phase = JournalEditorPhase.dayRolledOver;
        break;
      default:
        _phase = JournalEditorPhase.failed;
        break;
    }
  }

  JournalSubmitOutcome _applySubmitFailure(JournalFailure failure) {
    _failureMessage = null;
    switch (failure.kind) {
      case JournalFailureKind.validationFailed:
        _fieldErrors = failure.fieldMessages;
        _lastSubmitStatus = JournalSubmitStatus.validationFailed;
        break;
      case JournalFailureKind.dayChanged:
        _phase = JournalEditorPhase.dayRolledOver;
        _lastSubmitStatus = JournalSubmitStatus.dayRolledOver;
        break;
      case JournalFailureKind.permissionDenied:
        _lastSubmitStatus = JournalSubmitStatus.permissionDenied;
        break;
      case JournalFailureKind.backendUnavailable:
        _lastSubmitStatus = JournalSubmitStatus.unavailable;
        break;
      case JournalFailureKind.reportFailed:
        // 端口约定：报告失败必须走 JournalSaveResult，不应抛到这里；
        // 真抛出来也只能如实说「保存结果未确认」，不能当成保存成功。
        _lastSubmitStatus = JournalSubmitStatus.failed;
        break;
      default:
        _lastSubmitStatus = JournalSubmitStatus.failed;
        break;
    }
    _statusMessage = failure.message;
    _safeNotify();
    return JournalSubmitOutcome(_lastSubmitStatus!, message: _statusMessage);
  }

  void _clearFieldError(JournalField field) {
    if (!_fieldErrors.containsKey(field)) return;
    final Map<JournalField, String> next = Map<JournalField, String>.of(
      _fieldErrors,
    );
    next.remove(field);
    _fieldErrors = next;
  }

  void _safeNotify() {
    if (_disposed) return;
    notifyListeners();
  }
}
