import 'package:flutter/foundation.dart';

import 'goal_models.dart';
import 'goal_repository.dart';

/// 管理端目标页的控制器：展示配置栏与目标池栏的读取、草稿、写入与失败状态。
///
/// 设计要点（逐条对应主 SPEC 与 coverage 记录）：
/// - 两栏状态互相独立：一栏失败或为空不影响另一栏，两栏容器高度由布局保证；
/// - 写入动作只对有目标增改放行的职位可用（管理/创始），且本地拒绝不替代服务端判定；
/// - 展示配置是**草稿**：拖动、移出、选择都只改本地，保存成功才以服务端结果收敛；
/// - 保存失败保留修改并给出文字；归档与展示配置在同一次提交内一致生效；
/// - 归档、移出只做紧凑前移，**不自动补位**；
/// - 过期响应：两栏各自维护世代号，刷新只作废本栏在途读取；迟到的旧回包不回写，
///   dispose 之后不再通知。
class AdminGoalController extends ChangeNotifier {
  AdminGoalController({required this.repository, this.pageSize = 20});

  /// 可注入的应用层端口；默认实现见 [UnavailableAdminGoalRepository]。
  final AdminGoalRepository repository;

  /// 每页读取条数（末页判据来自 [GoalPage.hasMore]，不以条数猜）。
  final int pageSize;

  /// 公司十大目标最多十条。
  static const int maxConfigEntries = GoalDisplayConfigPolicy.maxEntries;

  static const GoalFailure _configDeniedFailure = GoalFailure(
    GoalFailureKind.denied,
    '当前职位没有修改公司十大目标的权限',
  );

  static const GoalFailure _writeDeniedFailure = GoalFailure(
    GoalFailureKind.denied,
    '当前职位没有新增、编辑或归档目标的权限',
  );

  static const GoalFailure _configDraftLockedFailure = GoalFailure(
    GoalFailureKind.validation,
    '配置正在保存，请稍候再修改',
  );

  final Map<String, AdminGoal> _goalCache = <String, AdminGoal>{};

  bool _disposed = false;
  bool _loadedOnce = false;
  Future<void>? _loadInFlight;

  int _accessEpoch = 0;
  int _poolEpoch = 0;
  int _configEpoch = 0;

  AdminGoalAccess _access = const AdminGoalAccess.unknown();
  bool _accessResolved = false;
  GoalFailure? _accessFailure;

  GoalListPhase _poolPhase = GoalListPhase.idle;
  GoalFailure? _poolFailure;
  final List<AdminGoal> _pool = <AdminGoal>[];

  /// 服务端已经消费到的下一条目标位置。
  ///
  /// 不能使用 `_pool.length`：上游若混入已归档记录，本地过滤后长度会小于
  /// 服务端已返回的条数，继续按本地长度取下一页会重复读取同一批服务端记录。
  int _poolNextOffset = 0;
  bool _poolHasMore = false;
  bool _poolLoadingMore = false;
  Future<void>? _poolLoadMoreInFlight;
  bool _poolRefreshing = false;
  int? _poolRefreshingEpoch;
  GoalFailure? _poolMoreFailure;
  GoalFailure? _poolReconcileFailure;
  int? _poolTotal;

  GoalListPhase _configPhase = GoalListPhase.idle;
  GoalFailure? _configFailure;
  List<String> _configSavedIds = <String>[];
  List<String> _draftIds = <String>[];
  bool _configSaving = false;
  bool _configRefreshing = false;
  int? _configRefreshingEpoch;
  bool _configRecoveryNeeded = false;
  GoalFailure? _configWriteFailure;
  GoalFailure? _configEditFailure;

  GoalFailure? _actionFailure;
  String? _actionFailureGoalId;
  GoalFailure? _archiveFailure;
  bool _creating = false;
  bool _archiving = false;
  final Set<String> _busyGoalIds = <String>{};

  // ---------------------------------------------------------------- 只读状态

  /// 当前查看者放行事实（已按职位裁剪）。未确认身份时为 unknown。
  AdminGoalAccess get access => _access;

  /// 是否已确认当前查看者的职位与放行事实。
  bool get accessResolved => _accessResolved;

  /// 身份/放行事实读取失败（不影响数据栏各自呈现真实状态）。
  GoalFailure? get accessFailure => _accessFailure;

  /// 是否可执行目标增改（新建/编辑原文/归档）与展示配置写入。
  bool get canEdit => _access.canEdit;

  /// 是否可编辑展示配置（拖动排序、移出、选择、保存）。与 [canEdit] 同源。
  bool get canConfigure => _access.canEdit;

