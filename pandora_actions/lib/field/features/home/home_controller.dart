/// 主页四格的读取状态与协调逻辑（可独立测试的控制器）。
///
/// 设计要点（对应规格「四格分别呈现读取状态且不互相替代」与
/// `frontend--design-language` 的刷新合同）：
///
/// * 四格各有自己的状态与世代号：一格失败不影响其他格，重试只作用于该格；
/// * 同一格同一时刻只有一次在途读取（同键合并，不叠加并发）；
/// * 迟到响应（超时后回包、切走后才回包）一律丢弃，不回写、不留常驻加载态；
/// * 刷新失败且已有有效数据时**保留旧内容**并标记本次失败，不把旧数据标为已更新；
/// * 不可见时不发起请求；加载中离开可见范围按真实原因结束「进行中」。
///
/// 本文件不依赖 `core/ui` 的控件，因此控制器可以在没有 Flutter 控件树的纯 Dart
/// 测试里断言全部状态与边界。`frontend--design-language` 的 `LoadCoordinator`
/// （`core/ui/load_coordinator.dart`）已发布；本页保留自己的同键合并/世代作废/超时，
/// 以便四格各自独立地断言边界，后续可替换为共用实现，页面对外构造签名不变
/// （见 contracts/frontend--field-home.md 的 Pending decisions）。
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:pandora_actions/core/ui/task_status.dart';

import 'home_models.dart';
import 'home_repository.dart';

/// 单个板块的读取状态。
///
/// `empty` 与 `failed` 是两种不同状态：前者是成功的空结果，后者是读取失败，
/// 页面必须分别呈现（规格「空结果与失败可区分」）。
enum HomeSectionStatus {
  /// 尚未读取（首次进入前、或加载中被切走且无数据）。
  idle,

  /// 首次读取进行中（无数据）。
  loading,

  /// 已有有效数据。
  ready,

  /// 读取成功但结果为空（真实空态）。
  empty,

  /// 读取失败且没有可读数据。
  failed,

  /// 读取被拒绝（没有访问权限）。
  denied,
}

/// 单个板块的状态快照。
@immutable
class HomeSectionState<T> {
  const HomeSectionState({
    required this.id,
    this.status = HomeSectionStatus.idle,
    this.items = const <Never>[],
    this.errorMessage,
    this.failureKind,
    this.errorCode,
    this.errorCause,
    this.isRefreshing = false,
    this.refreshFailed = false,
  });

  /// 该状态属于哪一格。
  final HomeSectionId id;

  /// 读取状态。
  final HomeSectionStatus status;

  /// 已读到的条目（失败时保留上一次的有效内容）。
  final List<T> items;

  /// **面向用户**的失败说明（`status == failed/denied` 或 [refreshFailed] 时必填）：
  /// 页面只显示这一条，内容必须是普通用户能懂的一句话。
  final String? errorMessage;

  /// 失败类别，供页面区分权限与其他失败。
  final HomeFailureKind? failureKind;

  /// 稳定错误码：**诊断用**（日志、测试断言），不渲染到页面。
  final String? errorCode;

  /// 原始异常或技术细节：**诊断用**（日志、测试断言），不渲染到页面。
  final Object? errorCause;

  /// 有旧数据、本轮刷新仍在进行中（不遮旧内容）。
  final bool isRefreshing;

  /// 有旧数据、本轮刷新失败：旧内容仍可读，且明确标识本次失败。
  final bool refreshFailed;

  bool get hasItems => items.isNotEmpty;

  bool get isLoading => status == HomeSectionStatus.loading;

  /// 该格是否处于「进行中」（首取或无数据的刷新）。
  bool get isBusy => isLoading || isRefreshing;

  HomeSectionState<T> copyWith({
    HomeSectionStatus? status,
    List<T>? items,
    String? errorMessage,
    HomeFailureKind? failureKind,
    String? errorCode,
    Object? errorCause,
    bool? isRefreshing,
    bool? refreshFailed,
    bool clearError = false,
  }) {
    return HomeSectionState<T>(
      id: id,
      status: status ?? this.status,
      items: items ?? this.items,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      failureKind: clearError ? null : (failureKind ?? this.failureKind),
      errorCode: clearError ? null : (errorCode ?? this.errorCode),
      errorCause: clearError ? null : (errorCause ?? this.errorCause),
      isRefreshing: isRefreshing ?? this.isRefreshing,
      refreshFailed: refreshFailed ?? this.refreshFailed,
    );
  }

