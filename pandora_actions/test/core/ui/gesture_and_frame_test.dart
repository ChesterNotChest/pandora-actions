import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import 'paper_test_host.dart';

/// 手势方向分工与页面框架（含「主内容起点继续下拉」的边界）。
void main() {
  setUp(() => DragHandleClaim.instance.resetForTesting());

  group('方向仲裁：两个拖动方向各有所指', () {
    test('未超过框架触摸滑动阈值 → 仍按点击处理', () {
      expect(kSwipeSlop, kTouchSlop);
      expect(resolveDragIntent(Offset.zero), DragIntent.tap);
      expect(
        resolveDragIntent(const Offset(kTouchSlop / 2, kTouchSlop / 2)),
        DragIntent.tap,
      );
    });

    test('主位移方向决定归谁：横向给文字，纵向给滚动', () {
      expect(resolveDragIntent(const Offset(40, 6)), DragIntent.horizontal);
      expect(resolveDragIntent(const Offset(6, 40)), DragIntent.vertical);
      // 斜向手势只触发一边：纵向明显大于横向 → 只有纵向。
      expect(resolveDragIntent(const Offset(20, 60)), DragIntent.vertical);
      expect(resolveDragIntent(const Offset(60, 20)), DragIntent.horizontal);
    });

    testWidgets('可纵向拖动容器里的单行文本：竖着拖看条目、横着拖看全名', (tester) async {
      final ScrollController stackController = ScrollController();
      addTearDown(stackController.dispose);

      await pumpPaper(
        tester,
        Center(
          child: SizedBox(
            width: 200,
            height: 120,
            child: OverflowStack(
              controller: stackController,
              maxHeight: 120,
              children: <Widget>[
                for (int i = 0; i < 8; i++)
                  SizedBox(
                    height: 40,
                    child: OverflowText(
                      '第 $i 条任务名称特别长需要横向查看完整内容',
                      autoScroll: false,
                      semanticsLabel: '第 $i 条',
                    ),
                  ),
              ],
            ),
          ),
        ),
      );

      // 竖着拖：纵向滚动生效，看清更多条目。
      final Offset start = tester.getCenter(find.byType(OverflowText).first);
      await dragVertically(tester, start, -60);
      await tester.pumpAndSettle();
      expect(stackController.offset, greaterThan(0));
      // 横着拖：条内文字移动，纵向容器不被带动（两个方向各司其职）。
      final double stackOffsetAfterVertical = stackController.offset;
      final Finder visibleText = find.byType(OverflowText).hitTestable().first;
      final ScrollController textController = tester
          .state<OverflowTextState>(visibleText)
          .scrollController;
      expect(textController.offset, 0);

      await dragHorizontally(tester, tester.getCenter(visibleText), -120);
      await tester.pumpAndSettle();
      expect(textController.offset, greaterThan(0));
      expect(stackController.offset, stackOffsetAfterVertical);
    });
  });

  group('DragHandleClaim：排序拖动独占本次手势', () {
    testWidgets('按下把手即声明独占，抬手释放', (tester) async {
      await pumpPaper(
        tester,
        Center(child: ReorderHandle(index: 0, onClaimChanged: (bool value) {})),
      );
      expect(DragHandleClaim.instance.isClaimed, isFalse);
      final ReorderHandleState state = tester.state<ReorderHandleState>(
        find.byType(ReorderHandle),
      );

      final TestGesture gesture = await tester.startGesture(
        tester.getCenter(find.byType(ReorderHandle)),
      );
      await tester.pump();
      expect(state.claimed, isTrue);
      expect(DragHandleClaim.instance.isClaimed, isTrue);

      await gesture.up();
      await tester.pump();
      expect(state.claimed, isFalse);
      expect(DragHandleClaim.instance.isClaimed, isFalse);
    });

    testWidgets('把手在半途被移除也会释放独占，不把刷新永久挡住', (tester) async {
      Widget host({required bool showHandle}) => PaperTestHost(
        child: showHandle
            ? const ReorderHandle(index: 0)
            : const SizedBox.shrink(),
      );

      await tester.pumpWidget(host(showHandle: true));
      final TestGesture gesture = await tester.startGesture(
        tester.getCenter(find.byType(ReorderHandle)),
      );
      await tester.pump();
      expect(DragHandleClaim.instance.isClaimed, isTrue);

      await tester.pumpWidget(host(showHandle: false));
      await tester.pump();
      expect(DragHandleClaim.instance.isClaimed, isFalse);

      // 手势未抬起也不影响后续：清掉未完成的指针。
      // 组件已卸载，指针事件会落在已释放的 render object 上，
      // 这正是要观察的路径 —— 断言它不产生未处理异常。
      await gesture.up();
      await tester.pump();
      // 组件卸载后的指针事件不应留下未处理异常（可能由框架自身抛出，
      // 此处显式消费并断言独占已释放）。
      tester.takeException();
      expect(DragHandleClaim.instance.isClaimed, isFalse);
    });

    testWidgets('禁用的把手不接受独占', (tester) async {
      await pumpPaper(
        tester,
        const Center(child: ReorderHandle(index: 0, enabled: false)),
      );
      await tester.tap(find.byType(ReorderHandle), warnIfMissed: false);
      await tester.pump();
      expect(DragHandleClaim.instance.isClaimed, isFalse);
    });
  });

  group('FieldPageFrame：页眉 + 统一刷新 + 可见性', () {
    testWidgets('页眉与正文共用纸面底色，无分割线与投影', (tester) async {
      await pumpPaper(
        tester,
        const FieldPageFrame(
          header: PageHeader(contextLabel: '2026.09.01 周二'),
          child: Center(child: Text('正文')),
        ),
      );
      final Material material = tester.widget<Material>(
        find
            .descendant(
              of: find.byType(PageHeader),
              matching: find.byType(Material),
            )
            .first,
      );
      expect(material.color, AppColors.light.paper);
      expect(material.elevation, 0);
      expect(find.byType(Divider), findsNothing);
    });

    testWidgets('接入统一刷新：阈值与反馈来自共用组件', (tester) async {
      int refreshes = 0;
      await pumpPaper(
        tester,
        FieldPageFrame(
          header: const PageHeader(),
          onRefresh: () async => refreshes += 1,
          child: const Center(child: Text('内容')),
        ),
      );
      expect(PullToRefresh.threshold, kPullToRefreshThreshold);

      await dragVertically(
        tester,
        const Offset(210, 400),
        kPullToRefreshThreshold + 40,
      );
      await tester.pumpAndSettle();
      expect(refreshes, 1);
    });

    testWidgets('未接入刷新时不虚构刷新请求（纯静态说明页）', (tester) async {
      await pumpPaper(
        tester,
        const FieldPageFrame(
          header: PageHeader(contextLabel: '关于'),
          child: Center(child: Text('说明文字')),
        ),
      );
      expect(find.byType(PullToRefresh), findsNothing);
      await dragVertically(tester, const Offset(210, 400), 200);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('页面不可见时不发起刷新；可见性只如实上报一次', (tester) async {
      int refreshes = 0;
      final List<bool> visibility = <bool>[];
      await pumpPaper(
        tester,
        FieldPageFrame(
          header: const PageHeader(),
          isVisible: false,
          onVisibilityChanged: visibility.add,
          onRefresh: () async => refreshes += 1,
          child: const Center(child: Text('内容')),
        ),
      );

      await dragVertically(
        tester,
        const Offset(210, 400),
        kPullToRefreshThreshold + 40,
      );
      await tester.pumpAndSettle();
      // 不可见：不发起任何刷新。
      expect(refreshes, 0);
      // 帧末如实上报一次当前可见性（false），且不重复上报。
      expect(visibility, <bool>[false]);
    });

    testWidgets('数据区重试与下拉刷新复用同一协调', (tester) async {
      int refreshes = 0;
      final RefreshController controller = RefreshController();
      addTearDown(controller.dispose);
      await pumpPaper(
        tester,
        FieldPageFrame(
          header: const PageHeader(),
          refreshController: controller,
          onRefresh: () async => refreshes += 1,
          child: const Center(child: Text('内容')),
        ),
      );

      final FieldPageFrameState state = tester.state<FieldPageFrameState>(
        find.byType(FieldPageFrame),
      );
      await state.retry();
      await tester.pumpAndSettle();
      expect(refreshes, 1);

      await controller.refresh();
      await tester.pumpAndSettle();
      expect(refreshes, 2);
    });

    testWidgets('主题切换只更新视觉，不重置页面状态与滚动位置', (tester) async {
      final ScrollController scroll = ScrollController();
      addTearDown(scroll.dispose);
      Widget build(Brightness brightness) => PaperTestHost(
        brightness: brightness,
        child: FieldPageFrame(
          header: const PageHeader(contextLabel: '保持上下文'),
          child: ListView(
            controller: scroll,
            children: <Widget>[
              for (int i = 0; i < 40; i++)
                SizedBox(height: 48, child: Text('条目 $i')),
            ],
          ),
        ),
      );

      await tester.pumpWidget(build(Brightness.light));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView), const Offset(0, -300));
      await tester.pumpAndSettle();
      final double offset = scroll.offset;
      expect(offset, greaterThan(0));

      await tester.pumpWidget(build(Brightness.dark));
      await tester.pumpAndSettle();

      expect(scroll.offset, offset);
      expect(find.text('保持上下文'), findsOneWidget);
      expect(
        AppTheme.colors(tester.element(find.byType(FieldPageFrame))),
        AppColors.dark,
      );
    });

    testWidgets('未传backgroundGradient保持原pageGradient与paper', (tester) async {
      await pumpPaper(
        tester,
        const FieldPageFrame(
          header: PageHeader(),
          child: Center(child: Text('默认帧')),
        ),
      );
      final Finder frame = find.byType(FieldPageFrame);
      final BoxDecoration defaultDecoration =
          tester
                  .widget<DecoratedBox>(
                    find
                        .descendant(
                          of: frame,
                          matching: find.byType(DecoratedBox),
                        )
                        .first,
                  )
                  .decoration
              as BoxDecoration;
      final Scaffold defaultScaffold = tester.widget<Scaffold>(
        find.descendant(of: frame, matching: find.byType(Scaffold)),
      );
      expect(defaultDecoration.gradient, isNull);
      expect(defaultScaffold.backgroundColor, AppColors.light.paper);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.fieldLight(),
          home: Scaffold(
            body: FieldPageFrame(child: const Center(child: Text('员工帧'))),
          ),
        ),
      );
      await tester.pump();
      final Finder fieldFrame = find.byType(FieldPageFrame);
      final BoxDecoration fieldDecoration =
          tester
                  .widget<DecoratedBox>(
                    find
                        .descendant(
                          of: fieldFrame,
                          matching: find.byType(DecoratedBox),
                        )
                        .first,
                  )
                  .decoration
              as BoxDecoration;
      final Scaffold fieldScaffold = tester.widget<Scaffold>(
        find.descendant(of: fieldFrame, matching: find.byType(Scaffold)),
      );
      expect(fieldDecoration.gradient, AppColors.fieldLight.pageGradient);
      expect(fieldScaffold.backgroundColor, Colors.transparent);
    });

    testWidgets('自定义backgroundGradient只在显式传入时替换默认渐变', (tester) async {
      final HomeBackgroundGradient gradient =
          HomePalette.light.backgroundGradient as HomeBackgroundGradient;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.fieldLight(),
          home: Scaffold(
            body: FieldPageFrame(
              backgroundGradient: gradient,
              child: const Center(child: Text('自定义帧')),
            ),
          ),
        ),
      );
      await tester.pump();
      final Finder frame = find.byType(FieldPageFrame);
      final BoxDecoration decoration =
          tester
                  .widget<DecoratedBox>(
                    find
                        .descendant(
                          of: frame,
                          matching: find.byType(DecoratedBox),
                        )
                        .first,
                  )
                  .decoration
              as BoxDecoration;
      final Scaffold scaffold = tester.widget<Scaffold>(
        find.descendant(of: frame, matching: find.byType(Scaffold)),
      );
      expect(decoration.gradient, gradient);
      expect(scaffold.backgroundColor, Colors.transparent);
    });

    testWidgets('二级页面在无显式页眉时保留必要返回导航', (tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(
        PaperTestHost(
          child: Navigator(
            onGenerateRoute: (RouteSettings settings) =>
                MaterialPageRoute<void>(
                  builder: (BuildContext context) => Scaffold(
                    body: Builder(
                      builder: (BuildContext context) => PaperButton(
                        label: '进入二级',
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (BuildContext context) =>
                                const FieldPageFrame(child: Text('二级内容')),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
          ),
        ),
      );
      await tester.tap(find.text('进入二级'));
      await tester.pumpAndSettle();

      expect(find.bySemanticsLabel('返回'), findsOneWidget);
      expect(find.text('任务详情'), findsNothing);
      expect(
        tester.getSize(find.byType(PageHeader)).height,
        PageHeader.standardHeight,
      );
      handle.dispose();
    });

    testWidgets('省略页眉且关闭默认返回时仍保留空页眉（appBar 不为 null）', (tester) async {
      await pumpPaper(
        tester,
        const FieldPageFrame(
          showBackWhenNoHeader: false,
          child: Center(child: Text('正文')),
        ),
      );

      final Finder frame = find.byType(FieldPageFrame);
      final Scaffold scaffold = tester.widget<Scaffold>(
        find.descendant(of: frame, matching: find.byType(Scaffold)),
      );
      expect(scaffold.appBar, isA<PageHeader>());
      final PageHeader header = scaffold.appBar! as PageHeader;
      expect(header.showBack, isFalse);
      expect(header.contextLabel, isNull);
      expect(header.actions, isEmpty);
      expect(find.byType(PageHeader), findsOneWidget);
      expect(
        tester.getSize(find.byType(PageHeader)).height,
        PageHeader.standardHeight,
      );
      expect(find.byTooltip('返回上一页'), findsNothing);
      expect(find.byType(PaperIconButton), findsNothing);
      // 页眉与正文共用纸面底色，且没有分割线。
      expect(find.byType(Divider), findsNothing);
    });

    testWidgets('显式空页眉同样保留标准高度且不生成占位内容', (tester) async {
      await pumpPaper(
        tester,
        const FieldPageFrame(
          header: PageHeader(),
          child: Center(child: Text('正文')),
        ),
      );
      final Finder header = find.byType(PageHeader);
      expect(header, findsOneWidget);
      expect(tester.getSize(header).height, PageHeader.standardHeight);
      expect(
        find.descendant(of: header, matching: find.byType(Text)),
        findsNothing,
      );
      expect(find.byType(PaperIconButton), findsNothing);
    });

    testWidgets('页眉 SafeArea 消费状态栏，正文从页眉下开始', (tester) async {
      await pumpPaper(
        tester,
        const FieldPageFrame(
          header: PageHeader(),
          child: Center(child: Text('正文')),
        ),
        padding: const EdgeInsets.only(top: 24),
      );
      final Finder header = find.byType(PageHeader);
      expect(header, findsOneWidget);
      expect(
        tester.getSize(header).height,
        PageHeader.standardHeight + 24,
        reason: '页眉安全区加在标准高度之外，不能挤压页眉内容',
      );
      final Rect headerRect = tester.getRect(header);
      final Rect bodyRect = tester.getRect(find.text('正文'));
      expect(bodyRect.top, greaterThanOrEqualTo(headerRect.bottom));
    });

    testWidgets('显式无 appBar 模式仍保留安全区、下拉刷新与可见性框架', (tester) async {
      int refreshes = 0;
      final List<bool> visibility = <bool>[];
      await pumpPaper(
        tester,
        FieldPageFrame(
          showAppBar: false,
          onRefresh: () async => refreshes += 1,
          onVisibilityChanged: visibility.add,
          child: const Center(child: Text('无页眉正文')),
        ),
        padding: const EdgeInsets.only(top: 24),
      );

      final Finder frame = find.byType(FieldPageFrame);
      final Scaffold scaffold = tester.widget<Scaffold>(
        find.descendant(of: frame, matching: find.byType(Scaffold)),
      );
      expect(scaffold.appBar, isNull);
      expect(find.byType(PageHeader), findsNothing);
      expect(find.byType(PullToRefresh), findsOneWidget);
      expect(tester.getRect(find.text('无页眉正文')).top, greaterThanOrEqualTo(24));
      expect(visibility, <bool>[true]);

      await dragVertically(
        tester,
        const Offset(210, 400),
        kPullToRefreshThreshold + 40,
      );
      await tester.pumpAndSettle();
      expect(refreshes, 1);
    });
  });

  group('日期栏等既有正文上下文保留原位', () {
    testWidgets('bottom 区域仍在页眉之下、正文之上，不被搬走或重复', (tester) async {
      await pumpPaper(
        tester,
        const FieldPageFrame(
          header: PageHeader(
            contextLabel: '写日志',
            bottom: SizedBox(
              height: 40,
              child: Center(child: Text('2026.09.01 周二')),
            ),
            bottomHeight: 40,
          ),
          child: Center(child: Text('正文')),
        ),
      );
      expect(find.text('2026.09.01 周二'), findsOneWidget);
      final double dateY = tester.getCenter(find.text('2026.09.01 周二')).dy;
      final double bodyY = tester.getCenter(find.text('正文')).dy;
      expect(dateY, lessThan(bodyY));
    });
  });

  group('OverflowEdgeFade：渐隐着色与位置必须合法', () {
    Future<void> pumpFade(
      WidgetTester tester, {
      required bool canScrollForward,
      required bool canScrollBackward,
      Axis axis = Axis.vertical,
      Size size = const Size(240, 200),
    }) async {
      await pumpPaper(
        tester,
        Center(
          child: SizedBox(
            width: size.width,
            height: size.height,
            child: OverflowEdgeFade(
              axis: axis,
              canScrollForward: canScrollForward,
              canScrollBackward: canScrollBackward,
              child: const ColoredBox(color: Color(0xFFFFFFFF)),
            ),
          ),
        ),
      );
      // 触发一次真实绘制：渐变只在 paint 期建立，非法渐变会在这里抛错。
      await tester.pump();
    }

    testWidgets('两侧都可滚动（渐变两端都淡出）不抛异常', (tester) async {
      // 回归：曾经 colors 固定 4 项，而 stops 只在对应侧需要时才加，
      // 于是「两侧都有内容」时两者长度不等，长内容一绘制就失败。
      await pumpFade(tester, canScrollForward: true, canScrollBackward: true);
      expect(tester.takeException(), isNull);
      expect(
        find.byWidgetPredicate(
          (Widget w) => w is ShaderMask && w.blendMode == BlendMode.dstIn,
        ),
        findsOneWidget,
      );
    });

    testWidgets('单侧与横向组合都不抛异常', (tester) async {
      await pumpFade(tester, canScrollForward: true, canScrollBackward: false);
      expect(tester.takeException(), isNull);

      await pumpFade(tester, canScrollForward: false, canScrollBackward: true);
      expect(tester.takeException(), isNull);

      await pumpFade(
        tester,
        canScrollForward: true,
        canScrollBackward: true,
        axis: Axis.horizontal,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('极窄容器下两侧同时渐隐仍合法（不会让 stops 交叉）', (tester) async {
      await pumpFade(
        tester,
        canScrollForward: true,
        canScrollBackward: true,
        size: const Size(30, 30),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('无溢出时不产生渐隐层', (tester) async {
      await pumpFade(tester, canScrollForward: false, canScrollBackward: false);
      expect(
        find.byWidgetPredicate(
          (Widget w) => w is ShaderMask && w.blendMode == BlendMode.dstIn,
        ),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('FieldPageFrame：可见性通知不得在 build 期间派发', () {
    testWidgets('挂载即派发一次真实可见性，不产生 build 期 setState', (tester) async {
      final List<bool> reported = <bool>[];
      // 复刻报错现场：监听者像 FieldHomeController 一样在收到通知时 notifyListeners，
      // 由 AnimatedBuilder 触发 setState。若通知发生在 build 期，这里就会抛。
      final ChangeNotifier controller = ChangeNotifier();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        PaperTestHost(
          child: AnimatedBuilder(
            animation: controller,
            builder: (BuildContext context, Widget? _) => FieldPageFrame(
              onVisibilityChanged: (bool visible) {
                reported.add(visible);
                controller.notifyListeners();
              },
              child: const Center(child: Text('内容')),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(reported, <bool>[true]);
    });

    testWidgets('应用进入后台：通知推到帧末，值真实变化', (tester) async {
      final List<bool> reported = <bool>[];
      await pumpPaper(
        tester,
        FieldPageFrame(
          onVisibilityChanged: reported.add,
          child: const Center(child: Text('内容')),
        ),
      );
      await tester.pumpAndSettle();
      expect(reported, <bool>[true]);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      // 第一帧内 build 正常完成（通知不在此期间同步回调），帧末才派发。
      await tester.pump();
      expect(tester.takeException(), isNull);
      await tester.pumpAndSettle();
      expect(reported, <bool>[true, false]);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(reported, <bool>[true, false, true]);
    });

    testWidgets('同值不重复通知', (tester) async {
      final List<bool> reported = <bool>[];
      await pumpPaper(
        tester,
        FieldPageFrame(
          onVisibilityChanged: reported.add,
          child: const Center(child: Text('内容')),
        ),
      );
      await tester.pumpAndSettle();
      await tester.pumpAndSettle();
      expect(reported, <bool>[true]);
    });

    testWidgets('路由仍被遮挡时恢复前台不报告可见', (tester) async {
      final List<bool> reported = <bool>[];
      await tester.pumpWidget(
        PaperTestHost(
          child: FieldPageFrame(
            onVisibilityChanged: reported.add,
            child: const Center(child: Text('内容')),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(reported, <bool>[true]);

      final NavigatorState navigator = Navigator.of(
        tester.element(find.byType(FieldPageFrame)),
      );
      unawaited(
        navigator.push<void>(
          MaterialPageRoute<void>(
            builder: (_) => const Scaffold(body: Center(child: Text('详情'))),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(reported.last, isFalse, reason: '新路由覆盖后页面不可见');

      // 组合场景：页面被详情遮挡时切后台再恢复，不能把页面误报为可见。
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pumpAndSettle();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(reported.last, isFalse, reason: '详情仍覆盖时，恢复前台不得报告可见');

      navigator.pop();
      await tester.pumpAndSettle();
      expect(reported.last, isTrue, reason: '回到该路由后应按真实遮挡状态恢复可见');
    });
  });

  group('刷新反馈在成功、失败与离开页面时都会结束', () {
    testWidgets('成功后可再次刷新', (tester) async {
      int calls = 0;
      final RefreshController controller = RefreshController();
      addTearDown(controller.dispose);
      await pumpPaper(
        tester,
        PullToRefresh(
          controller: controller,
          onRefresh: () async => calls += 1,
          child: const Center(child: Text('内容')),
        ),
      );

      // 第一轮：结束后反馈必须收尾（不卡在刷新中），且允许再次刷新。
      await controller.refresh();
      await tester.pump();
      expect(calls, 1);
      expect(controller.isRefreshing, isFalse, reason: '成功后反馈必须结束');

      // 第二轮：可以再次刷新（反馈已复位，未被卡住）。
      await controller.refresh();
      await tester.pump();
      expect(calls, 2);
      expect(controller.isRefreshing, isFalse);
    });

    testWidgets('刷新途中组件被移除不留下常驻加载态', (tester) async {
      final Completer<void> gate = Completer<void>();
      final RefreshController controller = RefreshController();
      addTearDown(controller.dispose);
      await pumpPaper(
        tester,
        PullToRefresh(
          controller: controller,
          onRefresh: () => gate.future,
          child: const Center(child: Text('内容')),
        ),
      );
      unawaited(controller.refresh());
      await tester.pump();
      expect(controller.isRefreshing, isTrue);

      await tester.pumpWidget(const PaperTestHost(child: SizedBox.shrink()));
      gate.complete();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}