  GoalListPhase get poolPhase => _poolPhase;
  GoalFailure? get poolFailure => _poolFailure;

  /// 目标池：界面标题统一为「目标池」，只含进行中目标。
  List<AdminGoal> get poolGoals => List<AdminGoal>.unmodifiable(_pool);
  bool get poolIsEmpty => _poolPhase == GoalListPhase.ready && _pool.isEmpty;
  bool get poolHasMore => _poolHasMore;
  bool get poolLoadingMore => _poolLoadingMore;
  bool get poolRefreshing => _poolRefreshing;
  GoalFailure? get poolMoreFailure => _poolMoreFailure;

  /// 写入已确认但列表未能重新读取（保留本地已确认结果并如实提示）。
  GoalFailure? get poolReconcileFailure => _poolReconcileFailure;
  int? get poolTotal => _poolTotal;

  GoalListPhase get configPhase => _configPhase;
  GoalFailure? get configFailure => _configFailure;

  /// 已保存的展示配置（服务端权威顺序）。
  List<AdminGoal> get configGoals => _resolve(_configSavedIds);

  /// 当前草稿顺序（含未保存的拖动/移出/新增）。
  List<AdminGoal> get configDraftGoals => _resolve(_draftIds);

  List<String> get configSavedIds => List<String>.unmodifiable(_configSavedIds);
  List<String> get configDraftIds => List<String>.unmodifiable(_draftIds);

  int get configSelectedCount => _draftIds.length;

  /// 展示配置是否有未保存修改。
  bool get configDirty => !listEquals(_draftIds, _configSavedIds);

  bool get configSaving => _configSaving;
  bool get configRefreshing => _configRefreshing;

  /// 保存/刷新等配置写入的失败（保存失败时草稿保留）。
  GoalFailure? get configWriteFailure => _configWriteFailure;

  /// 本地配置编辑被拒绝的原因（例如已达十条）。
  GoalFailure? get configEditFailure => _configEditFailure;

  /// 是否正在保存或归档：此时展示配置的草稿不再接受编辑，避免保存请求
  /// 发出后又改动草稿、成功回包把新改动覆盖掉。
  bool get configWriteBusy => _configSaving || _archiving;

  /// 展示配置草稿当前是否可编辑（有权限且没有配置写入在途）。
  bool get canMutateConfigDraft => canConfigure && !configWriteBusy;

  /// 保存失败后是否需要重新读取配置以取得新的乐观锁版本。
  bool get configRecoveryNeeded => _configRecoveryNeeded;

  /// 目标池是否有写入在途；刷新与分页在写入期间不发起，避免旧列表覆盖
  /// 刚确认的写入结果。
  bool get poolWriteBusy => _creating || _archiving || _busyGoalIds.isNotEmpty;

  /// 还能再加入几条（不自动补位，只反映剩余名额）。
  int get configSlots {
    final int left = maxConfigEntries - _draftIds.length;
    return left < 0 ? 0 : left;
  }

  bool get canAddMoreToConfig => canMutateConfigDraft && configSlots > 0;

  bool get creating => _creating;

  /// 某条目标是否有在途写入（编辑/归档）。
  bool isBusy(String goalId) => _busyGoalIds.contains(goalId);

  /// 最近一次写入动作的失败（新建/编辑/归档），成功时清空。
  GoalFailure? get actionFailure => _actionFailure;

  /// 失败所属目标（归档失败时为被归档目标 id；新建时为 null）。
  String? get actionFailureGoalId => _actionFailureGoalId;

  /// 归档动作的失败：目标池行内据此给出「归档失败、数据未变」的文字；重新尝试或成功即清空。
  GoalFailure? get archiveFailure => _archiveFailure;

  /// 是否已有一次成功的读取（用于「首屏只读一次」）。
  bool get hasLoaded => _loadedOnce;

  // ------------------------------------------------------------------ 读取

  /// 首次进入读取：身份/放行事实 + 两栏各自读取。
  ///
  /// 已加载过则复用，不重复请求；[force] 为真时重新读取。
  Future<void> load({bool force = false}) {
    if (_disposed) {
      return Future<void>.value();
    }
    if (_loadedOnce && !force) {
      return Future<void>.value();
    }
    final Future<void>? inFlight = _loadInFlight;
    if (inFlight != null) {
      return inFlight;
    }
    final Future<void> future = _runLoad();
    _loadInFlight = future;
    return future.whenComplete(() {
      if (identical(_loadInFlight, future)) {
        _loadInFlight = null;
      }
    });
  }