  @override
  String toString() =>
      'HomeSectionState(${id.name}, ${status.name}, ${items.length} 条'
      '${refreshFailed ? ', 本次刷新失败' : ''}'
      '${errorMessage == null ? '' : ', $errorMessage'}'
      '${errorCode == null ? '' : ' [$errorCode]'})';
}

/// 主页四格的控制器。
///
/// 每格独立：`load`/`retry` 只作用于指定格；`refreshAll` 让四格各起一轮读取，
/// 任一格失败都保留它自己已有的有效内容。
class FieldHomeController extends ChangeNotifier {
  FieldHomeController({
    required this.repository,
    FieldHomeClock? clock,
    this.timeout = const Duration(seconds: 10),
    this.maxItemsPerSection = 10,
  }) : clock = clock ?? FieldHomeClock.configured() {
    _lastVisibleBusinessDay = this.clock.businessToday();
    // 槽位的运行时依赖收敛成一个参数（仓库、超时、可见性、通知），
    // 槽位因此不必反向依赖控制器的公开成员，也不会出现「参数只赋给字段」的写法。
    final _SlotHost host = _SlotHost(
      repository: () => repository,
      timeout: () => timeout,
      isVisible: () => _visible,
      isDisposed: () => _disposed,
      notify: _notify,
    );
    _slots = <_SlotBase>[
      _Slot<HomeGoalSummary, HomeGoalSummary>(
        host: host,
        id: HomeSectionId.companyGoals,
        fetch: (FieldHomeRepository r) => r.loadCompanyGoals(),
        // 只展示管理端配置的**进行中**目标：已归档或被移出的条目从列表移除，
        // 后续条目整体前移，也不自动选择其他目标补足。
        build: (List<HomeGoalSummary> raw) => raw
            .where((HomeGoalSummary goal) => goal.isOngoing)
            .take(maxItemsPerSection)
            .toList(growable: false),
      ),
      _Slot<HomeTaskSummary, HomeTaskSummary>(
        host: host,
        id: HomeSectionId.companyTasks,
        // 专用 upcoming-home 端点已在同一 SQL 内先过滤进行中/今天或未来，
        // 再按截止时间升序、id 兜底并 limit 十条；页面只做防御性过滤与截断，
        // 不重排服务端顺序。
        fetch: (FieldHomeRepository r) => r.loadCompanyTopTasks(),
        build: (List<HomeTaskSummary> raw) => _upcomingTasks(raw),
      ),
      _Slot<HomeTaskSummary, HomeTaskSummary>(
        host: host,
        id: HomeSectionId.myRelatedTasks,
        // 读取本人保存的 personal-top 手选名单；服务端按 displayOrder 返回，
        // 页面保持该顺序，仅保留进行中，不补位、不改用自动排序的关联任务。
        fetch: (FieldHomeRepository r) => r.loadMyRelatedTasks(),
        build: (List<HomeTaskSummary> raw) => _personalTopTasks(raw),
      ),
      _Slot<HomeJournalSummary, HomeJournalSummary>(
        host: host,
        id: HomeSectionId.recentJournals,
        fetch: (FieldHomeRepository r) => r.loadRecentJournals(),
        build: (List<HomeJournalSummary> raw) => _todayJournal(raw),
      ),
    ];
  }

  /// 数据读取端口。未连接真实后端时是 [UnconnectedFieldHomeRepository]。
  final FieldHomeRepository repository;

  /// 业务时钟（东八区业务日），决定日志格的日期范围。
  final FieldHomeClock clock;

  /// 单次读取的有限超时；达到即按失败处理，迟到响应丢弃。
  final Duration timeout;

  /// 每格最多展示的条目数（规格确认的十条上限）。
  final int maxItemsPerSection;

  /// 右下只展示今天的一条日志。
  static const int maxJournalItems = 1;

  late final List<_SlotBase> _slots;

  bool _visible = true;
  bool _disposed = false;
  bool _refreshing = false;

  /// 上次进入可见范围时的业务日；跨天后切回会强制重读两个“今天相关”区。
  late DateTime _lastVisibleBusinessDay;

  _Slot<HomeGoalSummary, HomeGoalSummary> get _goals =>
      _slots[0] as _Slot<HomeGoalSummary, HomeGoalSummary>;

  _Slot<HomeTaskSummary, HomeTaskSummary> get _companyTasks =>
      _slots[1] as _Slot<HomeTaskSummary, HomeTaskSummary>;

