/// 员工端主页 —— 公司十大目标、公司十大任务（进行中且今天/未来到期）、
/// 个人十大任务（本人保存的手选名单中仅进行中项）、今天的日志。
///
/// 规格（`frontend--field-home`）在这个文件里体现为四件事：
///
/// 1. **固定四区**：浅色采用 SVG-2 错层比例，小屏/大字号与深色等分，内容不撑高格子；
/// 2. **只读**：页面不提供就地编辑，也没有「全部 / 查看全部」入口；
/// 3. **先展开板块，再读详情**：四格为不可内滚动的预览，点击进入全屏板块；
///    展开任务列表再走 `FieldPageActions` 打开详情；日志摘要进入全文，
///    只有本人今天的日志可在全文页修改，历史或他人只读；
/// 4. **四格各自读取**：一格失败不影响其他格，失败给说明与重试，空结果与失败区分。
///
/// 数据来自可注入的 [FieldHomeRepository]。生产入口已接入真实适配器；独立控件未注入时，默认实现
/// [UnconnectedFieldHomeRepository] 对四个读取**真实失败**（不返回假数据、假空态
/// 或假成功）——这是依赖状态的真实呈现，不是演示回退。
library;

import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/auth/session_gate.dart';
import '../../core/theme/app_theme.dart';
import '../../core/time/business_time.dart';
import '../../core/ui/paper_ui.dart';
import '../features/home/home_controller.dart';
import '../features/home/home_grid.dart';
import '../features/home/home_models.dart';
import '../features/home/home_repository.dart';
import '../features/home/home_expanded_page.dart';
import '../features/home/pending_review_probe.dart';
import '../navigation/field_branch.dart';
import '../navigation/field_page_actions.dart';
import '../navigation/field_page_dependencies.dart';
import '../navigation/field_page_visibility.dart';
import '../navigation/journal_face.dart';
import '../navigation/session_bound_route.dart';

/// 员工端主页。
///
/// 与 `frontend--field-navigation` 锁定的构造 `const FieldHomePage({Key? key})`
/// 兼容：两个可选参数都可省略；省略 [repository] 时四格如实失败。
class FieldHomePage extends StatefulWidget {
  const FieldHomePage({
    super.key,
    this.repository,
    this.clock,
    this.businessTime,
    this.pendingReviewProbe,
  });

  /// 顶部空白操作区的稳定标识（首页不再放新建入口，留白高度保持稳定）。
  static const Key topActionKey = ValueKey<String>('field-home-top-action');

  /// 独立待审核入口（铃铛）的稳定标识。
  static const Key taskReviewBellKey = ValueKey<String>(
    'field-home-task-review-bell',
  );

  /// 主页数据读取端口。`null` → 未连接真实后端，四格各自显示失败与重试。
  final FieldHomeRepository? repository;

  /// 业务时钟（默认读取构建配置）；测试可注入固定「今天」。
  final FieldHomeClock? clock;

  /// 业务时区；省略时读取构建配置 `PANDORA_TIME_ZONE`。
  final BusinessTime? businessTime;

  /// 待审核资格探针；生产路径省略并从 [FieldPageDependencies] 读取。
  ///
  /// 显式参数只作为独立控件测试的接线点；资格仍只由探针的服务端 total 决定。
  final PendingReviewProbe? pendingReviewProbe;

  @override
  State<FieldHomePage> createState() => _FieldHomePageState();
}

class _FieldHomePageState extends State<FieldHomePage> {
  late FieldHomeController _controller;

  /// 导航动作（由员工端外壳提供）。独立控件测试里为 `null`：
  /// 此时点击任务/日志给出明确的不可用提示，而不是静默失败或假装跳转成功。
  FieldPageActions? _actions;

  /// 当前待审核资格探针与最近一次读取状态。
  PendingReviewProbe? _reviewProbe;
  _TaskReviewStatus _reviewStatus = _TaskReviewStatus.loading;
  int _reviewGeneration = 0;
  bool? _lastVisible;

