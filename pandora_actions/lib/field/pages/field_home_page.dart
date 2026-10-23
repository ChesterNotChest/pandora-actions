/// 员工端主页 —— 公司十大目标、公司十大任务（自动即将到期）、
/// 个人十大任务（系统自动关联前十条）、今天的日志。
///
/// 规格（`frontend--field-home`）在这个文件里体现为四件事：
///
/// 1. **固定四宫格**：两行两列、四格等大定高，任何状态下都不改格数、不撑高某一格；
/// 2. **只读**：页面不提供就地编辑，也没有「全部 / 查看全部」入口；
/// 3. **先展开板块，再读详情**：四格为不可内滚动的预览，点击进入全屏板块；
///    展开任务列表再走 `FieldPageActions` 打开详情；日志摘要进入全文，
///    本人近三天已有日志可在全文页修改，窗口外只读；
/// 4. **四格各自读取**：一格失败不影响其他格，失败给说明与重试，空结果与失败区分。
///
/// 数据来自可注入的 [FieldHomeRepository]。生产入口已接入真实适配器；独立控件未注入时，默认实现
/// [UnconnectedFieldHomeRepository] 对四个读取**真实失败**（不返回假数据、假空态
/// 或假成功）——这是依赖状态的真实呈现，不是演示回退。
library;

import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/time/business_time.dart';
import '../../core/ui/paper_ui.dart';
import '../features/home/home_controller.dart';
import '../features/home/home_grid.dart';
import '../features/home/home_models.dart';
import '../features/home/home_repository.dart';
import '../features/home/home_expanded_page.dart';
import '../navigation/field_branch.dart';
import '../navigation/field_page_actions.dart';
import '../navigation/field_page_dependencies.dart';
import '../navigation/field_page_visibility.dart';
import '../navigation/journal_face.dart';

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
  });

  /// 顶部空白操作区的稳定标识（有/无新建动作都保留同一高度）。
  static const Key topActionKey = ValueKey<String>('field-home-top-action');

  /// 圆形新建按钮可视圆（命中区在其外层，至少 48）。
  static const Key createTaskVisualKey = ValueKey<String>(
    'field-home-create-visual',
  );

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

  @override
  State<FieldHomePage> createState() => _FieldHomePageState();
}

class _FieldHomePageState extends State<FieldHomePage> {
  late FieldHomeController _controller;

  /// 导航动作（由员工端外壳提供）。独立控件测试里为 `null`：
  /// 此时点击任务/日志给出明确的不可用提示，而不是静默失败或假装跳转成功。
  FieldPageActions? _actions;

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
  }

  FieldHomeController _buildController() => FieldHomeController(
    repository: widget.repository ?? const UnconnectedFieldHomeRepository(),
    clock: widget.clock ?? FieldHomeClock.configured(time: widget.businessTime),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _actions = FieldPageActions.maybeOf(context);

    // 不可见时不发请求、不呈现常驻加载态；切回时按当前数据决定是否需要重新读取。
    final bool visible = FieldPageVisibilityScope.isPageVisible(context);
    _controller.setVisible(visible);
    if (visible) {
      unawaited(_controller.loadAllIfNeeded());
    }
  }

  @override
  void dispose() {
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
        builder: (_) => FieldPageDependenciesScope(
          dependencies: dependencies,
          child: HomeExpandedPage(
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
          ),
        ),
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

  /// 待审核入口只调用外壳注入的动作；没有注入时入口保持禁用。
  void _openTaskReviews() {
    final Future<void> Function()? open = _actions?.openTaskReviews;
    if (open == null) return;
    unawaited(open());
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
    final VoidCallback? createTask = _actions?.openTaskCreate;
    final bool taskReviewEnabled = _actions?.openTaskReviews != null;
    return FieldPageFrame(
      // 首页明确例外：不再渲染完整 PageHeader，顶部 24px 空白操作区由
      // 页面自己提供；安全区、下拉刷新、可见性与生命周期仍由框架承载。
      showAppBar: false,
      isVisible: visible,
      // 刷新只用共用下拉手势（阈值与反馈由 PullToRefresh 唯一定义）。
      onRefresh: _controller.refreshAll,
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
              const SizedBox(
                key: FieldHomePage.topActionKey,
                height: _homeTopActionHeight,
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
            top: 0,
            right: createTask == null ? 0 : _homeActionHitSize,
            child: _HomeTaskReviewButton(
              onPressed: taskReviewEnabled ? _openTaskReviews : null,
            ),
          ),
          if (createTask != null)
            Positioned(
              top: 0,
              right: 0,
              // 命中区必须在实际父布局内；OverflowBox 只能画出超界部分，
              // 无法让越过 24px 父框的触点命中。透明下半部覆盖正文边角，
              // 可视圆仍完整位于顶部留白内。
              child: _HomeCreateButton(onPressed: createTask),
            ),
        ],
      ),
    );
  }
}