  Future<void> _runLoad() async {
    final int accessEpoch = ++_accessEpoch;
    final int poolEpoch = ++_poolEpoch;
    final int configEpoch = ++_configEpoch;
    _poolPhase = GoalListPhase.loading;
    _poolFailure = null;
    _configPhase = GoalListPhase.loading;
    _configFailure = null;
    _poolRefreshing = false;
    _poolRefreshingEpoch = null;
    _configRefreshing = false;
    _configRefreshingEpoch = null;
    _actionFailure = null;
    _actionFailureGoalId = null;
    _archiveFailure = null;
    _notify();

    AdminGoalAccess? loaded;
    try {
      final AdminGoalAccess raw = await repository.loadAccess();
      if (_accessStale(accessEpoch)) {
        return;
      }
      _access = GoalPermissionPolicy.effective(raw);
      _accessResolved = true;
      _accessFailure = null;
      loaded = _access;
    } catch (error) {
      if (_accessStale(accessEpoch)) {
        return;
      }
      _access = const AdminGoalAccess.unknown();
      _accessResolved = false;
      _accessFailure = GoalFailure.from(error);
    }

    if (loaded != null && !loaded.canView) {
      const GoalFailure denied = GoalFailure(
        GoalFailureKind.denied,
        '当前职位没有查看目标的权限',
      );
      _poolPhase = GoalListPhase.denied;
      _poolFailure = denied;
      _configPhase = GoalListPhase.denied;
      _configFailure = denied;
      _loadedOnce = true;
      _notify();
      return;
    }

    await Future.wait(<Future<void>>[
      _loadPool(poolEpoch),
      _loadConfig(configEpoch),
    ]);
    if (_disposed) {
      return;
    }
    _loadedOnce = true;
    _notify();
  }

  Future<void> _loadPool(int epoch) async {
    try {
      final GoalPage page = await repository.listOngoingGoals(
        offset: 0,
        limit: pageSize,
      );
      if (_poolStale(epoch)) {
        return;
      }
      // 目标池只列进行中目标：即使上游混入已归档记录也不呈现。
      final List<AdminGoal> ongoing = page.items
          .where((AdminGoal goal) => goal.isOngoing)
          .toList(growable: false);
      _cacheAll(ongoing);
      _pool
        ..clear()
        ..addAll(ongoing);
      _poolNextOffset = page.items.length;
      _poolHasMore = page.hasMore;
      _poolTotal = page.total;
      _poolFailure = null;
      _poolMoreFailure = null;
      _poolReconcileFailure = null;
      _poolPhase = GoalListPhase.ready;
    } catch (error) {
      if (_poolStale(epoch)) {
        return;
      }
      final GoalFailure failure = GoalFailure.from(error);
      _poolFailure = failure;
      _poolPhase = failure.isDenied
          ? GoalListPhase.denied
          : GoalListPhase.failed;
    }
    // 本栏一有结果就通知：另一栏仍在读取时也要各自呈现真实状态。
    _notify();
  }

  Future<void> _loadConfig(int epoch) async {
    try {
      final List<AdminGoal> saved = await repository.loadDisplayConfig();
      if (_configStale(epoch)) {
        return;
      }
      _applySavedConfig(saved, resetDraft: !configDirty);
      _configFailure = null;
      _configWriteFailure = null;
      _configEditFailure = null;
      _configRecoveryNeeded = false;
      _configPhase = GoalListPhase.ready;
    } catch (error) {
      if (_configStale(epoch)) {
        return;
      }
      final GoalFailure failure = GoalFailure.from(error);
      _configFailure = failure;
      _configPhase = failure.isDenied
          ? GoalListPhase.denied
          : GoalListPhase.failed;
    }
    // 同上：展示配置读取完成即呈现，不等目标池。
    _notify();
  }

  /// 目标池显式刷新：作废本栏在途旧响应；有旧内容时以轻量刷新呈现，不遮旧内容。
  Future<void> refreshPool() async {
    if (_disposed || _poolRefreshing || poolWriteBusy) {
      return;
    }
    final int epoch = ++_poolEpoch;
    final bool hadContent = _pool.isNotEmpty;
    if (!hadContent) {
      _poolPhase = GoalListPhase.loading;
    }
    _poolRefreshing = hadContent;
    _poolRefreshingEpoch = epoch;
    _poolFailure = null;
    _notify();
    try {
      await _loadPool(epoch);
    } finally {
      // 写入会推进世代号让在途刷新失效；失效的刷新也必须收掉自己的
      // 「正在刷新」标记，否则页面会永久停在刷新状态。
      if (_poolRefreshingEpoch == epoch) {
        _poolRefreshing = false;
        _poolRefreshingEpoch = null;
        _notify();
      }
    }
  }