  /// 四格各自的滚动控制器 —— 由**页面**持有（在页面框架之上）。
  ///
  /// 为什么不能留在格内：共用页面框架在可见性变化（`PullToRefresh` 启停）
  /// 与下拉位移变化时会切换其下的组件形态，导致框架之下的子树被重建；
  /// 格内自持的滚动状态随之销毁、列表跳回顶部。规格要求「刷新与返回都保留列表位置」，
  /// 因此位置必须存在框架之上：控制器在**重新挂载时就带回记录的位置**
  /// （见 [_CellScrollController.createScrollPosition]），页面重建与否都不影响。
  late final Map<HomeSectionId, ScrollController> _cellScrollControllers =
      <HomeSectionId, ScrollController>{
        for (final HomeSectionId id in HomeSectionId.values)
          id: _CellScrollController(
            restoreOffset: () => _cellScrollOffsets[id] ?? 0,
          ),
      };

  /// 用户在各格里滚到的位置（与控制器分开记录，重建后用来恢复）。
  final Map<HomeSectionId, double> _cellScrollOffsets =
      <HomeSectionId, double>{};

  /// 恢复期间不要用恢复动作本身覆盖记录值。
  bool _restoringCellScroll = false;

  /// 同一帧只安排一次恢复。
  bool _cellScrollRestoreScheduled = false;

  @override
  void initState() {
    super.initState();
    _controller = _buildController();
    for (final MapEntry<HomeSectionId, ScrollController> entry
        in _cellScrollControllers.entries) {
      entry.value.addListener(
        () => _rememberCellScroll(entry.key, entry.value),
      );
    }
  }

  void _rememberCellScroll(HomeSectionId id, ScrollController controller) {
    if (_restoringCellScroll || !controller.hasClients) return;
    _cellScrollOffsets[id] = controller.offset;
  }

