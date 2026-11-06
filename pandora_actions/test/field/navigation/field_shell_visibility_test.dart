import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/navigation/field_page_visibility.dart';
import 'package:pandora_actions/field/navigation/field_routes.dart';

import 'support/field_navigation_harness.dart';

/// 覆盖 `frontend--field-navigation` 的「未选中页不产生常驻加载态与无效请求」
/// Requirement 的全部 Scenario。
///
/// 断言的是**外壳行为**：不可见的栏不构建、不加载、不呈现加载动画，
/// 切回最多加载一次。页面自身的读取协调归各页面 owner
/// （配合 `FieldPageScope` 的三行语义）。
void main() {
  group('可见性控制器（外壳传给页面的契约）', () {
    test('初始可见，代数为 0，作废原因为空', () {
      final controller = FieldPageVisibilityController();
      addTearDown(controller.dispose);

      expect(controller.isVisible, isTrue);
      expect(controller.generation.value, 0);
      expect(controller.invalidationReason, isNull);
      expect(controller.isCurrent(0), isTrue);
    });

    test('离开可见范围：标记不可见、给出作废原因、代号递增', () {
      final controller = FieldPageVisibilityController();
      addTearDown(controller.dispose);
      final token = controller.generation.value;

      controller.markHidden();

      expect(controller.visible.value, isFalse);
      expect(controller.invalidationReason, 'hidden');
      expect(
        controller.isCurrent(token),
        isFalse,
        reason: '在途读取必须能被识别为已作废，迟到的响应不得回写',
      );
    });

    test('切回可见：恢复可见、清空作废原因、再递增一次代数', () {
      final controller = FieldPageVisibilityController();
      addTearDown(controller.dispose);

      controller.markHidden();
      final hiddenGeneration = controller.generation.value;
      controller.markVisible();

      expect(controller.visible.value, isTrue);
      expect(controller.invalidationReason, isNull);
      expect(controller.generation.value, hiddenGeneration + 1);
    });

    test('重复作废是幂等的，不反复作废新一轮读取', () {
      final controller = FieldPageVisibilityController();
      addTearDown(controller.dispose);

      controller.markHidden();
      final first = controller.generation.value;
      controller.markHidden();
      controller.invalidate();
      expect(controller.generation.value, first);

      controller.markVisible();
      final resumed = controller.generation.value;
      controller.markVisible();
      expect(
        controller.generation.value,
        resumed,
        reason: '重复置为可见不应让页面的新读取立刻作废',
      );
    });

    test('控制器释放时可标记为 disposed', () {
      final controller = FieldPageVisibilityController();
      controller.invalidate('disposed');
      expect(controller.invalidationReason, 'disposed');
      controller.dispose();
    });
  });

  group('未选中页的加载与请求', () {
    testWidgets('未选中页不呈现加载动画', (tester) async {
      final harness = FieldNavigationHarness(pageFor: loadingFaces);
      addTearDown(harness.dispose);
      await harness.pump(tester);

      // 主页可见：主页自己的加载动画在（本轮假加载由测试显式结束，
      // 不会被时钟推进掉）；其它栏尚未构建，不会替它们呈现加载态。
      expect(
        find.byKey(LoadingProbe.spinnerKeyFor(FieldRoutes.home)),
        findsOneWidget,
      );
      expect(harness.probe<LoadingProbeState>('/').isLoading, isTrue);

      await harness.tapTab(tester, '公司');
      expect(
        find.byKey(LoadingProbe.spinnerKeyFor(FieldRoutes.home)),
        findsNothing,
        reason: '主页已不在可见范围，不应残留加载动画',
      );
      expect(
        find.byKey(LoadingProbe.spinnerKeyFor(FieldRoutes.calendar)),
        findsOneWidget,
        reason: '当前可见页自己的加载态仍应呈现',
      );
      expect(
        find.byKey(const ValueKey<String>('probe:/calendar')),
        findsOneWidget,
      );
    });

    testWidgets('未选中页不发无效请求，切回后只加载一次', (tester) async {
      final harness = FieldNavigationHarness(pageFor: loadingFaces);
      addTearDown(harness.dispose);
      await harness.pump(tester);

      final homeProbe = harness.probe<LoadingProbeState>('/');
      expect(homeProbe.loadStarts, 1, reason: '主页首次可见即加载一次');
      final startsAfterFirstVisit = homeProbe.loadStarts;

      // 切走再切回：期间不得继续发起请求，切回最多一次。
      await harness.tapTab(tester, '公司');
      expect(
        harness.probe<LoadingProbeState>('/').loadStarts,
        startsAfterFirstVisit,
        reason: '不可见期间不得发起请求',
      );

      await harness.tapTab(tester, '首页');
      final startsAfterReturn = harness
          .probe<LoadingProbeState>('/')
          .loadStarts;
      expect(
        startsAfterReturn,
        lessThanOrEqualTo(startsAfterFirstVisit + 1),
        reason: '切回最多再发起一次有意义的加载，不叠加重复请求',
      );
      expect(harness.visiblePage(), FieldRoutes.home);
      expect(harness.visiblePageCount(), 1);
    });

    testWidgets('整个会话中其它栏从未被构建过', (tester) async {
      final harness = FieldNavigationHarness(pageFor: loadingFaces);
      addTearDown(harness.dispose);
      await harness.pump(tester);

      await harness.tapTab(tester, '公司');
      for (final path in <String>[
        FieldRoutes.journal,
        FieldRoutes.ai,
        FieldRoutes.profile,
      ]) {
        expect(
          harness.isPageMounted(path),
          isFalse,
          reason: '$path 从未被访问，不应构建，也就不可能发请求',
        );
      }
      // 访问过的栏保活：主页仍在树里，只是不可见。
      expect(harness.isPageMounted(FieldRoutes.home), isTrue);
    });

    testWidgets('加载过程中离开可见范围：不再呈现进行中，切回按当前数据决定', (tester) async {
      final harness = FieldNavigationHarness(pageFor: loadingFaces);
      addTearDown(harness.dispose);
      await harness.pump(tester);

      final homeState = harness.probe<LoadingProbeState>('/');
      expect(homeState.loadCancelled, isFalse);
      expect(homeState.loadStarts, 1);
      expect(
        find.byKey(LoadingProbe.spinnerKeyFor(FieldRoutes.home)),
        findsOneWidget,
      );

      // 切到别的栏：主页离开可见范围，在途读取被作废；
      // 随后这一轮读取才返回 —— 必须被识别为过期，不得回写。
      await harness.tapTab(tester, '公司');
      homeState.finishLoad();
      await tester.pump();

      expect(
        find.byKey(LoadingProbe.spinnerKeyFor(FieldRoutes.home)),
        findsNothing,
        reason: '离开可见范围后，原加载不得仍呈现为进行中',
      );
      expect(
        harness.probe<LoadingProbeState>('/').loadCancelled,
        isTrue,
        reason: '页面必须收到「本轮已作废」并按真实原因结束',
      );

      // 切回：沿用同一个 State（保活），最多再发起一次有意义的加载。
      await harness.tapTab(tester, '首页');
      expect(
        harness.probe<LoadingProbeState>('/'),
        same(homeState),
        reason: '切回必须复用原 State，不重建页面',
      );
      expect(
        harness.probe<LoadingProbeState>('/').loadStarts,
        lessThanOrEqualTo(2),
      );
      expect(harness.visiblePage(), FieldRoutes.home);
    });

    testWidgets('被详情覆盖时来源页保活，弹回后仍是同一个 State', (tester) async {
      final harness = FieldNavigationHarness(pageFor: loadingFaces);
      addTearDown(harness.dispose);
      await harness.pump(tester);

      final homeState = harness.probe<LoadingProbeState>('/');

      // 详情是根 Navigator 上的 overlay：外壳与各栏都留在下面（在树里、被判 offstage）。
      await harness.push(tester, FieldRoutes.taskDetailPath('42'));
      expect(
        find.byType(LoadingProbe, skipOffstage: false),
        findsWidgets,
        reason: '来源栏仍在树里（保活），只是被详情覆盖',
      );

      await harness.pop(tester);
      expect(harness.probe<LoadingProbeState>('/'), same(homeState));
      expect(harness.visiblePage(), FieldRoutes.home);
      expect(homeState.isLoading, isTrue, reason: '本轮读取从未被打断，仍在进行中');
    });

    testWidgets('同一时刻至多一个顶层页面可见', (tester) async {
      final harness = FieldNavigationHarness(pageFor: loadingFaces);
      addTearDown(harness.dispose);
      await harness.pump(tester);

      for (final label in <String>['公司', '日志', 'AI 分析', '我的', '首页']) {
        await harness.tapTab(tester, label);
        expect(harness.visiblePageCount(), 1, reason: '点「$label」后应只有一个栏可见');
      }
    });
  });
}