  /// 展示配置显式刷新。
  ///
  /// 未保存草稿**不被覆盖**：本次重读若使配置顺序发生变化且用户仍有未保存修改，
  /// 如实提示「已在别处更新、修改已保留」；服务端顺序未变则不制造冲突提示。
  Future<void> refreshConfig() async {
    if (_disposed || _configRefreshing || configWriteBusy) {
      return;
    }
    final int epoch = ++_configEpoch;
    final bool hadContent = _configSavedIds.isNotEmpty || configDirty;
    if (!hadContent) {
      _configPhase = GoalListPhase.loading;
    }
    _configRefreshing = hadContent;
    _configRefreshingEpoch = epoch;
    _configFailure = null;
    _notify();
    final List<String> savedBefore = List<String>.from(_configSavedIds);
    final bool hadDraft = configDirty;
    try {
      await _loadConfig(epoch);
    } finally {
      if (_configRefreshingEpoch == epoch) {
        _configRefreshing = false;
        _configRefreshingEpoch = null;
      }
    }
    if (_configStale(epoch)) {
      _notify();
      return;
    }
    // 只有在「本次重读确实改动了配置」且「用户仍有未保存修改」时才提示已在别处更新：
    // 服务端顺序未变时不要制造冲突感。
    if (hadDraft && configDirty && !listEquals(savedBefore, _configSavedIds)) {
      _configWriteFailure = const GoalFailure(
        GoalFailureKind.conflict,
        '配置已在别处更新；你的未保存修改已保留，可保存或撤销',
      );
      _configRecoveryNeeded = false;
    }
    _notify();
  }

  /// 读取目标池下一页；失败保留已加载内容并给出可重试的失败文字。
  ///
  /// 同一时刻只有一个分页请求；[ensurePoolComplete] 会复用在途请求，避免
  /// 打开选择器时叠加第二次相同读取。
  Future<void> loadMorePool() {
    if (_disposed || !_poolHasMore || poolWriteBusy) {
      return Future<void>.value();
    }
    final Future<void>? inFlight = _poolLoadMoreInFlight;
    if (inFlight != null) {
      return inFlight;
    }
    final Future<void> future = _runLoadMorePool();
    _poolLoadMoreInFlight = future;
    return future.whenComplete(() {
      if (identical(_poolLoadMoreInFlight, future)) {
        _poolLoadMoreInFlight = null;
      }
    });
  }

  Future<void> _runLoadMorePool() async {
    final int offset = _poolNextOffset;
    _poolLoadingMore = true;
    _poolMoreFailure = null;
    _notify();
    final int epoch = _poolEpoch;
    try {
      final GoalPage page = await repository.listOngoingGoals(
        offset: offset,
        limit: pageSize,
      );
      if (_poolStale(epoch)) {
        return;
      }
      final Set<String> existing = <String>{
        for (final AdminGoal goal in _pool) goal.id,
      };
      final List<AdminGoal> added = <AdminGoal>[
        for (final AdminGoal goal in page.items)
          if (goal.isOngoing && existing.add(goal.id)) goal,
      ];
      _cacheAll(added);
      _pool.addAll(added);
      // 以服务端实际消费的条数推进；本地过滤不改变下一页位置。
      _poolNextOffset = offset + page.items.length;
      _poolHasMore = page.hasMore;
      _poolTotal = page.total ?? _poolTotal;
      if (page.hasMore && page.items.isEmpty) {
        _poolMoreFailure = const GoalFailure(
          GoalFailureKind.unexpected,
          '没有取得更多目标，请重新读取目标池',
        );
      }
    } catch (error) {
      if (_poolStale(epoch)) {
        return;
      }
      _poolMoreFailure = GoalFailure.from(error);
    } finally {
      _poolLoadingMore = false;
      _notify();
    }
  }

  /// 把目标池余下各页读完，供选择器展示完整候选。
  ///
  /// 读取失败时保留已加载内容并返回 false；调用方不应在候选不完整时打开
  /// 选择器，否则确认整批名单会把尚未加载的已选目标静默丢掉。
  Future<bool> ensurePoolComplete() async {
    if (_disposed || _poolPhase != GoalListPhase.ready || poolWriteBusy) {
      return false;
    }
    var guard = 0;
    while (_poolHasMore) {
      final int before = _poolNextOffset;
      await loadMorePool();
      if (_poolMoreFailure != null) {
        return false;
      }
      if (!_poolHasMore) {
        break;
      }
      if (_poolNextOffset <= before) {
        _poolMoreFailure = const GoalFailure(
          GoalFailureKind.unexpected,
          '没有取得更多目标，请重新读取目标池',
        );
        _notify();
        return false;
      }
      guard += 1;
      if (guard > 1000) {
        _poolMoreFailure = const GoalFailure(
          GoalFailureKind.unexpected,
          '目标数量异常，请重新读取目标池',
        );
        _notify();
        return false;
      }
    }
    return true;
  }

