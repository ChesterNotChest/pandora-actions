import 'package:flutter/foundation.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/time/business_time.dart';
import 'package:pandora_actions/core/ui/load_coordinator.dart';

import 'ai_analysis_models.dart';
import 'ai_analysis_repository.dart';
import 'ai_month.dart';
import 'ai_objective_stats.dart';

/// AI 分析页的控制器 —— 读取协调、客观数据计算与三个板块的展开状态。
///
/// 读取走 `frontend--design-language` 的共用加载协调 [LoadCoordinator]：
/// 下拉刷新、数据区重试与切回复用同一轮（同 key 不叠加并发、旧世代响应作废、
/// 统一超时），页面不自建第二套刷新/加载机制。
///
/// 设计要点：
///
/// * **受限生成动作**：普通刷新只重新读取；仅当服务端派生 `canRetry` 为 `true`
///   时，才允许对本人当日最近一次失败生成发起一次重试；重试只入队，不等待模型，
///   `IN_PROGRESS` 按生成中呈现，后续由刷新/重新进入读取最终结果；
/// * 任务客观数据只来自本人有效关联任务（由适配器读取 `backend--task-user`
///   的本人候选集合），页面不按「可见任务」自算全量；
/// * 任务统计月份可在本地切换，不重新读取报告或日志；日志始终按当前自然月与
///   真实今天计算，报告日期来自报告自身，两者都不随任务统计月份变化；
/// * 失败保留已展示内容与展开状态，旧数据不会被清空，也不会被标为本次结果；
/// * [invalidate] 作废在途读取并结束「进行中」，不留常驻加载态。
class AiAnalysisController extends ChangeNotifier {
  /// 公开构造：命名参数保持可读（`repository` / `clock` / `timeout`）。
  ///
  /// 内部委托给私有定位构造，字段全部用 initializing formals 赋值 ——
  /// 私有字段无法作为**命名**参数（`this._x` 只允许定位参数），
  /// 因此不用「命名参数 + 字段赋值」的写法（会触发 `prefer_initializing_formals`）。
  factory AiAnalysisController({
    required AiAnalysisRepository repository,
    DateTime Function()? clock,
    BusinessTime? businessTime,
    Duration timeout = defaultTimeout,
  }) {
    return AiAnalysisController._(
      repository,
      clock ?? DateTime.now,
      businessTime ?? BusinessTime.fromEnvironment(),
      timeout,
      LoadCoordinator(defaultTimeout: timeout),
    );
  }

  AiAnalysisController._(
    this._repository,
    this._clock,
    this._businessTime,
    this._timeout,
    this._coordinator,
  ) {
    final AiMonth current = AiMonth.of(_clock(), offset: _businessTime.offset);
    _currentMonth = current;
    _selectedMonth = current;
    _coordinator.addListener(_onCoordinatorChanged);
  }

  /// 共用请求层的有限超时（与 [LoadCoordinator.defaultTimeoutValue] 一致）。
  static const Duration defaultTimeout = LoadCoordinator.defaultTimeoutValue;

  /// 「当前用户 + AI 分析页」这一数据源与查询条件的指纹。
  static const Object readKey = 'ai-analysis:subject-self';

  final AiAnalysisRepository _repository;
  final DateTime Function() _clock;
  final BusinessTime _businessTime;
  final Duration _timeout;
  final LoadCoordinator _coordinator;

  final Set<AiSection> _expanded = <AiSection>{};

  AiAnalysisSnapshot? _snapshot;

  /// 当前快照读取时使用的「现在」；切月重算任务统计时复用它，
  /// 使日志所属当前月与「今天」不会被切月动作改写。
  DateTime? _snapshotNow;

  AiObjectiveData? _objective;

  /// 当前东八自然月（日志统计与「今天」的归属月份）。
  late AiMonth _currentMonth;

  /// 任务统计所选月份；默认当前月。
  late AiMonth _selectedMonth;

  /// 用户是否仍停留在当前月。停留在当前月时，跨月刷新会跟随到新月份；
  /// 用户显式选择了历史月后，刷新不得把选择改回当前月。
  bool _followsCurrentMonth = true;

  /// 是否已经发起过首屏读取 —— 保证「首屏仅一次」与「重新进入复用」。
  bool _attempted = false;

  /// 生成重试是否进行中；用于禁用按钮和防止连点。
  bool _retrying = false;

  /// 最近一次生成重试动作自身的失败；与「生成失败」是两回事。
  AppFailure? _retryFailure;

  String? _invalidationReason;
  bool _disposed = false;

  /// 当前读取阶段（直接来自共用加载协调）。
  LoadPhase get loadPhase {
    final LoadPhase phase = _coordinator.phaseOf(readKey);
    if (phase == LoadPhase.idle && _snapshot != null) return LoadPhase.ready;
    if (phase == LoadPhase.stale) {
      return _snapshot == null ? LoadPhase.idle : LoadPhase.ready;
    }
    return phase;
  }