/// 带加载态的探测页：把 `FieldPageScope` 的页面侧三行语义真实跑一遍。
Widget loadingFaces(BuildContext context, String path) =>
    LoadingProbe(key: ValueKey<String>('probe:$path'), path: path);

/// 一个**遵守可见性合同**的探测页。
///
/// 它做的事正是页面 owner 需要做的：
/// 不可见不起请求；起请求记住代数；回包时代数变了就丢弃。
///
/// 一轮「假加载」由**测试显式结束**（[LoadingProbeState.finishLoad]），
/// 不用定时器：`pumpAndSettle` 会推进假时钟，定时器会在断言之前就把加载跑完，
/// 让「进行中」无法被稳定观察；而且测试结束时未结算的定时器会被判为泄漏。
class LoadingProbe extends StatefulWidget {
  const LoadingProbe({super.key, required this.path});

  final String path;

  /// 该页**自己**的加载指示 Key。
  ///
  /// 必须按路径区分：所有探测页都会呈现加载态，用同一个 Key 断言会串页
  /// （「主页停了吗」会被另一个栏的加载指示答成「没停」）。
  static Key spinnerKeyFor(String path) =>
      ValueKey<String>('probe-loading:$path');

  @override
  State<LoadingProbe> createState() => LoadingProbeState();
}

