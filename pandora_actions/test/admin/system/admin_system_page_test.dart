import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/system/runtime_facts_source.dart';
import 'package:pandora_actions/admin/features/system/system_models.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import 'system_widget_test_support.dart';

/// 页眉返回动作：按返回图形与无障碍名称定位。
///
/// 名称与图形都来自 `frontend--design-language` 已冻结的公共契约
/// （`PaperIconButton.semanticLabel` / `PaperGlyph.back`），不依赖其内部结构。
Finder _headerBackAction() => find.byWidgetPredicate(
  (Widget widget) =>
      widget is PaperIconButton &&
      widget.glyph == PaperGlyph.back &&
      widget.semanticLabel.isNotEmpty,
);

/// 当前键盘焦点是否落在 [target] 子树内。
///
/// 组件自建焦点节点时（`FocusableActionDetector`），从焦点节点上下文向上查找
/// 是否经过目标元素，因此不依赖组件的内部节点名。
bool _focusInside(Finder target) {
  final Iterable<Element> targets = target.evaluate();
  if (targets.isEmpty) return false;

  final BuildContext? focused = FocusManager.instance.primaryFocus?.context;
  if (focused == null) return false;

  for (final Element candidate in targets) {
    bool reached = false;
    focused.visitAncestorElements((Element ancestor) {
      if (identical(ancestor, candidate)) {
        reached = true;
        return false;
      }
      return true;
    });
    if (reached) return true;
  }
  return false;
}