  /// 框架重建格内子树后，把用户离开前的格内位置恢复回来（规格：保留列表位置）。
  void _scheduleCellScrollRestore() {
    if (_cellScrollRestoreScheduled) return;
    _cellScrollRestoreScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _cellScrollRestoreScheduled = false;
      if (!mounted) return;
      _restoreCellScroll();
    });
  }

  void _restoreCellScroll() {
    _restoringCellScroll = true;
    try {
      for (final MapEntry<HomeSectionId, ScrollController> entry
          in _cellScrollControllers.entries) {
        final double? target = _cellScrollOffsets[entry.key];
        final ScrollController controller = entry.value;
        if (target == null || target <= 0 || !controller.hasClients) continue;
        final ScrollPosition position = controller.position;
        final double clamped = target
            .clamp(position.minScrollExtent, position.maxScrollExtent)
            .toDouble();
        if ((position.pixels - clamped).abs() < 0.5) continue;
        controller.jumpTo(clamped);
      }
    } finally {
      _restoringCellScroll = false;
    }
  }

  @override
  void didUpdateWidget(FieldHomePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 仓库被换成另一个实例（例如外壳接入真实适配器）：重建控制器并重新读取，
    // 避免继续用已经失效的旧端口。`null`（未连接）与同一个实例都不重建。
    if (!identical(oldWidget.repository, widget.repository)) {
      _controller.dispose();
      _controller = _buildController();
      _controller.setVisible(FieldPageVisibilityScope.isPageVisible(context));
      if (_controller.isVisible) {
        unawaited(_controller.loadAllIfNeeded());
      }
    }
    if (!identical(oldWidget.pendingReviewProbe, widget.pendingReviewProbe)) {
      _reviewProbe =
          widget.pendingReviewProbe ?? _pendingReviewProbeFromDependencies();
      _reviewStatus = _TaskReviewStatus.loading;
      _reviewGeneration++;
      if (FieldPageVisibilityScope.isPageVisible(context)) {
        unawaited(_refreshPendingReview(notify: false));
      }
    }
  }

  FieldHomeController _buildController() => FieldHomeController(
    repository: widget.repository ?? const UnconnectedFieldHomeRepository(),
    clock: widget.clock ?? FieldHomeClock.configured(time: widget.businessTime),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _actions = FieldPageActions.maybeOf(context);
    final PendingReviewProbe probe =
        widget.pendingReviewProbe ?? _pendingReviewProbeFromDependencies();
    final bool probeChanged = !identical(probe, _reviewProbe);
    _reviewProbe = probe;

    // 不可见时不发请求、不呈现常驻加载态；切回时按当前数据决定是否需要重新读取。
    final bool visible = FieldPageVisibilityScope.isPageVisible(context);
    final bool becameVisible = visible && _lastVisible != true;
    _controller.setVisible(visible);
    if (visible) {
      unawaited(_controller.loadAllIfNeeded());
      if (probeChanged || becameVisible) {
        unawaited(_refreshPendingReview(notify: false));
      }
    } else if (_lastVisible == true) {
      // 离开可见范围即作废在途探针；回来时重新读取，旧响应不得回写。
      _reviewGeneration++;
    }
    _lastVisible = visible;
  }

  PendingReviewProbe _pendingReviewProbeFromDependencies() =>
      FieldPageDependencies.of(context).pendingReviewProbe;

  @override
  void dispose() {
    _reviewGeneration++;
    _reviewProbe = null;
    for (final ScrollController controller in _cellScrollControllers.values) {
      controller.dispose();
    }
    _controller.dispose();
    super.dispose();
  }

  void _openTask(HomeTaskSummary task) {
    final FieldPageActions? actions = _actions;
    if (actions == null) {
      _reportActionUnavailable('任务完整详情');
      return;
    }
    actions.openTaskDetail(task.id);
  }

  Future<void> _expand(HomeSectionId section) async {
    if (section == HomeSectionId.recentJournals &&
        _actions != null &&
        _controller.recentJournals.items.isNotEmpty) {
      _openJournal(_controller.recentJournals.items.single);
      return;
    }
    // 展开页走 MaterialApp 根 Navigator 的原生路由；该路由在 FieldApp 的
    // FieldPageDependenciesScope 之外。push 前捕获当前依赖并显式包住展开
    // 路由，否则展开页内 FieldPageDependencies.of 只能拿到 none。
    final FieldPageDependencies dependencies = FieldPageDependencies.of(
      context,
    );
    await Navigator.of(context, rootNavigator: true).push<void>(
      MaterialPageRoute(
        builder: (_) {
          final page = HomeExpandedPage(
            section: section,
            // 详情路由是 `FieldApp` 的根 GoRoute，而展开页本身是压在外壳之上的
            // 原生根 Navigator 路由。若这里再走 `FieldPageActions.openTaskDetail`
            // 的 `GoRouter.context.push`，根 GoRoute 会被插到原生展开路由下方，
            // 详情因此被展开页永久遮住。展开页已有自己的根 Navigator 详情 push
            // 回退链，生产路径统一交给它；不从外壳注入混用的 push。
            repository:
                widget.repository ?? const UnconnectedFieldHomeRepository(),
            clock:
                widget.clock ??
                FieldHomeClock.configured(time: widget.businessTime),
          );
          final session = dependencies.sessionController;
          final Widget content = session == null
              ? page
              : SessionGate(controller: session, child: page);
          return FieldPageDependenciesScope(
            dependencies: dependencies,
            // 原生根 route 在 FieldApp 的 SessionGate 之外；除了重放门，
            // 还要在退出/换账号时关闭 route，避免 B 登录后旧 child 复活。
            child: session == null
                ? content
                : SessionBoundRoute(controller: session, child: content),
          );
        },
      ),
    );
    if (mounted) await _controller.retry(section);
  }

  void _openJournal(HomeJournalSummary journal) {
    final FieldPageActions? actions = _actions;
    if (actions == null) {
      _reportActionUnavailable('日志全文');
      return;
    }
    actions.openJournalDetail(journal.id);
  }

  /// 通过外壳已有的日志入口进入今天日志的编辑面，不新增路由或假编辑控件。
  void _writeJournal() {
    final FieldPageActions? actions = _actions;
    if (actions == null) return;
    actions.setJournalFace(JournalFace.journal);
    actions.goToBranch(FieldBranch.journal);
  }

  /// 待审核入口只在资格可用且外壳动作存在时可点。
  void _openTaskReviews() {
    final Future<void> Function()? open = _actions?.openTaskReviews;
    if (open == null) return;
    unawaited(_openTaskReviewsAndRefresh(open));
  }

  Future<void> _openTaskReviewsAndRefresh(Future<void> Function() open) async {
    try {
      await open();
    } catch (_) {
      // 导航失败不伪造成功；回到首页后仍按最新授权总数重新判定。
    } finally {
      if (mounted) await _refreshPendingReview();
    }
  }

  /// 下拉刷新同时更新四格与待审核资格；资格失败不改变四格状态。
  Future<void> _refreshAll() async {
    await Future.wait<void>(<Future<void>>[
      _controller.refreshAll(),
      _refreshPendingReview(),
    ]);
  }

  /// 读取服务端授权范围内的待审核总数。
  ///
  /// 页面级 generation 丢弃迟到响应；失败、加载与真实 0 条保持三种不同状态。
  Future<void> _refreshPendingReview({bool notify = true}) async {
    final int generation = ++_reviewGeneration;
    _applyReviewStatus(_TaskReviewStatus.loading, notify: notify);
    final PendingReviewProbe? probe = _reviewProbe;
    if (probe == null) {
      _applyReviewStatus(_TaskReviewStatus.failed, notify: notify);
      return;
    }
    try {
      final int total = await probe.pendingReviewTotal();
      if (!mounted || generation != _reviewGeneration) return;
      _applyReviewStatus(
        total > 0 ? _TaskReviewStatus.available : _TaskReviewStatus.empty,
      );
    } catch (_) {
      if (!mounted || generation != _reviewGeneration) return;
      _applyReviewStatus(_TaskReviewStatus.failed);
    }
  }

  void _applyReviewStatus(_TaskReviewStatus status, {bool notify = true}) {
    if (!mounted) return;
    if (notify) {
      setState(() => _reviewStatus = status);
    } else {
      _reviewStatus = status;
    }
  }

  String get _taskReviewTooltip {
    if (_actions?.openTaskReviews == null) return '待审核任务（暂不可用）';
    return switch (_reviewStatus) {
      _TaskReviewStatus.loading => '正在检查待审核任务',
      _TaskReviewStatus.empty => '暂无待审核任务',
      _TaskReviewStatus.failed => '待审核任务检查失败，可下拉刷新重试',
      _TaskReviewStatus.available => '打开待审核任务',
    };
  }

  /// 导航动作不可用时给一句普通用户能懂的话：不跳到别处，也不把本次点击当成已打开。
  ///
  /// 原因（当前上下文没有导航外壳、属于独立控件场景）只留在代码与日志里，
  /// 不写进产品文案。
  void _reportActionUnavailable(String what) {
    final ScaffoldMessengerState? messenger = ScaffoldMessenger.maybeOf(
      context,
    );
    if (messenger == null) return;
    messenger.showSnackBar(SnackBar(content: Text('$what暂时无法打开，请稍后重试。')));
  }

  @override
  Widget build(BuildContext context) {
    final bool visible = FieldPageVisibilityScope.isPageVisible(context);
    if (visible) {
      // 页面可见时每帧结束后核对一次格内位置：即便重建后的挂载恢复被布局夹掉，
      // 也把用户离开前的位置补回来。
      _scheduleCellScrollRestore();
    }

    // 只让**格内容**订阅控制器，框架本身不因数据通知而重建。
    //
    // 为什么不能把 AnimatedBuilder 包在框架外面：`FieldPageFrame` 会在
    // `didChangeDependencies` 里回调可见性（框架自己的路由可见性判定），
    // 该回调发生在构建期；若订阅者是框架的**祖先**，控制器一通知就会在构建期
    // 把祖先标脏，触发 “setState() or markNeedsBuild() called during build”。
    // 放在框架内部后，通知只落在正在构建的那棵子树上，是框架允许的。
    final bool taskReviewEnabled =
        _actions?.openTaskReviews != null &&
        _reviewStatus == _TaskReviewStatus.available;
    return FieldPageFrame(
      // 首页明确例外：不再渲染完整 PageHeader，顶部 24px 空白操作区由
      // 页面自己提供；安全区、下拉刷新、可见性与生命周期仍由框架承载。
      showAppBar: false,
      isVisible: visible,
      // 刷新只用共用下拉手势（阈值与反馈由 PullToRefresh 唯一定义）。
      onRefresh: _refreshAll,
      onVisibilityChanged: _controller.setVisible,
      // 顶部操作区已包含原 16px 顶部内边距与紧凑呼吸区，因此不再叠加
      // 顶部 padding；左右与底部仍沿用页面边距。
      padding: const EdgeInsets.fromLTRB(
        AppSpace.fieldPage,
        0,
        AppSpace.fieldPage,
        AppSpace.fieldPage,
      ),
      child: Stack(
        children: <Widget>[
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              SizedBox(
                key: FieldHomePage.topActionKey,
                height: AppTheme.colors(context).isFieldLight
                    ? 4
                    : _homeTopActionHeight,
              ),
              Expanded(
                child: AnimatedBuilder(
                  animation: _controller,
                  builder: (BuildContext context, Widget? child) =>
                      HomeFourGrid(
                        controller: _controller,
                        onOpenTask: _openTask,
                        onOpenJournal: _openJournal,
                        onWriteJournal: _actions == null ? null : _writeJournal,
                        onExpand: _expand,
                        cellScrollControllers: _cellScrollControllers,
                      ),
                ),
              ),
            ],
          ),
          Positioned(
            top: AppTheme.colors(context).isFieldLight ? null : 0,
            bottom: AppTheme.colors(context).isFieldLight ? 12 : null,
            right: AppTheme.colors(context).isFieldLight ? 12 : 0,
            child: _HomeTaskReviewButton(
              onPressed: taskReviewEnabled ? _openTaskReviews : null,
              tooltip: _taskReviewTooltip,
              hint: _taskReviewTooltip,
            ),
          ),
        ],
      ),
    );
  }
}

