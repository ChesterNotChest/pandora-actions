import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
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
/// 外壳只画底部导航，不画页面内容；页眉、页眉中的双面切换与下拉刷新归各页面。
class FieldShell extends StatefulWidget {
  const FieldShell({
    super.key,
    required this.navigationShell,
    required this.location,
    this.onResetJournalBranchToRoot,
    this.tabs = FieldTabRegistry.descriptors,
  });

  /// go_router 提供的分支容器（内含五个栏各自的 Navigator）。
  final StatefulNavigationShell navigationShell;

  /// 外壳自身路由的位置（`StatefulShellRoute` builder 的 `state.uri`）。
  ///
  /// 只用来把「进了哪个日志面根」翻译成当前面。压在外壳之上的详情/只读全文
  /// 不会改变这一位置所表达的面根，因此从详情返回时日志面不会被重置。
  final String location;

  /// 把日志栏的 Navigator 弹回面根，用于从视图页眉进入个人十大任务前
  /// 先离开历史/下级日志等子路由。只弹子路由，不替换面根宿主，因此两面
  /// 已填的草稿仍留在原 State 中。
  final VoidCallback? onResetJournalBranchToRoot;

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

  /// 日志入口当前是哪一面。页眉切换动作与两个面共用同一个控制器。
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

  /// 视图页眉刚请求的面。进入日志栏时，位置同步必须让位给这次显式请求，
  /// 否则 `/journal` 会把用户刚点的「个人十大任务」重置回日志面。
  JournalFace? _requestedFace;

  /// 当前激活的栏：由分支容器的下标决定（详情压在外壳之上时也不变）。
  FieldBranch get activeBranch {
    final int index = widget.navigationShell.currentIndex;
    if (index < 0 || index >= branchOrder.length) return FieldBranch.home;
    return branchOrder[index];
  }

  /// 日志入口当前呈现的面。
  JournalFace get activeJournalFace => _journalFace.value;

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

  /// 用户按了页眉切换动作（或页面调用了 setJournalFace）→ 外壳重建，
  /// 作用域里的当前面与两个面随之更新；页眉动作本身由各面根页面从
  /// `journalFaceHeaderActions` 取得，不再由外壳叠加悬浮控件。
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
      _setFace(_requestedFace ?? FieldNavigationTarget.journalFaceOf(location));
    }
    // 显式请求只在真正进入面根时生效一次；普通的面根重建/详情返回不会
    // 再改写用户当前看到的面。
    _requestedFace = null;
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

  /// 视图页眉「个人十大任务」入口：切到日志栏并显示对应面。
  ///
  /// **不换路由**，只改面与栏：同一宿主里的两个面因此都保活，个人十大任务的
  /// 未保存名单/顺序、滚动位置与已加载数据不会因入口切换被销毁。面由外壳
  /// 持有的 [JournalFaceController] 驱动，和面根页眉的回落动作共用同一份状态。
  void _openJournalPersonalTopTasks() {
    // 日志栏可能停在历史/下级日志子路由；先弹回面根，否则 goBranch 回到的
    // 仍是子页，用户看不到个人十大任务面。popUntil 不替换面根宿主。
    widget.onResetJournalBranchToRoot?.call();
    final bool enteringJournal = activeBranch != FieldBranch.journal;
    _journalFace.show(JournalFace.personalTopTasks);
    if (enteringJournal) {
      _requestedFace = JournalFace.personalTopTasks;
      _selectBranch(FieldBranch.journal);
    }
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
            // 待审核入口复用既有总表，只带初始状态查询参数；是否可点仍由
            // 首页按服务端授权总数决定，外壳不自行判断资格。
            openTaskReviews: () async {
              await context.push(FieldRoutes.taskOverviewPendingReview);
            },
            // 双面切换只改面，不换路由：另一面的草稿与位置必须保留。
            setJournalFace: _journalFace.show,
            goToBranch: _selectBranch,
            // 视图页眉的「个人十大任务」入口：切栏并改面，不换路由。
            openJournalPersonalTopTasks: _openJournalPersonalTopTasks,
          ),
          child: Scaffold(
            // 页面自己提供 PageHeader；外壳不再用 Stack 叠加右下角悬浮控件。
            // 切换动作固定在两面根页面的正常页眉中（见 journal_face_header.dart）。
            body: widget.navigationShell,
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