  // ------------------------------------------------------------------ 写入

  /// 新建目标。失败时返回 false，内容由调用方（表单）保留并展示 [actionFailure]。
  Future<bool> createGoal(String text) async {
    final String trimmed = text.trim();
    final String? invalid = GoalTextValidator.validate(trimmed);
    if (invalid != null) {
      _setActionFailure(
        GoalFailure(
          GoalFailureKind.validation,
          invalid,
          fieldErrors: <String, String>{'text': invalid},
        ),
        null,
      );
      return false;
    }
    final GoalFailure? denial = _writeDenial();
    if (denial != null) {
      _setActionFailure(denial, null);
      return false;
    }
    if (_creating) {
      return false;
    }
    if (_busyGoalIds.isNotEmpty || _archiving) {
      _setActionFailure(
        const GoalFailure(GoalFailureKind.validation, '有目标正在处理，请稍候再试'),
        null,
      );
      return false;
    }
    _creating = true;
    _setActionFailure(null, null);
    final int poolEpoch = ++_poolEpoch;
    try {
      final AdminGoal created = await repository.createGoal(trimmed);
      if (_disposed) {
        return false;
      }
      _cacheAll(<AdminGoal>[created]);
      if (created.isOngoing &&
          !_pool.any((AdminGoal goal) => goal.id == created.id)) {
        final int previousTotal = _poolTotal ?? _pool.length;
        _pool.add(created);
        _poolTotal = previousTotal + 1;
      }
      await _reconcilePool(poolEpoch);
      return true;
    } catch (error) {
      if (_disposed) {
        return false;
      }
      _actionFailure = GoalFailure.from(error);
      return false;
    } finally {
      _creating = false;
      _notify();
    }
  }

  /// 编辑目标原文。失败时不改变既有内容与顺序，由表单保留输入。
  Future<bool> updateGoalText({
    required String goalId,
    required String text,
  }) async {
    final String trimmed = text.trim();
    final String? invalid = GoalTextValidator.validate(trimmed);
    if (invalid != null) {
      _setActionFailure(
        GoalFailure(
          GoalFailureKind.validation,
          invalid,
          fieldErrors: <String, String>{'text': invalid},
        ),
        goalId,
      );
      return false;
    }
    final GoalFailure? denial = _writeDenial();
    if (denial != null) {
      _setActionFailure(denial, goalId);
      return false;
    }
    if (_creating || _archiving || _busyGoalIds.isNotEmpty) {
      _setActionFailure(
        const GoalFailure(GoalFailureKind.validation, '有目标正在处理，请稍候再试'),
        goalId,
      );
      return false;
    }
    _busyGoalIds.add(goalId);
    _setActionFailure(null, goalId);
    final int poolEpoch = ++_poolEpoch;
    try {
      final AdminGoal updated = await repository.updateGoalText(
        goalId: goalId,
        text: trimmed,
      );
      if (_disposed) {
        return false;
      }
      _cacheAll(<AdminGoal>[updated]);
      final int index = _pool.indexWhere((AdminGoal goal) => goal.id == goalId);
      if (index >= 0) {
        if (updated.isOngoing) {
          _pool[index] = updated;
        } else {
          _pool.removeAt(index);
        }
      }
      await _reconcilePool(poolEpoch);
      return true;
    } catch (error) {
      if (_disposed) {
        return false;
      }
      _actionFailure = GoalFailure.from(error);
      return false;
    } finally {
      _busyGoalIds.remove(goalId);
      _notify();
    }
  }

