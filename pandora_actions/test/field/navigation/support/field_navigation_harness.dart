import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/navigation/field_branch.dart';
import 'package:pandora_actions/field/navigation/field_branch_visibility.dart';
import 'package:pandora_actions/field/navigation/field_routes.dart';
import 'package:pandora_actions/field/navigation/field_shell.dart';
import 'package:pandora_actions/field/navigation/journal_face.dart';
import 'package:pandora_actions/field/navigation/journal_face_header.dart';
import 'package:pandora_actions/field/navigation/journal_faces_host.dart';

import 'pump_support.dart';

export 'pump_support.dart';

/// 探测页：把栏名渲染成可查找的文本，并可注入「加载行为」。
///
/// 仅作**测试替身**（AGENT 指令第 4 条允许），不出现在生产代码里。
/// 真实页面由各页面 owner 提供，经 `FieldPageSlots` 接入生产路由。
///
/// 做成 StatefulWidget 是为了能用 `same(state)` 断言「保活＝同一个 State」，
/// 这正是切栏/翻转时最容易退化的地方。
class BranchProbe extends StatefulWidget {
  const BranchProbe({super.key, required this.branch, this.child});

  final FieldBranch branch;

  /// 额外内容，例如一个故意挂起的加载态。
  final Widget? child;

  @override
  State<BranchProbe> createState() => BranchProbeState();
}

class BranchProbeState extends State<BranchProbe> {
  /// 构建次数：用于断言「没有重建」。
  int buildCount = 0;

  @override
  Widget build(BuildContext context) {
    buildCount++;
    return ColoredBox(
      color: const Color(0xFFFFFFFF),
      child: Column(
        children: <Widget>[Text('probe:${widget.branch.name}'), ?widget.child],
      ),
    );
  }
}

/// 用**与生产相同的路由结构**（`StatefulShellRoute.indexedStack` + 五个 branch
/// + 根 Navigator 上的详情）搭出的测试外壳，页面换成可断言的探测页。
///
/// 为什么不直接 `pumpWidget(FieldApp)`：真实页面各自带未连接的数据端口与自己的
/// 页面级状态，无法据此断言「切栏后不加载、不呈现加载动画」这类**外壳行为**。
/// 这里外壳、分支结构、可见性判定与翻转控件都是同一份生产代码，
/// 只有页面内容被替换成会记录加载次数的探测页。
class FieldNavigationHarness {
  FieldNavigationHarness({this.pageFor});

  /// 允许测试为某个路径注入自定义页面（例如「日志页」与「个人十大任务面」
  /// 是两个不同的探测页）。返回 `null` 时用按栏生成的默认探测页。
  final Widget Function(BuildContext context, String path)? pageFor;

  /// 五个 branch 的 Navigator key，与生产路由表同样显式持有。
  final List<GlobalKey<NavigatorState>> branchKeys =
      List<GlobalKey<NavigatorState>>.generate(
        FieldShellState.branchOrder.length,
        (int index) => GlobalKey<NavigatorState>(debugLabel: 'branch$index'),
      );

  /// 惰性构建：字段初始化器里不能引用 `this`，所以放这里现建。
  late final GoRouter router = _buildRouter();

