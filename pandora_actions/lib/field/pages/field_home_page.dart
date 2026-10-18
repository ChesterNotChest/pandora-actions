/// 员工端主页 —— 公司十大目标、公司十大任务、与自己有关联的任务、最近十天的日志。
///
/// 规格（`frontend--field-home`）在这个文件里体现为四件事：
///
/// 1. **固定四宫格**：两行两列、四格等大定高，任何状态下都不改格数、不撑高某一格；
/// 2. **只读**：页面不提供就地编辑，也没有「全部 / 查看全部」入口；
/// 3. **点击任务进入完整详情、点击日志进入只读全文**：走导航外壳公布的
///    `FieldPageActions`，页面内不展开、不弹窗、不盖浮层；
/// 4. **四格各自读取**：一格失败不影响其他格，失败给说明与重试，空结果与失败区分。
///
/// 数据来自可注入的 [FieldHomeRepository]。生产入口已接入真实适配器；独立控件未注入时，默认实现
/// [UnconnectedFieldHomeRepository] 对四个读取**真实失败**（不返回假数据、假空态
/// 或假成功）——这是依赖状态的真实呈现，不是演示回退。
library;

import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/ui/paper_ui.dart';
import '../features/home/home_controller.dart';
import '../features/home/home_grid.dart';
import '../features/home/home_models.dart';
import '../features/home/home_repository.dart';
import '../navigation/field_page_actions.dart';
import '../navigation/field_page_visibility.dart';

/// 员工端主页。
///
/// 与 `frontend--field-navigation` 锁定的构造 `const FieldHomePage({Key? key})`
/// 兼容：两个可选参数都可省略；省略 [repository] 时四格如实失败。
class FieldHomePage extends StatefulWidget {
  const FieldHomePage({super.key, this.repository, this.clock});

  /// 主页数据读取端口。`null` → 未连接真实后端，四格各自显示失败与重试。
  final FieldHomeRepository? repository;

  /// 业务时钟（默认东八区系统时间）；测试可注入固定「今天」。
  final FieldHomeClock? clock;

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
    clock: widget.clock,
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

  void _openJournal(HomeJournalSummary journal) {
    final FieldPageActions? actions = _actions;
    if (actions == null) {
      _reportActionUnavailable('日志只读全文');
      return;
    }
    actions.openJournalDetail(journal.id);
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
    return FieldPageFrame(
      header: PageHeader(
        actions: <HeaderAction>[
          if (_actions?.openTaskCreate != null)
            HeaderAction(
              glyph: PaperGlyph.plus,
              semanticLabel: '新建任务',
              tooltip: '新建任务',
              onPressed: _actions!.openTaskCreate,
            ),
        ],
      ),
      isVisible: visible,
      // 刷新只用共用下拉手势（阈值与反馈由 PullToRefresh 唯一定义）。
      onRefresh: _controller.refreshAll,
      onVisibilityChanged: _controller.setVisible,
      padding: const EdgeInsets.all(AppSpace.fieldPage),
      child: AnimatedBuilder(
        animation: _controller,
        builder: (BuildContext context, Widget? child) => HomeFourGrid(
          controller: _controller,
          onOpenTask: _openTask,
          onOpenJournal: _openJournal,
          cellScrollControllers: _cellScrollControllers,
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