  /// 归档进行中目标。
  ///
  /// 服务端在同一个事务里归档目标并从公司十大目标配置移除它（乐观锁版本）；
  /// 页面以服务端返回的权威配置收敛，后续条目整体前移，不自动补位。
  /// 失败时目标池与展示配置都保持不变。
  Future<bool> archiveGoal(String goalId) async {
    final GoalFailure? denial = _writeDenial();
    if (denial != null) {
      _setActionFailure(denial, goalId);
      return false;
    }
    if (_configSaving) {
      const GoalFailure failure = GoalFailure(
        GoalFailureKind.validation,
        '展示配置正在保存，请稍候再归档',
      );
      _archiveFailure = failure;
      _setActionFailure(failure, goalId);
      return false;
    }
    if (_creating || _archiving || _busyGoalIds.isNotEmpty) {
      _setActionFailure(
        const GoalFailure(GoalFailureKind.validation, '有目标正在处理，请稍候再试'),
        goalId,
      );
      return false;
    }
    _busyGoalIds.add(goalId);
    _archiving = true;
    _setActionFailure(null, goalId);
    _archiveFailure = null;
    final int poolEpoch = ++_poolEpoch;
    ++_configEpoch; // 归档写入展示配置：作废更早的配置读取
    try {
      final GoalArchiveOutcome outcome = await repository.archiveGoal(
        goalId: goalId,
      );
      if (_disposed) {
        return false;
      }
      final bool keepDraft = configDirty;
      _cacheAll(<AdminGoal>[outcome.archivedGoal]);
      final bool removedFromPool = _pool.any(
        (AdminGoal goal) => goal.id == goalId,
      );
      _pool.removeWhere((AdminGoal goal) => goal.id == goalId);
      // 服务端列表因归档整体前移一位；若后续重读失败，分页应从调整后的
      // 位置继续，不能跳过后一条。
      if (removedFromPool && _poolNextOffset > 0) {
        _poolNextOffset -= 1;
      }
      final int? total = _poolTotal;
      if (total != null && total > 0) {
        _poolTotal = total - 1;
      }
      // 状态变更与配置变更来自同一次提交，本地据此一致收敛。用户若在归档
      // 期间仍有未保存的展示草稿，只剔除已归档目标并保留其余修改。
      _applySavedConfig(outcome.displayConfig, resetDraft: !keepDraft);
      if (keepDraft) {
        _draftIds = <String>[
          for (final String id in _draftIds)
            if (id != goalId) id,
        ];
      }
      _configWriteFailure = null;
      _configEditFailure = null;
      _configRecoveryNeeded = false;
      _archiveFailure = null;
      await _reconcilePool(poolEpoch);
      return true;
    } catch (error) {
      if (_disposed) {
        return false;
      }
      final GoalFailure failure = GoalFailure.from(error);
      // 归档失败：目标池与展示配置整体不变，行内如实提示。
      _archiveFailure = failure;
      _setActionFailure(failure, goalId);
      return false;
    } finally {
      _archiving = false;
      _busyGoalIds.remove(goalId);
      _notify();
    }
  }

  // -------------------------------------------------------------- 展示配置

  /// 把进行中目标加入展示配置草稿（追加到末尾）。已达十条或不在进行中返回 false。
  bool addToConfig(String goalId) {
    if (!canConfigure) {
      _setConfigEditFailure(_configDeniedFailure);
      return false;
    }
    if (configWriteBusy) {
      _setConfigEditFailure(_configDraftLockedFailure);
      return false;
    }
    final AdminGoal? goal = _goalCache[goalId];
    if (goal == null || !goal.isOngoing) {
      _setConfigEditFailure(
        const GoalFailure(GoalFailureKind.validation, '只能把进行中的目标加入公司十大目标'),
      );
      return false;
    }
    if (_draftIds.contains(goalId)) {
      return true;
    }
    if (_draftIds.length >= maxConfigEntries) {
      _setConfigEditFailure(
        const GoalFailure(GoalFailureKind.validation, '公司十大目标最多十条，请先移出一条再添加'),
      );
      return false;
    }
    _draftIds = <String>[..._draftIds, goalId];
    _setConfigEditFailure(null);
    return true;
  }

  /// 从展示配置移出：只移出配置，后续条目紧凑前移，不删除、不归档、不补位。
  bool removeFromConfig(String goalId) {
    if (!canConfigure) {
      _setConfigEditFailure(_configDeniedFailure);
      return false;
    }
    if (configWriteBusy) {
      _setConfigEditFailure(_configDraftLockedFailure);
      return false;
    }
    if (!_draftIds.contains(goalId)) {
      return false;
    }
    _draftIds = GoalDisplayConfigPolicy.without(_draftIds, goalId);
    _setConfigEditFailure(null);
    return true;
  }

