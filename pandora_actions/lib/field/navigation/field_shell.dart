import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_icon.dart';
import 'package:pandora_actions/field/navigation/field_branch.dart';
import 'package:pandora_actions/field/navigation/field_branch_visibility.dart';
import 'package:pandora_actions/field/navigation/field_page_actions.dart';
import 'package:pandora_actions/field/navigation/field_page_router.dart';
import 'package:pandora_actions/field/navigation/field_page_visibility.dart';
import 'package:pandora_actions/field/navigation/field_routes.dart';
import 'package:pandora_actions/field/navigation/field_tab.dart';
import 'package:pandora_actions/field/navigation/field_tabs.dart';
import 'package:pandora_actions/field/navigation/journal_face.dart';
import 'package:pandora_actions/field/navigation/journal_faces_host.dart';

/// 员工端外壳：底部五入口 + 每栏独立保活 + 日志双面翻转。
///
/// ## 保活由 go_router 的 `StatefulShellRoute` 负责，外壳不自己拼 Navigator
///
/// 每个底部入口是 `StatefulShellRoute.indexedStack` 的一个 **branch**，
/// 各自拥有一个独立 `Navigator`（`StatefulShellBranch.navigatorKey`）：
///
/// * **未访问过的栏不构建**：branch 的 Navigator 只在第一次进入该栏时创建，
///   未被访问的栏里没有页面，也就不可能发请求；
/// * **每栏状态各自保留**：切栏不改动其它栏的 Navigator，页面的 `State`、
///   滚动位置与已加载数据都留在原处；
/// * **不重复挂载**：每个栏的页面只挂在**它自己的** Navigator 里一次。
///   外壳**不再**把路由 child 复制进多个分支（那会把当前页克隆到所有栏并
///   让来源 State 无法保留），也不再自己渲染 overlay：任务详情、日志只读全文
///   是**根 Navigator** 上的路由，压在外壳之上，弹回即回到来源栏原位。
///
/// ## 可见性
///
/// 外壳为五个栏各持有一个 [FieldPageVisibilityController]，并在切栏时
/// 标记可见/不可见；各栏的路由构建器用 [FieldBranchPageScope] 把它交给页面。
/// 于是：
///
/// * 不可见栏的页面收到 `visible = false` 与一次代数递增，据此结束「进行中」
///   并丢弃迟到响应，不留常驻加载态；
/// * go_router 的容器已对非当前栏 `Offstage` + `TickerMode(enabled: false)`，
///   外壳再补一层 `TickerMode`，双保险。
///
/// 外壳只画导航与翻转控件，不画页面内容；页眉与下拉刷新归各页面。
class FieldShell extends StatefulWidget {
  const FieldShell({
    super.key,
    required this.navigationShell,
    required this.location,
    this.tabs = FieldTabRegistry.descriptors,
  });

  /// go_router 提供的分支容器（内含五个栏各自的 Navigator）。
  final StatefulNavigationShell navigationShell;

  /// 外壳自身路由的位置（`StatefulShellRoute` builder 的 `state.uri`）。
  ///
  /// 只用来把「进了哪个日志面根」翻译成当前面。压在外壳之上的详情/只读全文
  /// 不会改变这一位置所表达的面根，因此从详情返回时日志面不会被重置。
  final String location;

  /// 底部导航栏目表；默认即 [FieldTabRegistry.descriptors]。
  final List<FieldTabDescriptor> tabs;

  @override
  State<FieldShell> createState() => FieldShellState();
}

/// 外壳状态。类型公开，便于详情页返回逻辑与测试读取当前栏与日志面。
class FieldShellState extends State<FieldShell> {
  /// 栏与 `StatefulShellRoute` branch 下标的**显式**对应关系。
  ///
  /// 不直接依赖 `FieldBranch.values` 的顺序：branch 顺序在
  /// `field_app.dart` 的路由表里确定，这里写死一份并与导航表断言一致，
  /// 顺序写错时构建立刻失败，而不是悄悄把用户送到别的栏。
  static const List<FieldBranch> branchOrder = <FieldBranch>[
    FieldBranch.home,
    FieldBranch.calendar,
    FieldBranch.journal,
    FieldBranch.ai,
    FieldBranch.profile,
  ];

  /// 五个栏各自的可见性控制器（栏未构建时它也没有读者）。
  final Map<FieldBranch, FieldPageVisibilityController> _branchVisibility =
      <FieldBranch, FieldPageVisibilityController>{
        for (final FieldBranch branch in FieldBranch.values)
          branch: FieldPageVisibilityController(visible: false),
      };

  /// 日志入口当前是哪一面。翻转控件与两个面共用同一个控制器。
  final JournalFaceController _journalFace = JournalFaceController();

  FieldBranch? _lastActive;