void main() {
  group('展示既有运行时信息（Requirement 展示既有运行时信息）', () {
    testWidgets('列出运行平台、构建模式与渲染器信息', (tester) async {
      final FakeRuntimeFactsSource source = FakeRuntimeFactsSource(
        platformIdentifier: 'windows',
        buildMode: RuntimeBuildMode.release,
        rendererName: 'CanvasKit',
        loadCount: <int>[],
      );
      await tester.pumpWidget(systemPageHarness(factsSource: source));
      await tester.pumpAndSettle();

      // 正文的信息分组标题（不是页眉页面名）。
      expect(find.text('本机可观测信息'), findsOneWidget);

      expect(find.text(RuntimeFactLabels.platform), findsOneWidget);
      expect(find.text(RuntimeFactLabels.buildMode), findsOneWidget);
      expect(find.text(RuntimeFactLabels.renderer), findsOneWidget);

      expect(find.text('Windows（windows）'), findsOneWidget);
      expect(find.text('release（发布构建）'), findsOneWidget);
      expect(find.text('CanvasKit'), findsOneWidget);

      // 一次构建只读一次运行环境，不产生重复读取或轮询。
      expect(source.loadCount, hasLength(1));
    });

    testWidgets('默认读数是真实运行环境，不出现演示或占位数据', (tester) async {
      await tester.pumpWidget(systemPageHarness());
      await tester.pumpAndSettle();

      // 测试进程是 debug 构建：本机读数必须与当前编译模式一致。
      expect(find.text(RuntimeBuildMode.debug.display), findsOneWidget);

      final RuntimeFacts facts = RuntimeFactsSource.forCurrentRuntime().load();
      expect(
        find.text('${facts.platformFamily.label}（${facts.platformDetail}）'),
        findsOneWidget,
      );

      for (final String forbidden in <String>[
        '演示',
        '示例',
        'mock',
        'TODO',
        '维护中',
        '部署渠道',
      ]) {
        expect(find.textContaining(forbidden), findsNothing);
      }
    });

    testWidgets('渲染器未由运行环境报告时如实说明，不写猜测值', (tester) async {
      await tester.pumpWidget(
        systemPageHarness(
          factsSource: FakeRuntimeFactsSource(rendererName: null),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(RuntimeFactLabels.notReported), findsOneWidget);
      expect(find.textContaining('CanvasKit'), findsNothing);
      expect(find.textContaining('skwasm'), findsNothing);
    });

    testWidgets('未知平台保留原始标识，不伪装成已知平台', (tester) async {
      await tester.pumpWidget(
        systemPageHarness(
          factsSource: FakeRuntimeFactsSource(platformIdentifier: 'plan9'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('plan9'), findsOneWidget);
      expect(
        find.textContaining(RuntimePlatformFamily.other.label),
        findsOneWidget,
      );
    });
  });

  group('返回管理端首页（Requirement 返回管理端首页）', () {
    testWidgets('正文返回入口触发返回动作', (tester) async {
      int taps = 0;
      await tester.pumpWidget(systemPageHarness(onBack: () => taps += 1));
      await tester.pumpAndSettle();

      final Finder back = find.widgetWithText(PaperButton, '返回首页');
      expect(back, findsOneWidget);
      await tester.ensureVisible(back);
      await tester.pumpAndSettle();
      await tester.tap(back);
      await tester.pumpAndSettle();

      expect(taps, 1);
    });

    testWidgets('页眉返回动作触发同一个返回动作', (tester) async {
      int taps = 0;
      await tester.pumpWidget(systemPageHarness(onBack: () => taps += 1));
      await tester.pumpAndSettle();

      final Finder back = _headerBackAction();
      expect(back, findsOneWidget);
      await tester.tap(back);
      await tester.pumpAndSettle();

      expect(taps, 1);
    });

    testWidgets('未注入返回动作时回退到外层导航栈，不抛异常', (tester) async {
      await tester.pumpWidget(systemPageHarness());
      await tester.pumpAndSettle();

      final Finder back = find.widgetWithText(PaperButton, '返回首页');
      await tester.ensureVisible(back);
      await tester.pumpAndSettle();
      await tester.tap(back);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('本机可观测信息'), findsOneWidget);
    });
  });

  group('页眉职责（不虚构刷新与远端）', () {
    testWidgets('不显示页面类型标题，也不提供刷新或远端入口', (tester) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      await tester.pumpWidget(systemPageHarness());
      await tester.pumpAndSettle();

      // 公共契约保证页眉永不提供刷新动作。
      expect(PageHeader.exposesRefreshAction, isFalse);
      // 本页是本地静态读数，没有可刷新数据源，因此不接入下拉刷新容器。
      expect(find.byType(PullToRefresh), findsNothing);
      expect(find.bySemanticsLabel('刷新'), findsNothing);
      // 无规格依据的远端与复制动作已删除。
      expect(find.text('远端运行信息'), findsNothing);
      expect(find.bySemanticsLabel('复制运行信息'), findsNothing);

      semantics.dispose();
    });
  });

  group('两主题、窄屏与文字缩放', () {
    testWidgets('浅色主题：三项事实与返回入口齐备', (tester) async {
      await tester.pumpWidget(
        systemPageHarness(
          factsSource: FakeRuntimeFactsSource(
            buildMode: RuntimeBuildMode.release,
            rendererName: 'CanvasKit',
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(RuntimeFactLabels.platform), findsOneWidget);
      expect(find.text(RuntimeFactLabels.buildMode), findsOneWidget);
      expect(find.text(RuntimeFactLabels.renderer), findsOneWidget);
      expect(find.widgetWithText(PaperButton, '返回首页'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('深色主题：同样完整呈现，不因主题差异丢信息', (tester) async {
      await tester.pumpWidget(
        systemPageHarness(
          factsSource: FakeRuntimeFactsSource(rendererName: null),
          brightness: Brightness.dark,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(RuntimeFactLabels.platform), findsOneWidget);
      expect(find.text(RuntimeFactLabels.buildMode), findsOneWidget);
      expect(find.text(RuntimeFactLabels.renderer), findsOneWidget);
      expect(find.text(RuntimeFactLabels.notReported), findsOneWidget);
      expect(find.widgetWithText(PaperButton, '返回首页'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('窄屏不溢出，长文本完整可读', (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        systemPageHarness(
          factsSource: FakeRuntimeFactsSource(
            platformIdentifier: 'windows',
            rendererName: 'CanvasKit',
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('本机可观测信息'), findsOneWidget);
      // 值列不截断：完整取值仍在树中可读。
      expect(find.text('Windows（windows）'), findsOneWidget);
      expect(
        tester.widget<Text>(find.text(RuntimeFactLabels.platform)).maxLines,
        1,
      );
    });

    testWidgets('文字放大 1.6 倍仍能读全且返回入口可用', (tester) async {
      tester.view.physicalSize = const Size(420, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        systemPageHarness(
          factsSource: FakeRuntimeFactsSource(rendererName: 'CanvasKit'),
          textScale: 1.6,
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text(RuntimeFactLabels.renderer), findsOneWidget);

      final Finder back = find.widgetWithText(PaperButton, '返回首页');
      await tester.ensureVisible(back);
      await tester.pumpAndSettle();
      expect(back, findsOneWidget);
    });
  });

  group('键盘可达', () {
    testWidgets('页眉返回动作可通过 Tab 获得焦点并用回车触发', (tester) async {
      int taps = 0;
      await tester.pumpWidget(systemPageHarness(onBack: () => taps += 1));
      await tester.pumpAndSettle();

      final Finder back = _headerBackAction();
      expect(back, findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();

      expect(_focusInside(back), isTrue, reason: '页眉返回动作应当可以通过 Tab 到达');

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(taps, 1);
    });

    testWidgets('正文返回按钮可通过 Tab 获得焦点并用回车触发', (tester) async {
      int taps = 0;
      await tester.pumpWidget(systemPageHarness(onBack: () => taps += 1));
      await tester.pumpAndSettle();

      final Finder back = find.widgetWithText(PaperButton, '返回首页');
      await tester.ensureVisible(back);
      await tester.pumpAndSettle();

      // 依次 Tab，直到焦点进入返回按钮（不假设页眉动作的数量）。
      bool reached = false;
      for (int i = 0; i < 8 && !reached; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        reached = _focusInside(back);
      }

      expect(reached, isTrue, reason: '正文返回按钮应当可以通过 Tab 到达');

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(taps, 1);
    });
  });
}