  bool get isLoading => loadPhase == LoadPhase.loading;

  bool get isRefreshing => loadPhase == LoadPhase.refreshing;

  bool get hasData => _snapshot != null;

  /// 本轮读取失败的原因；没有失败时为 `null`。
  AppFailure? get failure {
    final Object? error = _coordinator.errorOf(readKey);
    if (error == null) return null;
    return mapAiReadFailure(error);
  }

  /// 权限判定为不可读：与「读取失败」分开呈现，且不显示任何报告内容。
  bool get isDenied =>
      loadPhase == LoadPhase.failed && failure?.kind == FailureKind.forbidden;

  AiAnalysisSnapshot? get snapshot => _snapshot;

  AiReport? get report => _snapshot?.report;

  AiGenerationFailure? get generationFailure => _snapshot?.generationFailure;

  AiGenerationState get generationState =>
      _snapshot?.generationState ?? AiGenerationState.absent;

  bool get generationInProgress =>
      generationState == AiGenerationState.inProgress;

  bool get generationNoContent =>
      generationState == AiGenerationState.noContent;

  AiObjectiveData? get objective => _objective;

  /// 服务端是否允许对当前失败生成发起重试。
  ///
  /// 只消费 [AiAnalysisSnapshot.canRetry]，并要求当前确实处于「本次生成失败」；
  /// 页面不按日期、持有者或报告内容自行推断。
  bool get canRetryGeneration =>
      (_snapshot?.canRetry ?? false) &&
      generationState == AiGenerationState.failed &&
      _snapshot?.generationFailure != null;

  /// 现在是否允许点击重试：资格、未重试中、没有读取/刷新在途。
  bool get canStartRetryGeneration =>
      canRetryGeneration && !_retrying && !isLoading && !isRefreshing;

  /// 生成重试是否进行中。
  bool get isRetrying => _retrying;

  /// 最近一次生成重试动作自身的失败；没有时为 `null`。
  AppFailure? get retryFailure => _retryFailure;

  /// 重试本人当日最近一次失败的生成。
  ///
  /// 只重试报告，不刷新任务/日志；失败保留旧快照与旧报告，不把失败当成功。
  /// 服务端拒绝（冲突/无权限/校验失败等）后重新读取报告资格。
  Future<void> retryGeneration() async {
    if (_disposed || !canStartRetryGeneration) return;

    _retrying = true;
    _retryFailure = null;
    _notify();

    try {
      final AiRetryResult result = await _repository
          .retry(now: _clock())
          .timeout(_timeout);
      if (_disposed) return;

      final AiAnalysisSnapshot? base = _snapshot;
      if (base == null) return;

      // 失败结果不应把旧报告清掉；若服务端没有带回旧报告，保留当前可读报告。
      // 成功结果以服务端返回内容为准。
      final AiRetryResult effective =
          result.generationFailure != null &&
              result.report == null &&
              base.report != null
          ? AiRetryResult(
              report: base.report,
              generationFailure: result.generationFailure,
              generationState: result.generationState,
              canRetry: result.canRetry,
            )
          : result;

      _snapshot = base.applyRetryResult(effective);
      _retryFailure = null;
    } catch (error) {
      if (_disposed) return;
      final AppFailure failure = mapAiRetryFailure(error);
      _retryFailure = failure;
      if (_isRetryRejection(failure)) {
        // 资格可能已变化：重新读取服务端派生布尔，旧内容在读取失败时保留。
        await _run(refresh: true, allowDuringRetry: true);
      }
    } finally {
      if (!_disposed) {
        _retrying = false;
        _notify();
      }
    }
  }

  /// 任务统计当前所选月份。
  AiMonth get selectedMonth => _selectedMonth;

  /// 日志统计与「今天」所属的当前东八自然月。
  AiMonth get currentMonth => _currentMonth;

  /// 任务统计是否仍跟随当前月（用户没有主动选择历史月）。
  bool get followsCurrentMonth => _followsCurrentMonth;

  /// 当前东八自然日（用于月份选择面板的「今天」提示）。
  AiDay get today => AiDay.of(_clock(), offset: _businessTime.offset);

  /// 切换任务统计月份。
  ///
  /// 只重算任务客观数据并通知页面，不重新读取报告或日志，也不发起模型生成。
  /// 选择当前月会恢复「跟随当前月」；选择历史月后，后续刷新保持该历史月。
  void selectTaskMonth(AiMonth month) {
    if (_disposed) return;

    final AiMonth normalized = AiMonth(month.year, month.month);
    final AiMonth current = AiMonth.of(_clock(), offset: _businessTime.offset);
    final bool followsCurrent = normalized == current;
    _currentMonth = current;

    if (_selectedMonth == normalized &&
        _followsCurrentMonth == followsCurrent) {
      return;
    }

    _selectedMonth = normalized;
    _followsCurrentMonth = followsCurrent;
    _recomputeObjective();
    _notify();
  }