  /// 上一次按位置定面时所处的**面根**位置。
  ///
  /// 只在面根之间比较：同一个面根重复经过（重建、翻转、从详情返回）不算换面。
  String? _lastFaceRoot;

  /// 是否已经按位置定过一次面（首次进入面根时即使 `_lastFaceRoot` 为空也要定）。
  bool _everSyncedFace = false;

  /// 防止「按位置定面」时经由监听器再触发一次 `setState`。
  bool _syncingFace = false;

  /// 当前激活的栏：由分支容器的下标决定（详情压在外壳之上时也不变）。
  FieldBranch get activeBranch {
    final int index = widget.navigationShell.currentIndex;
    if (index < 0 || index >= branchOrder.length) return FieldBranch.home;
    return branchOrder[index];
  }

  /// 日志入口当前呈现的面。
  JournalFace get activeJournalFace => _journalFace.value;

  /// 当前**实时**位置（含查询串）。由路由器读取：压上详情路由时也能反映真实位置，
  /// 用于判断是否还在栏根、是否还该显示翻转控件。
  String get _liveLocation =>
      GoRouter.maybeOf(context)?.state.uri.toString() ?? FieldRoutes.home;

  /// 当前是否正处在某个栏根（而不是栏根之上的子页 / 详情）。
  bool get isAtBranchRoot => FieldRoutes.shellRoots.contains(_liveLocation);

  /// 是否呈现右下角翻转控件：只在日志入口的两个面根上呈现。
  /// 进入历史列表等子页、或压上详情时隐藏。
  bool get showsJournalFlip => FieldRoutes.isJournalFaceRoot(_liveLocation);

  @override
  void initState() {
    super.initState();
    _journalFace.addListener(_onJournalFaceChanged);
    _syncBranchVisibility();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncFaceFromRoute();
  }

  @override
  void didUpdateWidget(FieldShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncBranchVisibility();
    _syncFaceFromRoute();
  }

  @override
  void dispose() {
    _journalFace.removeListener(_onJournalFaceChanged);
    for (final controller in _branchVisibility.values) {
      controller.invalidate('disposed');
      controller.dispose();
    }
    _journalFace.dispose();
    super.dispose();
  }

  /// 用户按了翻转控件（或页面调用了 setJournalFace）→ 外壳重建，
  /// 翻转控件的文字说明与两个面随之更新。
  void _onJournalFaceChanged() {
    if (_syncingFace || !mounted) return;
    setState(() {});
  }

  /// 按外壳自身的位置决定日志面。
  ///
  /// **只有面根真的换了**才定面：首次进入面根，或从一个面根到另一个面根
  /// （`/journal` ↔ `/journal/personal-top-tasks`）。
  ///
  /// 为什么必须判断「换了」：
  /// * 用户翻转只改面、不改位置，外壳会因重建再次经过这里 —— 若见到面根就按
  ///   位置定面，翻转会被立刻重置回日志面；
  /// * 根级 overlay（任务详情、日志只读全文）不改变外壳自身路由的位置，
  ///   从详情返回同一个面根时位置也没变，同样不该重置。
  ///
  /// `frontend--field-task-detail`「返回保留来源页的未保存选择」与
  /// `frontend--field-personal-top-tasks`「取消编辑按草稿机制处理」都依赖这一点。
  void _syncFaceFromRoute() {
    final String location = widget.location;
    if (!FieldRoutes.isJournalFaceRoot(location)) {
      // 子页/详情：不改面，也不清空已记住的面根。
      return;
    }
    final bool firstEntry = !_everSyncedFace;
    final bool faceRootChanged = location != _lastFaceRoot;
    if (faceRootChanged && (_lastFaceRoot != null || firstEntry)) {
      _setFace(FieldNavigationTarget.journalFaceOf(location));
    }
    _lastFaceRoot = location;
    _everSyncedFace = true;
  }

  void _setFace(JournalFace face) {
    if (_journalFace.value == face) return;
    _syncingFace = true;
    _journalFace.show(face);
    _syncingFace = false;
  }

  /// 只在栏切换时改可见性，避免每帧重复通知导致页面白白作废读取。
  void _syncBranchVisibility() {
    final FieldBranch active = activeBranch;
    if (_lastActive == active) return;
    _lastActive = active;
    for (final entry in _branchVisibility.entries) {
      if (entry.key == active) {
        entry.value.markVisible();
      } else {
        entry.value.markHidden();
      }
    }
  }

  void _selectBranch(FieldBranch branch) {
    final int index = branchOrder.indexOf(branch);
    if (index < 0) return;
    // goBranch 回到该栏**上次的位置**：栏内已加载内容与原位上下文因此保留，
    // 也不重复读取同一页。不传 initialLocation，避免把栏重置回根部而丢掉
    // 日志另一面尚未保存的选择与排序。
    widget.navigationShell.goBranch(index);
  }