  GoRouter _buildRouter() => GoRouter(
    initialLocation: FieldRoutes.home,
    routes: <RouteBase>[
      // 根 Navigator 上的 overlay：与生产一致（详情压在外壳之上）。
      GoRoute(
        path: FieldRoutes.taskDetail,
        builder: (context, state) => _page(
          context,
          FieldRoutes.taskDetailPath(state.pathParameters['id'] ?? ''),
          FieldBranch.journal,
        ),
      ),
      GoRoute(
        path: FieldRoutes.journalHistoryDetail,
        builder: (context, state) => _page(
          context,
          FieldRoutes.journalDetailPath(state.pathParameters['id'] ?? ''),
          FieldBranch.journal,
        ),
      ),
      StatefulShellRoute.indexedStack(
        builder:
            (
              BuildContext context,
              GoRouterState state,
              StatefulNavigationShell navigationShell,
            ) => FieldShell(
              navigationShell: navigationShell,
              location: state.uri.toString(),
            ),
        branches: <StatefulShellBranch>[
          _branch(0, <RouteBase>[
            GoRoute(
              path: FieldRoutes.home,
              builder: (context, state) =>
                  _branchPage(context, FieldBranch.home, FieldRoutes.home),
            ),
          ]),
          _branch(1, <RouteBase>[
            GoRoute(
              path: FieldRoutes.calendar,
              builder: (context, state) => _branchPage(
                context,
                FieldBranch.calendar,
                FieldRoutes.calendar,
              ),
            ),
          ]),
          _branch(2, <RouteBase>[
            GoRoute(
              path: FieldRoutes.journal,
              builder: (context, state) => _branchPage(
                context,
                FieldBranch.journal,
                FieldRoutes.journal,
                child: JournalFacesHost(
                  initialFace: JournalFace.journal,
                  buildJournal: () =>
                      _page(context, FieldRoutes.journal, FieldBranch.journal),
                  buildPersonalTopTasks: () => _page(
                    context,
                    FieldRoutes.journalPersonalTopTasks,
                    FieldBranch.journal,
                  ),
                ),
              ),
              routes: <RouteBase>[
                GoRoute(
                  path: 'history',
                  builder: (context, state) => _branchPage(
                    context,
                    FieldBranch.journal,
                    FieldRoutes.journalHistory,
                  ),
                ),
              ],
            ),
            GoRoute(
              path: FieldRoutes.journalPersonalTopTasks,
              builder: (context, state) => _branchPage(
                context,
                FieldBranch.journal,
                FieldRoutes.journalPersonalTopTasks,
                child: JournalFacesHost(
                  initialFace: JournalFace.personalTopTasks,
                  buildJournal: () =>
                      _page(context, FieldRoutes.journal, FieldBranch.journal),
                  buildPersonalTopTasks: () => _page(
                    context,
                    FieldRoutes.journalPersonalTopTasks,
                    FieldBranch.journal,
                  ),
                ),
              ),
            ),
          ]),
          _branch(3, <RouteBase>[
            GoRoute(
              path: FieldRoutes.ai,
              builder: (context, state) =>
                  _branchPage(context, FieldBranch.ai, FieldRoutes.ai),
            ),
          ]),
          _branch(4, <RouteBase>[
            GoRoute(
              path: FieldRoutes.profile,
              builder: (context, state) => _branchPage(
                context,
                FieldBranch.profile,
                FieldRoutes.profile,
              ),
              routes: <RouteBase>[
                GoRoute(
                  path: 'edit',
                  builder: (context, state) => _branchPage(
                    context,
                    FieldBranch.profile,
                    FieldRoutes.profileEdit,
                  ),
                ),
                GoRoute(
                  path: 'password',
                  builder: (context, state) => _branchPage(
                    context,
                    FieldBranch.profile,
                    FieldRoutes.profilePassword,
                  ),
                ),
              ],
            ),
          ]),
        ],
      ),
    ],
  );

  StatefulShellBranch _branch(int index, List<RouteBase> routes) =>
      StatefulShellBranch(navigatorKey: branchKeys[index], routes: routes);

  Widget _branchPage(
    BuildContext context,
    FieldBranch branch,
    String path, {
    Widget? child,
  }) => FieldBranchPageScope(
    branch: branch,
    child: child ?? _page(context, path, branch),
  );

  Widget _page(BuildContext context, String path, FieldBranch branch) {
    final custom = pageFor?.call(context, path);
    final Widget page =
        custom ??
        BranchProbe(key: ValueKey<String>('probe:$path'), branch: branch);
    // 探测页也承担与真实面根相同的页眉职责；带自有页眉的专项页面不重复包裹。
    if (page is BranchProbe && FieldRoutes.isJournalFaceRoot(path)) {
      return Builder(
        builder: (BuildContext context) => FieldPageFrame(
          header: PageHeader(actions: journalFaceHeaderActions(context)),
          child: page,
        ),
      );
    }
    return page;
  }