  /// 选择器确认：整批替换草稿名单。超过十条、含重复未去重或非进行中目标一律拒绝。
  bool applyConfigSelection(List<String> goalIds) {
    if (!canConfigure) {
      _setConfigEditFailure(_configDeniedFailure);
      return false;
    }
    if (configWriteBusy) {
      _setConfigEditFailure(_configDraftLockedFailure);
      return false;
    }
    final List<String> unique = <String>[];
    for (final String id in goalIds) {
      if (!unique.contains(id)) {
        unique.add(id);
      }
    }
    if (unique.length > maxConfigEntries) {
      _setConfigEditFailure(
        const GoalFailure(GoalFailureKind.validation, '公司十大目标最多十条'),
      );
      return false;
    }
    for (final String id in unique) {
      if (_goalCache[id]?.isOngoing != true) {
        _setConfigEditFailure(
          const GoalFailure(GoalFailureKind.validation, '只能选择进行中的目标'),
        );
        return false;
      }
    }
    _draftIds = unique;
    _setConfigEditFailure(null);
    return true;
  }

  /// 拖动落点排序：把 [from] 移到 [to]。
  bool moveConfigEntry(int from, int to) {
    if (!canConfigure) {
      _setConfigEditFailure(_configDeniedFailure);
      return false;
    }
    if (configWriteBusy) {
      _setConfigEditFailure(_configDraftLockedFailure);
      return false;
    }
    final List<String>? reordered = GoalDisplayConfigPolicy.reorder(
      _draftIds,
      from,
      to,
    );
    if (reordered == null) {
      return false;
    }
    _draftIds = reordered;
    _setConfigEditFailure(null);
    return true;
  }

  /// 键盘/辅助技术等价重排：把第 [index] 条上移或下移 [delta] 位。
  bool moveConfigEntryBy(int index, int delta) =>
      moveConfigEntry(index, index + delta);

  /// 撤销未保存修改，回到服务端已保存顺序。
  void revertConfigDraft() {
    if (configWriteBusy) {
      return;
    }
    _configEditFailure = null;
    _configWriteFailure = null;
    _configRecoveryNeeded = false;
    _setDraft(_configSavedIds);
  }

  /// 保存展示配置。失败时保留草稿并返回 false。
  Future<bool> saveConfig() async {
    if (!canConfigure) {
      _setConfigEditFailure(_configDeniedFailure);
      return false;
    }
    if (_archiving) {
      _setConfigWriteFailure(
        const GoalFailure(GoalFailureKind.validation, '正在归档目标，请稍候再保存'),
      );
      return false;
    }
    if (!configDirty || _configSaving) {
      return !_configSaving;
    }
    final List<String> ids = List<String>.from(_draftIds);
    if (!GoalDisplayConfigPolicy.isValidSelection(ids)) {
      _setConfigEditFailure(
        const GoalFailure(GoalFailureKind.validation, '公司十大目标最多十条且不能重复'),
      );
      return false;
    }
    _configSaving = true;
    _configRecoveryNeeded = false;
    _setConfigWriteFailure(null);
    ++_configEpoch; // 作废更早的配置读取，避免旧回包覆盖本次保存
    try {
      final List<AdminGoal> saved = await repository.saveDisplayConfig(ids);
      if (_disposed) {
        return false;
      }
      _applySavedConfig(saved, resetDraft: true);
      _configWriteFailure = null;
      _configRecoveryNeeded = false;
      _configEditFailure = null;
      return true;
    } catch (error) {
      if (_disposed) {
        return false;
      }
      // 保存失败保留修改，并明确提示未保存。版本冲突必须重新读取配置取得
      // 新的 revision 后才能再保存；直接重试会继续冲突。
      final GoalFailure failure = GoalFailure.from(error);
      _configWriteFailure = failure;
      _configRecoveryNeeded = failure.kind == GoalFailureKind.conflict;
      return false;
    } finally {
      _configSaving = false;
      _notify();
    }
  }

  void clearActionFailure() {
    if (_actionFailure == null &&
        _actionFailureGoalId == null &&
        _archiveFailure == null) {
      return;
    }
    _actionFailure = null;
    _actionFailureGoalId = null;
    _archiveFailure = null;
    _notify();
  }

  void clearConfigWriteFailure() {
    if (_configWriteFailure == null && !_configRecoveryNeeded) {
      return;
    }
    _configWriteFailure = null;
    _configRecoveryNeeded = false;
    _notify();
  }