  _Slot<HomeTaskSummary, HomeTaskSummary> get _relatedTasks =>
      _slots[2] as _Slot<HomeTaskSummary, HomeTaskSummary>;

  _Slot<HomeJournalSummary, HomeJournalSummary> get _journals =>
      _slots[3] as _Slot<HomeJournalSummary, HomeJournalSummary>;

  /// 左上：公司十大目标（管理端配置）。
  HomeSectionState<HomeGoalSummary> get companyGoals => _goals.state;

  /// 右上：本人有效关联、仅进行中、今天或未来到期的最近任务（自动）。
  HomeSectionState<HomeTaskSummary> get companyTasks => _companyTasks.state;

  /// 左下：本人保存的「个人十大任务」手选名单，保持服务端展示顺序；
  /// 只展示进行中条目，不足十条保留实际条数，不补位。
  HomeSectionState<HomeTaskSummary> get myRelatedTasks => _relatedTasks.state;

  /// 右下：本人今天的单条日志。
  HomeSectionState<HomeJournalSummary> get recentJournals => _journals.state;

  /// 按标识取状态（供页面统一渲染）。
  HomeSectionState<Object?> stateOf(HomeSectionId id) => _slotOf(id).state;

  /// 是否正在执行一次下拉刷新（四格分别读取，共用一个手势）。
  bool get isRefreshing => _refreshing;

  /// 页面当前是否在可见范围内。
  bool get isVisible => _visible;

  /// 控制器是否已销毁（在途响应一律丢弃）。
  bool get isDisposed => _disposed;

  /// 首屏读取：四格各自最多一次；已加载过的格复用既有内容，不重复请求。
  Future<void> loadAllIfNeeded() async {
    if (!_visible || _disposed) return;
    await Future.wait<void>(_slots.map((_SlotBase slot) => slot.beginRead()));
  }

  /// 单格读取：已加载过（有数据或已确认空）的格复用既有结果，不重复请求。
  Future<void> load(HomeSectionId id) => _slotOf(id).beginRead();

  /// 失败重试：只影响该格，其他格的内容与位置不变。
  Future<void> retry(HomeSectionId id) {
    if (!_visible || _disposed) return Future<void>.value();
    return _slotOf(id).beginRead(force: true);
  }

  /// 下拉刷新：四格分别重新读取，作废上一轮；失败时保留旧数据并标识本次失败。
  Future<void> refreshAll() async {
    if (!_visible || _disposed) return;
    _refreshing = true;
    _notify();
    try {
      await Future.wait<void>(
        _slots.map((_SlotBase slot) => slot.beginRead(force: true)),
      );
    } finally {
      _refreshing = false;
      _notify();
    }
  }

  /// 页面可见性变化（由 `FieldPageVisibilityScope` 驱动）。
  ///
  /// 不可见：作废在途读取、结束「进行中」，不留常驻加载态；
  /// 可见：除左下外，已有数据的格复用，未加载的格最多读取一次。
  /// 左下个人十大任务可能刚在其他页面被保存，因此每次重新可见都强制重读一次，
  /// 保证保存后切回首页能看到新名单与顺序。
  void setVisible(bool visible, {HomeSectionId? only}) {
    if (_disposed || _visible == visible) return;
    _visible = visible;
    if (!visible) {
      for (final _SlotBase slot in _slots) {
        // 作废本轮：代数递增使迟到响应被丢弃，并解除在途占位，
        // 使切回时能起一轮新的读取（而不是永远复用那次的旧 Future）。
        slot.invalidate();
        slot.endBusyOnHide();
        slot.inFlight = null;
      }
      _refreshing = false;
      _notify();
      return;
    }
    if (only != null) {
      unawaited(_slotOf(only).beginRead(force: true));
      return;
    }
    // 跨天后切回：右上“今天/未来”与右下“今天”都可能过期，强制重读；
    // 左上口径不变，仍复用已有内容；左下始终重读，见方法说明。
    final DateTime today = clock.businessToday();
    final bool dayChanged =
        FieldHomeClock.dayIndex(today) !=
        FieldHomeClock.dayIndex(_lastVisibleBusinessDay);
    _lastVisibleBusinessDay = today;
    if (dayChanged) {
      unawaited(_companyTasks.beginRead(force: true));
      unawaited(_journals.beginRead(force: true));
    }
    // 个人十大任务可能刚在其他页面保存；切回首页必须重新读取，不能继续用旧名单。
    unawaited(_relatedTasks.beginRead(force: true));
    unawaited(loadAllIfNeeded());
  }