  Future<void> pump(WidgetTester tester, {bool nestedRouter = false}) async {
    _tester = tester;
    _pumped = true;
    final Widget app = nestedRouter
        ? MaterialApp(
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            home: Router.withConfig(config: router),
          )
        : MaterialApp.router(
            // 用生产同一份主题：导航外观与图标取色都来自它，
            // 换成裸 ThemeData 就测不到真实外观。
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            routerConfig: router,
          );
    await tester.pumpWidget(app);
    await settle(tester);
  }

  /// 有限 pump（见顶层 [pumpFrames] 的说明）。
  Future<void> settle(
    WidgetTester tester, {
    int frames = 6,
    Duration step = const Duration(milliseconds: 100),
  }) async {
    _tester = tester;
    await pumpFrames(tester, frames: frames, step: step);
  }

  Future<void> go(WidgetTester tester, String location) async {
    _tester = tester;
    router.go(location);
    await settle(tester);
  }

  /// 与生产一致：详情/只读全文这类 overlay 一律 `push`（不是 `go`），
  /// 否则外壳与五个栏的 Navigator 会被整个换掉，保活与来源原位都无从谈起。
  Future<void> push(WidgetTester tester, String location) async {
    _tester = tester;
    router.push(location);
    await settle(tester);
  }

  /// 模拟详情/子页的返回（与页眉返回按钮同义）。
  Future<void> pop(WidgetTester tester) async {
    _tester = tester;
    router.pop();
    await settle(tester);
  }

  Future<void> tapTab(WidgetTester tester, String label) async {
    _tester = tester;
    await tester.tap(find.text(label).hitTestable().first);
    await settle(tester);
  }

  late WidgetTester _tester;

  bool _pumped = false;

  /// 取某个路径上的探测页 State（用于断言「加载了几次」这类行为）。
  T probe<T extends State>(String path) {
    final element = find
        .byKey(ValueKey<String>('probe:$path'), skipOffstage: false)
        .evaluate()
        .first;
    return (element as StatefulElement).state as T;
  }

  FieldShellState get shellState {
    // `skipOffstage: false`：详情/只读全文是根 Navigator 上的 overlay，
    // 压上去之后下面的外壳与各栏仍在树里但被判为 offstage——
    // 断言保活必须能看见它们。
    final element = find
        .byType(FieldShell, skipOffstage: false)
        .evaluate()
        .first;
    return (element as StatefulElement).state as FieldShellState;
  }

  /// 某个路径对应的探测页是否**当前可见**。
  bool isPageVisible(String path) => find
      .byKey(ValueKey<String>('probe:$path'))
      .hitTestable()
      .evaluate()
      .isNotEmpty;

  /// 某个路径对应的探测页是否**已经构建**（含不可见但保活的）。
  bool isPageMounted(String path) => find
      .byKey(ValueKey<String>('probe:$path'), skipOffstage: false)
      .evaluate()
      .isNotEmpty;

  /// 当前可见的栏根页面路径；没有可见栏根（例如停在详情页）时返回 `null`。
  String? visiblePage() {
    for (final root in FieldRoutes.shellRoots) {
      if (isPageVisible(root)) return root;
    }
    return null;
  }

  /// 当前可见的栏根页面数量。正常应恒为 0 或 1：不可能同时可见两个栏。
  int visiblePageCount() => FieldRoutes.shellRoots.where(isPageVisible).length;

  /// 测试收尾：先卸载整棵树（触发页面 `dispose`，并把仍在等待的测试替身定时器
  /// 结算掉，避免「Timer is still pending」），再销毁路由器 ——
  /// 顺序反了会让已挂载的 `Router` 引用一个已 dispose 的 `GoRouter`。
  Future<void> dispose() async {
    if (_pumped) {
      _pumped = false;
      await _tester.pumpWidget(const SizedBox.shrink());
      await _tester.pump(const Duration(milliseconds: 200));
    }
    router.dispose();
  }
}