class LoadingProbeState extends State<LoadingProbe> {
  int loadStarts = 0;

  bool _loading = false;
  bool _loaded = false;
  bool _loadCancelled = false;
  bool _disposed = false;
  int? _token;
  Completer<void>? _pending;

  /// 本轮加载是否已被作废（离开可见范围后不再呈现进行中）。
  bool get loadCancelled => _loadCancelled;

  /// 本轮是否仍呈现为「进行中」。
  bool get isLoading => _loading;

  /// 让当前这一轮假加载返回（测试显式调用）。
  void finishLoad() {
    final Completer<void>? pending = _pending;
    _pending = null;
    if (pending != null && !pending.isCompleted) pending.complete();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (FieldPageVisibilityScope.isPageVisible(context)) {
      _beginLoadIfIdle();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _token = null;
    _pending = null;
    super.dispose();
  }

  void _beginLoadIfIdle() {
    if (_loading || _loaded) return;
    final controller = FieldPageVisibilityScope.of(context);
    _token = controller.generation.value;
    loadStarts++;
    _loading = true;

    final Completer<void> pending = Completer<void>();
    _pending = pending;
    unawaited(
      pending.future.then((_) {
        if (!mounted || _disposed) return;
        final current = FieldPageVisibilityScope.of(context);
        if (!current.isCurrent(_token!)) {
          // 迟到的响应不得回写；如实结束「进行中」。
          setState(() {
            _loading = false;
            _loadCancelled = true;
          });
          return;
        }
        setState(() {
          _loading = false;
          _loaded = true;
        });
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = FieldPageVisibilityScope.of(context);
    final stillLoading =
        _loading && controller.isCurrent(_token ?? controller.generation.value);

    return ColoredBox(
      color: const Color(0xFFFFFFFF),
      child: Column(
        children: <Widget>[
          Text('probe:${widget.path}'),
          if (stillLoading)
            Padding(
              padding: const EdgeInsets.all(8),
              child: SizedBox(
                key: LoadingProbe.spinnerKeyFor(widget.path),
                width: 20,
                height: 20,
                child: const CircularProgressIndicator(),
              ),
            ),
          if (!stillLoading && _loadCancelled)
            const Text('probe-load-invalidated'),
        ],
      ),
    );
  }
}