  /// 等待当前全部在途读取结束（测试与集成用；不发起新请求）。
  Future<void> get settled async {
    while (_slots.any((_SlotBase slot) => slot.inFlight != null)) {
      final List<Future<void>> pending = <Future<void>>[
        for (final _SlotBase slot in _slots)
          if (slot.inFlight != null) slot.inFlight!,
      ];
      await Future.wait<void>(pending);
    }
  }

  @override
  void dispose() {
    _disposed = true;
    for (final _SlotBase slot in _slots) {
      slot.invalidate();
      slot.inFlight = null;
    }
    super.dispose();
  }

  // ---------------------------------------------------------------- 内部实现

  void _notify() {
    if (_disposed) return;
    notifyListeners();
  }

  _SlotBase _slotOf(HomeSectionId id) {
    switch (id) {
      case HomeSectionId.companyGoals:
        return _goals;
      case HomeSectionId.companyTasks:
        return _companyTasks;
      case HomeSectionId.myRelatedTasks:
        return _relatedTasks;
      case HomeSectionId.recentJournals:
        return _journals;
    }
  }

  /// 右上：只保留进行中且截止日为今天或未来的任务，最多十条；保持服务端顺序。
  /// 后端已在取十条前完成同样的过滤；这里的防御性过滤只保证页面不展示其它状态。
  List<HomeTaskSummary> _upcomingTasks(List<HomeTaskSummary> raw) {
    final int today = FieldHomeClock.dayIndex(clock.businessToday());
    return raw
        .where((HomeTaskSummary task) {
          if (task.status != TaskStatus.ongoing) return false;
          final DateTime? dueAt = task.dueAt;
          return dueAt != null && FieldHomeClock.dayIndex(dueAt) >= today;
        })
        .take(maxItemsPerSection)
        .toList(growable: false);
  }

  /// 左下：保持 personal-top 的服务端展示顺序，仅保留进行中；不补位。
  List<HomeTaskSummary> _personalTopTasks(List<HomeTaskSummary> raw) {
    return raw
        .where((HomeTaskSummary task) => task.status == TaskStatus.ongoing)
        .take(maxItemsPerSection)
        .toList(growable: false);
  }

  /// 右下：只保留业务日为今天的日志，且只展示一条；历史不补位。
  List<HomeJournalSummary> _todayJournal(List<HomeJournalSummary> raw) {
    final int today = FieldHomeClock.dayIndex(clock.businessToday());
    return raw
        .where(
          (HomeJournalSummary entry) =>
              FieldHomeClock.dayIndex(entry.businessDate) == today,
        )
        .take(maxJournalItems)
        .toList(growable: false);
  }
}

/// 单格运行时状态的公共面：不需要知道条目类型即可作废与结束「进行中」。
abstract class _SlotBase {
  HomeSectionId get id;

  HomeSectionStatus get status;

  /// 未类型化的状态快照（供页面统一渲染）。
  HomeSectionState<Object?> get state;

  int epoch = 0;

  Future<void>? inFlight;

  void invalidate() => epoch++;

  /// 离开可见范围：把「进行中」按真实情况结束。
  void endBusyOnHide();

  /// 起一轮读取：`force == false` 时已加载的格直接复用；在途则合并为同一次。
  Future<void> beginRead({bool force = false});
}

/// 槽位的运行时依赖（仓库、超时、可见性、通知）。
///
/// 收敛成一个参数有两个好处：槽位不反向依赖控制器的公开成员；
/// 控制器构造槽位时也不必把每个依赖各写一遍（那种写法会被
/// `prefer_initializing_formals` 判为可用初始化形参）。
class _SlotHost {
  const _SlotHost({
    required this.repository,
    required this.timeout,
    required this.isVisible,
    required this.isDisposed,
    required this.notify,
  });

  /// 当前生效的读取端口（仓库实例可被页面替换）。
  final FieldHomeRepository Function() repository;

  /// 单次读取的有限超时。
  final Duration Function() timeout;

  /// 页面当前是否在可见范围内。
  final bool Function() isVisible;

  /// 控制器是否已销毁。
  final bool Function() isDisposed;

  /// 状态变化通知（转发给 `ChangeNotifier`）。
  final void Function() notify;
}