/// 首页顶部留白高度：保留原 48px 紧凑顶部的一半。
///
/// 首页不再放新建入口，留白本身仍保留，避免四区起点随动作增减而跳动。
const double _homeTopActionHeight = 24;

/// SVG-2 右下审核入口的触控边长。
const double _homeActionHitSize = 56;

/// SVG-2 审核圆直径；日志内容区预留独立空间。
const double _homeActionVisualSize = 56;

/// SVG-2 审核图标尺寸。
const double _homeActionGlyphSize = 24;

/// 首页独立待审核入口：浅色 56px 圆，原主题保留 24px 圆与 48px 命中区。
///
/// 只呈现图标与动作，不在入口上加载或展示数量、状态或队列内容。只有外壳注入
/// `openTaskReviews` 且服务端授权 total > 0 时可点击；加载、失败、暂无与未注入
/// 动作时均保持可见但禁用，并用 tooltip/语义说明真实原因。
class _HomeTaskReviewButton extends StatelessWidget {
  const _HomeTaskReviewButton({
    required this.onPressed,
    required this.tooltip,
    required this.hint,
  });

  final VoidCallback? onPressed;
  final String tooltip;
  final String hint;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final bool enabled = onPressed != null;
    final bool svg = colors.isFieldLight;

    return Semantics(
      key: FieldHomePage.taskReviewBellKey,
      button: true,
      enabled: enabled,
      label: '待审核任务',
      hint: hint,
      child: Tooltip(
        message: tooltip,
        child: SizedBox(
          width: svg ? _homeActionHitSize : 48,
          height: svg ? _homeActionHitSize : 48,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onPressed,
              child: Align(
                alignment: svg ? Alignment.center : Alignment.topCenter,
                child: Material(
                  color: svg ? colors.surface : colors.paper,
                  elevation: enabled ? 1 : 0,
                  shadowColor: colors.ink.withValues(alpha: 0.12),
                  shape: CircleBorder(
                    side: BorderSide(
                      color: colors.hairline,
                      width: AppStroke.hair,
                    ),
                  ),
                  child: SizedBox(
                    width: svg ? _homeActionVisualSize : 24,
                    height: svg ? _homeActionVisualSize : 24,
                    child: Center(
                      child: PaperIcon(
                        PaperGlyph.bell,
                        size: svg ? _homeActionGlyphSize : 16,
                        color: enabled
                            ? null
                            : colors.inkMuted.withValues(alpha: 0.55),
                        fill: enabled ? null : colors.hairline,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

enum _TaskReviewStatus { loading, empty, failed, available }

/// 会「记住位置」的格内滚动控制器。
///
/// 共用页面框架在可见性变化与下拉位移变化时会重建其下的子树，格内滚动视图因此
/// 被重新挂载；新挂载的滚动位置默认从 0 开始，列表就会跳回顶部（规格要求刷新与
/// 返回都保留列表位置）。这里在**创建滚动位置**的当帧把记录的位置写回去
/// （`initialRestore` 语义，与框架自带的位置恢复同一入口），所以无论子树何时重建，
/// 位置都跟着控制器回来，不依赖页面是否收到重建通知。
class _CellScrollController extends ScrollController {
  _CellScrollController({required double Function() restoreOffset})
    : _recordedOffset = restoreOffset;

  final double Function() _recordedOffset;

  @override
  ScrollPosition createScrollPosition(
    ScrollPhysics physics,
    ScrollContext context,
    ScrollPosition? oldPosition,
  ) {
    final ScrollPosition position = super.createScrollPosition(
      physics,
      context,
      oldPosition,
    );
    if (oldPosition == null) {
      final double target = _recordedOffset();
      if (target > 0) {
        // 挂载当帧还没有内容尺寸，正是 initialRestore 的适用场景。
        position.restoreOffset(target, initialRestore: true);
      }
    }
    return position;
  }
}