  /// 因何被作废：`'hidden'` / `'disposed'`；未作废时为 `null`。
  String? get invalidationReason => _invalidationReason;

  /// 该板块当前是否展开。多个板块可同时展开，互不联动。
  bool isExpanded(AiSection section) => _expanded.contains(section);

  /// 展开 / 收起该板块。只影响本板块，不改变其他板块的状态。
  void toggleSection(AiSection section) {
    if (!_expanded.remove(section)) {
      _expanded.add(section);
    }
    _notify();
  }

  /// 首屏读取：仅在从未尝试过时发起，已取到数据时复用，不重复请求。
  Future<void> loadIfNeeded() async {
    if (_disposed || _attempted) return;
    _attempted = true;
    await _run(refresh: false);
  }

  /// 下拉刷新：重新读取当前上下文（客观数据与报告），**不**发起模型生成。
  Future<void> refresh() => _run(refresh: true);

  /// 数据区重试：读取失败后重新读取；已有内容时按刷新处理，保留旧内容。
  Future<void> retry() => _run(refresh: _snapshot != null);

  /// 离开可见范围（或页面销毁）：作废在途读取，结束「进行中」。
  ///
  /// 已有数据时保持可读（不把旧内容当成本次结果），没有数据时回到未读取状态，
  /// 下次可见再读；两种情况都不会留下常驻加载态。
  void invalidate([String reason = 'hidden']) {
    _invalidationReason = reason;
    _coordinator.cancel(readKey);
    if (_snapshot == null) _attempted = false;
    _notify();
  }

  Future<void> _run({
    required bool refresh,
    bool allowDuringRetry = false,
  }) async {
    if (_disposed) return;
    // 重试进行中不接受普通读取，避免读取回包覆盖刚返回的重试结果；
    // 服务端拒绝后的资格刷新由控制器显式放行。
    if (_retrying && !allowDuringRetry) return;

    final DateTime now = _clock();
    final AiMonth current = AiMonth.of(now, offset: _businessTime.offset);
    _currentMonth = current;
    // 只读浏览停留在当前月时，刷新/跨月读取跟随到新的当前月；用户已选历史月
    // 时保留选择，避免迟到的刷新把统计月份改回当前月。
    if (_followsCurrentMonth) _selectedMonth = current;
    _invalidationReason = null;
    final LoadRequest request = LoadRequest(
      key: readKey,
      timeout: _timeout,
      load: () => _repository.load(now: now),
    );

    // 同一数据源不叠加并发：协调器把并发的 read/refresh 合并到同一轮。
    final LoadResult<Object?> result = refresh
        ? await _coordinator.refresh(request)
        : await _coordinator.read(request);

    if (_disposed) return;
    // 本轮已作废（页面离开 / 被新上下文取代）：迟到响应不回写。
    if (result.phase == LoadPhase.stale) return;
    // 失败保留已展示内容与展开状态；错误由 failure 如实给出。
    if (result.phase == LoadPhase.failed) return;

    final Object? data = result.data;
    if (data is! AiAnalysisSnapshot) return;

    _snapshot = data;
    _snapshotNow = now;
    // 新的成功读取已经没有生成失败，上一次重试动作的错误不再适用。
    if (data.generationFailure == null) _retryFailure = null;
    _recomputeObjective(now: now);
    _notify();
  }

  /// 服务端拒绝类失败：读取资格可能已变化，需要重新读取。
  bool _isRetryRejection(AppFailure failure) {
    return failure.kind == FailureKind.conflict ||
        failure.kind == FailureKind.forbidden ||
        failure.kind == FailureKind.validation ||
        failure.kind == FailureKind.notFound;
  }

  /// 由现有快照重算客观数据；任务使用 [selectedMonth]，日志使用读取时的当前月。
  ///
  /// 切月不传 [now]，复用 [_snapshotNow]，因此不会因切换动作更新日志当前月或
  /// 「今天」；只有一次新的读取才会更新这两个事实。
  void _recomputeObjective({DateTime? now}) {
    final AiAnalysisSnapshot? snapshot = _snapshot;
    if (snapshot == null) {
      _objective = null;
      return;
    }
    _objective = computeAiObjectiveData(
      tasks: snapshot.tasks,
      journals: snapshot.journals,
      now: now ?? _snapshotNow ?? _clock(),
      taskMonth: _selectedMonth,
      businessTime: _businessTime,
    );
  }

  void _onCoordinatorChanged() => _notify();

  void _notify() {
    if (_disposed) return;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _invalidationReason = 'disposed';
    _coordinator.removeListener(_onCoordinatorChanged);
    _coordinator.cancel(readKey);
    // 不销毁协调器：在途读取的迟到回包仍会通知它（协调器内部按世代丢弃），
    // 对已销毁的 ChangeNotifier 发通知会在 debug 下抛断言。协调器不持有
    // 系统资源，未销毁不影响正确性。
    super.dispose();
  }
}