/// 一格的读取槽：`TRaw` 是**到达形状**（端口返回什么），
/// `TView` 是**呈现形状**（页面要展示什么）。
///
/// 右上与左下当前都直接到达任务摘要，但仍保留两个类型参数：槽位是四区共用
/// 的通用机制，未来其他格若需要「配置项 → 摘要」映射时不必再改机制。
class _Slot<TRaw, TView> extends _SlotBase {
  _Slot({
    required this.host,
    required this.id,
    required this.fetch,
    required this.build,
  }) : state = HomeSectionState<TView>(id: id);

  final _SlotHost host;

  @override
  final HomeSectionId id;

  /// 真实读取动作（真实适配器或测试替身），返回到达形状。
  final Future<List<TRaw>> Function(FieldHomeRepository repository) fetch;

  /// 展示规则（过滤/映射/顺序/上限），不包含任何服务端排序的重新实现。
  final List<TView> Function(List<TRaw> raw) build;

  @override
  HomeSectionState<TView> state;

  @override
  HomeSectionStatus get status => state.status;

  @override
  void endBusyOnHide() {
    if (state.isBusy) {
      state = state.copyWith(
        status: state.hasItems ? state.status : HomeSectionStatus.idle,
        isRefreshing: false,
      );
    }
  }

  @override
  Future<void> beginRead({bool force = false}) {
    final Future<void>? inFlight = this.inFlight;
    // 同一数据源不叠加并发：切回与下拉同时发生时合并为一次有效读取。
    if (inFlight != null) return inFlight;
    if (!force &&
        (state.status == HomeSectionStatus.ready ||
            state.status == HomeSectionStatus.empty)) {
      return Future<void>.value();
    }
    if (!host.isVisible() || host.isDisposed()) return Future<void>.value();

    epoch++;
    final int round = epoch;
    final HomeSectionState<TView> previous = state;
    final bool keepContent = previous.hasItems;
    state = previous.copyWith(
      status: keepContent ? previous.status : HomeSectionStatus.loading,
      isRefreshing: keepContent,
      refreshFailed: false,
      clearError: true,
    );
    host.notify();

    late final Future<void> future;
    future = _run(round).whenComplete(() {
      if (identical(this.inFlight, future)) this.inFlight = null;
    });
    this.inFlight = future;
    return future;
  }

  Future<void> _run(int round) async {
    try {
      final List<TRaw> raw = await fetch(host.repository())
          .timeout(host.timeout());
      if (!_isCurrent(round)) return;
      final List<TView> items = build(raw);
      state = HomeSectionState<TView>(
        id: id,
        status: items.isEmpty
            ? HomeSectionStatus.empty
            : HomeSectionStatus.ready,
        items: items,
      );
      host.notify();
    } on TimeoutException {
      if (!_isCurrent(round)) return;
      _markFailure(
        FieldHomeFailure(
          HomeFailureKind.timeout,
          // 面向用户：只说超时与可重试；秒数来自本页的请求层配置。
          '读取超时（${_timeoutLabel()}），请重试。',
          code: 'TIMEOUT',
        ),
      );
    } catch (error) {
      if (!_isCurrent(round)) return;
      _markFailure(FieldHomeFailure.from(error));
    }
  }

  void _markFailure(FieldHomeFailure failure) {
    final HomeSectionState<TView> previous = state;
    // 403/401 表示当前用户已无权读取这组旧 items，不能继续展示；
    // 网络/超时等普通失败仍可保留旧内容并提示本次失败。
    final bool denied = failure.kind == HomeFailureKind.denied;
    final bool keepContent = !denied && previous.hasItems;
    state = previous.copyWith(
      status: denied
          ? HomeSectionStatus.denied
          : (keepContent ? previous.status : HomeSectionStatus.failed),
      items: denied ? <TView>[] : previous.items,
      // 有旧数据时保留内容并标识「本次失败」；denied 清空后不再显示旧列表。
      isRefreshing: false,
      refreshFailed: keepContent,
      // 页面只显示 userMessage；code/cause 留作诊断，绝不渲染。
      errorMessage: failure.userMessage,
      failureKind: failure.kind,
      errorCode: failure.code,
      errorCause: failure.cause,
    );
    host.notify();
  }

  /// 本轮响应是否仍然有效：过期（被作废/已销毁）的响应一律丢弃。
  bool _isCurrent(int round) => !host.isDisposed() && epoch == round;

  String _timeoutLabel() => host.timeout().inMilliseconds % 1000 == 0
      ? '${host.timeout().inSeconds} 秒'
      : '${host.timeout().inMilliseconds} 毫秒';
}