/// 首页顶部操作区高度：在当前 48px 紧凑顶部基础上再收一半。
///
/// 无动作时同样保留 24px 留白，避免四区位置随权限/外壳动作变化而跳动。
/// 新建按钮的可视小圆收缩到 24px 以完整落在留白内；命中区仍保持 48px，
/// 通过页内浮层保留完整命中范围，不让视觉圆覆盖四区内容。
const double _homeTopActionHeight = 24;

/// 首页新建入口的触控命中边长（不随顶部留白收缩）。
const double _homeActionHitSize = 48;

/// 首页新建入口的可视小圆直径；完整落在 24px 留白内，不压四区内容。
const double _homeActionVisualSize = 24;

/// 24px 可视圆内的加号视觉尺寸。
const double _homeActionGlyphSize = 16;

/// 首页专属的小圆形新建入口：24px 可视圆 + 48px 命中区。
///
/// 纸面底色、细墨线轮廓、极轻浮起；无文字标题，语义与 tooltip 仍为
/// 「新建任务」。它位于顶部留白右侧，可视圆不覆盖四区内容。
class _HomeCreateButton extends StatelessWidget {
  const _HomeCreateButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);

    return Semantics(
      button: true,
      label: '新建任务',
      hint: '打开新建任务页',
      child: Tooltip(
        message: '新建任务',
        child: SizedBox(
          width: _homeActionHitSize,
          height: _homeActionHitSize,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onPressed,
              child: Align(
                alignment: Alignment.topCenter,
                child: Material(
                  color: colors.paper,
                  elevation: 1,
                  shadowColor: colors.ink.withValues(alpha: 0.12),
                  shape: CircleBorder(
                    side: BorderSide(
                      color: colors.hairline,
                      width: AppStroke.hair,
                    ),
                  ),
                  child: const SizedBox(
                    key: FieldHomePage.createTaskVisualKey,
                    width: _homeActionVisualSize,
                    height: _homeActionVisualSize,
                    child: Center(
                      child: PaperIcon(
                        PaperGlyph.plus,
                        size: _homeActionGlyphSize,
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

/// 首页独立的待审核入口：24px 可视圆 + 48px 命中区。
///
/// 只呈现图标与动作，不在入口上加载或展示数量、状态或队列内容。外壳注入
/// `openTaskReviews` 时可点击；未注入时保持可见但禁用，不跳转、不伪造页面。
class _HomeTaskReviewButton extends StatelessWidget {
  const _HomeTaskReviewButton({required this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final bool enabled = onPressed != null;

    return Semantics(
      key: FieldHomePage.taskReviewBellKey,
      button: true,
      enabled: enabled,
      label: '待审核任务',
      hint: enabled ? '打开待审核任务' : '当前不可用',
      child: Tooltip(
        message: enabled ? '待审核任务' : '待审核任务（暂不可用）',
        child: SizedBox(
          width: _homeActionHitSize,
          height: _homeActionHitSize,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onPressed,
              child: Align(
                alignment: Alignment.topCenter,
                child: Material(
                  color: colors.paper,
                  elevation: enabled ? 1 : 0,
                  shadowColor: colors.ink.withValues(alpha: 0.12),
                  shape: CircleBorder(
                    side: BorderSide(
                      color: colors.hairline,
                      width: AppStroke.hair,
                    ),
                  ),
                  child: SizedBox(
                    width: _homeActionVisualSize,
                    height: _homeActionVisualSize,
                    child: Center(
                      child: PaperIcon(
                        PaperGlyph.bell,
                        size: _homeActionGlyphSize,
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