  void clearConfigEditFailure() {
    if (_configEditFailure == null) {
      return;
    }
    _configEditFailure = null;
    _notify();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  // ------------------------------------------------------------------ 内部

  bool _accessStale(int epoch) => _disposed || epoch != _accessEpoch;

  bool _poolStale(int epoch) => _disposed || epoch != _poolEpoch;

  bool _configStale(int epoch) => _disposed || epoch != _configEpoch;

  void _notify() {
    if (_disposed) {
      return;
    }
    notifyListeners();
  }

  void _cacheAll(Iterable<AdminGoal> goals) {
    for (final AdminGoal goal in goals) {
      _goalCache[goal.id] = goal;
    }
  }

  List<AdminGoal> _resolve(List<String> ids) {
    return <AdminGoal>[
      for (final String id in ids)
        if (_goalCache[id] != null) _goalCache[id]!,
    ];
  }

  void _setDraft(List<String> ids) {
    _draftIds = List<String>.from(ids);
    _notify();
  }

  void _setActionFailure(GoalFailure? failure, String? goalId) {
    _actionFailure = failure;
    _actionFailureGoalId = failure == null ? null : goalId;
    _notify();
  }

  void _setConfigEditFailure(GoalFailure? failure) {
    _configEditFailure = failure;
    _notify();
  }

  void _setConfigWriteFailure(GoalFailure? failure) {
    _configWriteFailure = failure;
    _notify();
  }

  GoalFailure? _writeDenial() => canEdit ? null : _writeDeniedFailure;

  /// 把服务端给出的权威配置收敛到本地；未保存草稿按 [resetDraft] 决定是否保留。
  void _applySavedConfig(List<AdminGoal> saved, {required bool resetDraft}) {
    final Set<String> seen = <String>{};
    final List<AdminGoal> canonical = <AdminGoal>[];
    for (final AdminGoal goal in saved) {
      if (!goal.isOngoing || !seen.add(goal.id)) {
        continue;
      }
      canonical.add(goal);
      if (canonical.length == maxConfigEntries) {
        break;
      }
    }
    _cacheAll(canonical);
    _configSavedIds = <String>[for (final AdminGoal goal in canonical) goal.id];
    if (resetDraft) {
      _draftIds = List<String>.from(_configSavedIds);
      return;
    }
    // 保留草稿：只剔除已确认不再是进行中的条目，紧凑前移，不补位。
    _draftIds = <String>[
      for (final String id in _draftIds)
        if (!_knownNonOngoing(id)) id,
    ];
  }

  bool _knownNonOngoing(String id) {
    final AdminGoal? goal = _goalCache[id];
    return goal != null && !goal.isOngoing;
  }

  /// 写入成功后按服务端重新读取目标池（顺序与计数以服务端为准）。
  ///
  /// 重新读取失败时保留已确认的本地结果，并把「未能刷新」如实记录下来，
  /// 不把失败伪装成成功，也不丢弃已确认的变更。
  Future<void> _reconcilePool(int epoch) async {
    // 刷新已加载窗口，而不是只取第一页：服务端已消费的位置和本地已确认的
    // 条目都可能大于当前本地过滤后的长度（例如上游混入已归档记录、刚新建
    // 目标）。每次最多取 100 条，避免把已加载窗口压成一个超限 size。
    int desired = pageSize;
    if (_poolNextOffset > desired) {
      desired = _poolNextOffset;
    }
    if (_pool.length > desired) {
      desired = _pool.length;
    }
    if (desired < 1) {
      desired = 1;
    }

    final List<AdminGoal> refreshed = <AdminGoal>[];
    final Set<String> seenIds = <String>{};
    int consumed = 0;
    bool hasMore = false;
    int? total;
    try {
      while (true) {
        final int remaining = desired - consumed;
        final int limit = remaining > 100
            ? 100
            : (remaining < 1 ? 1 : remaining);
        final GoalPage page = await repository.listOngoingGoals(
          offset: consumed,
          limit: limit,
        );
        if (_poolStale(epoch)) {
          return;
        }
        total = page.total ?? total;
        hasMore = page.hasMore;
        for (final AdminGoal goal in page.items) {
          if (goal.isOngoing && seenIds.add(goal.id)) {
            refreshed.add(goal);
          }
        }
        // 以服务端实际返回的条数推进；本地过滤与去重不改变下一页位置。
        consumed += page.items.length;
        if (!page.hasMore || consumed >= desired || page.items.isEmpty) {
          break;
        }
      }
      if (_poolStale(epoch)) {
        return;
      }
      _cacheAll(refreshed);
      _pool
        ..clear()
        ..addAll(refreshed);
      _poolNextOffset = consumed;
      _poolHasMore = hasMore;
      _poolTotal = total;
      _poolFailure = null;
      _poolMoreFailure = null;
      _poolReconcileFailure = null;
      _poolPhase = GoalListPhase.ready;
    } catch (error) {
      if (_poolStale(epoch)) {
        return;
      }
      _poolReconcileFailure = GoalFailure.from(error);
    }
  }
}