  @override
  Widget build(BuildContext context) {
    final FieldBranch active = activeBranch;
    final JournalFace face = _journalFace.value;

    assert(
      widget.tabs.length == branchOrder.length && !_misorderedTabs(widget.tabs),
      '底部导航栏目表必须与 FieldShell.branchOrder 一一对应：'
      '第 i 个栏目就是第 i 个 branch，顺序写错会把用户送到别的栏。',
    );

    return FieldJournalFaceScope(
      controller: _journalFace,
      face: face,
      child: FieldBranchVisibilityScope(
        controllers: _branchVisibility,
        activeBranch: active,
        child: FieldPageActionsScope(
          actions: FieldPageActions(
            // 详情与只读全文是**根 Navigator** 上的路由：push 压在外壳之上，
            // 外壳与五个栏的 Navigator 都留在下面，pop 即回到来源页原位。
            openTaskDetail: (String taskId) =>
                context.push(FieldRoutes.taskDetailPath(taskId)),
            openTaskCreate: () => context.push(FieldRoutes.taskCreate),
            openJournalDetail: (String journalId) =>
                context.push(FieldRoutes.journalDetailPath(journalId)),
            // 翻转只改面，不换路由：另一面的草稿与位置必须保留。
            setJournalFace: _journalFace.show,
            goToBranch: _selectBranch,
          ),
          child: Scaffold(
            body: Stack(
              children: <Widget>[
                Positioned.fill(child: widget.navigationShell),
                if (showsJournalFlip)
                  Positioned(
                    right: AppSpace.md,
                    bottom: AppSpace.md,
                    child: JournalFlipButton(
                      face: face,
                      onPressed: _journalFace.toggle,
                    ),
                  ),
              ],
            ),
            // 导航外观（纸面底、柔和黄指示底、主文字色图形与文字）由主题的
            // `navigationBarTheme` 统一给出，外壳不再各自覆写一套配色。
            bottomNavigationBar: NavigationBar(
              height: 64,
              selectedIndex: branchOrder.indexOf(active),
              onDestinationSelected: (int index) =>
                  _selectBranch(branchOrder[index]),
              destinations: widget.tabs
                  .map(
                    (FieldTabDescriptor descriptor) => NavigationDestination(
                      icon: PaperIcon(
                        descriptor.glyph,
                        size: descriptor.iconSize,
                      ),
                      selectedIcon: PaperIcon(
                        descriptor.glyph,
                        size: descriptor.iconSize,
                      ),
                      label: descriptor.label,
                      tooltip: descriptor.tooltip,
                    ),
                  )
                  .toList(growable: false),
            ),
          ),
        ),
      ),
    );
  }

  /// 栏目表顺序是否与 branch 顺序不一致（仅用于断言）。
  static bool _misorderedTabs(List<FieldTabDescriptor> tabs) {
    for (int i = 0; i < tabs.length && i < branchOrder.length; i++) {
      if (tabs[i].branch != branchOrder[i]) return true;
    }
    return false;
  }
}

/// 日志入口右下角的翻转控件（↔）。
///
/// 规格要求带**文字说明**：文案随目标面变化、两面互不相同、简短。
/// 日志面显示「切换到个人十大任务」，另一面显示「切换到日志」。
/// 说明同时作为 `Tooltip`（悬停/长按/首次呈现可发现）与无障碍名称，
/// 不让用户只凭一个图标去猜作用。命中范围 48×48（≥ 最小触摸尺寸）。
class JournalFlipButton extends StatelessWidget {
  const JournalFlipButton({
    super.key,
    required this.face,
    required this.onPressed,
  });

  final JournalFace face;
  final VoidCallback onPressed;

  /// 文案的唯一来源；与 `JournalFaceController.flipTooltip` 一致。
  static String tooltipFor(JournalFace face) =>
      JournalFaceTooltip.forFace(face);

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final String tooltip = tooltipFor(face);
    return Semantics(
      button: true,
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        child: Material(
          color: colors.paper,
          shape: CircleBorder(
            side: BorderSide(color: colors.ink, width: AppStroke.hair),
          ),
          elevation: 0,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onPressed,
            child: SizedBox(
              width: AppIconSize.headerHit,
              height: AppIconSize.headerHit,
              // 「↔」由同一系列的两个方向折线拼出，不引入第二套图标语言。
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  PaperIcon(
                    PaperGlyph.chevronLeft,
                    size: AppIconSize.action,
                    color: colors.ink,
                  ),
                  PaperIcon(
                    PaperGlyph.chevronRight,
                    size: AppIconSize.action,
                    color: colors.ink,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
