import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_feedback.dart'
    show emptyRefreshSemanticsAction;
import 'package:pandora_actions/core/ui/paper_ui.dart';

import 'paper_test_host.dart';

/// 定位卡片自身的装饰容器（同一棵树里有多张卡片时按子树精确定位）。
BoxDecoration cardDecoration(WidgetTester tester, Finder card) {
  final AnimatedContainer container = tester.widget<AnimatedContainer>(
    find.descendant(of: card, matching: find.byType(AnimatedContainer)),
  );
  return container.decoration! as BoxDecoration;
}

/// 定位按钮自身的装饰容器（避免整棵树里存在多个 AnimatedContainer 时歧义）。
BoxDecoration buttonDecoration(WidgetTester tester) {
  final AnimatedContainer container = tester.widget<AnimatedContainer>(
    find.descendant(
      of: find.byType(PaperButton),
      matching: find.byType(AnimatedContainer),
    ),
  );
  return container.decoration! as BoxDecoration;
}

/// 共用控件的外观与状态契约（`standard--frontend-visual-style` 组件状态）。
void main() {
  group('PaperButton：胶囊 + 状态', () {
    testWidgets('主要按钮为胶囊，圆角随高度取一半', (tester) async {
      await pumpPaper(tester, PaperButton(label: '保存', onPressed: () {}));
      final BoxDecoration decoration = buttonDecoration(tester);
      expect(decoration.borderRadius, AppRadius.pillOf(48));
      expect(decoration.borderRadius, BorderRadius.circular(24));
      expect(decoration.color, AppColors.light.ink);
      expect(tester.getSize(find.byType(PaperButton)).height, 48);
    });

    testWidgets('次要按钮：纸面底色 + 1 像素主文字色轮廓', (tester) async {
      await pumpPaper(
        tester,
        PaperButton(
          label: '取消',
          variant: PaperButtonVariant.secondary,
          onPressed: () {},
        ),
      );
      final BoxDecoration decoration = buttonDecoration(tester);
      expect(decoration.color, AppColors.light.paper);
      expect(decoration.border!.top.width, AppStroke.hair);
      expect(decoration.border!.top.color, AppColors.light.ink);
    });

    testWidgets('危险按钮：失败色实心 + 明确动作文字', (tester) async {
      await pumpPaper(
        tester,
        PaperButton(
          label: '退出登录',
          variant: PaperButtonVariant.danger,
          onPressed: () {},
        ),
      );
      final BoxDecoration decoration = buttonDecoration(tester);
      expect(decoration.color, AppColors.light.danger);
      expect(find.text('退出登录'), findsOneWidget);
      expect(decoration.borderRadius, AppRadius.pillOf(48));
    });

    testWidgets('禁用：不接受操作', (tester) async {
      await pumpPaper(tester, const PaperButton(label: '保存'));
      final Semantics semantics = tester.widget<Semantics>(
        find
            .descendant(
              of: find.byType(PaperButton),
              matching: find.byType(Semantics),
            )
            .first,
      );
      expect(semantics.properties.enabled, isFalse);
    });

    testWidgets('异步动作：显示进度并禁止重复提交，完成后恢复', (tester) async {
      int calls = 0;
      final Completer<void> gate = Completer<void>();
      await pumpPaper(
        tester,
        PaperButton(
          label: '提交',
          onPressed: () {
            calls += 1;
            return gate.future;
          },
        ),
      );

      await tester.tap(find.byType(PaperButton));
      await tester.pump();
      expect(calls, 1);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      final PaperButtonState state = tester.state<PaperButtonState>(
        find.byType(PaperButton),
      );
      expect(state.busy, isTrue);

      // 提交中重复点击不产生第二次提交。
      await tester.tap(find.byType(PaperButton), warnIfMissed: false);
      await tester.pump();
      expect(calls, 1);

      gate.complete();
      await settleAsync(tester);
      expect(calls, 1);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(state.busy, isFalse);
      expect(find.text('提交'), findsOneWidget);
    });

    testWidgets('失败不产生未处理异常，按钮回到可用状态（错误文字由调用方给出）', (tester) async {
      await pumpPaper(
        tester,
        PaperButton(
          label: '保存',
          onPressed: () async => throw StateError('保存失败'),
        ),
      );
      await tester.tap(find.byType(PaperButton));
      await settleAsync(tester);
      expect(tester.takeException(), isNull);
      expect(find.text('保存'), findsOneWidget);
    });

    testWidgets('键盘焦点有清晰轮廓', (tester) async {
      final FocusNode node = FocusNode();
      addTearDown(node.dispose);
      await pumpPaper(
        tester,
        PaperButton(label: '保存', focusNode: node, onPressed: () {}),
      );
      await tester.pumpAndSettle();
      final FocusableActionDetector detector = tester
          .widget<FocusableActionDetector>(
            find.descendant(
              of: find.byType(PaperButton),
              matching: find.byType(FocusableActionDetector),
            ),
          );
      // 焦点高亮由 FocusableActionDetector 提供（有焦点时额外套 2px 前景轮廓）。
      expect(detector.focusNode, node);
      expect(detector.enabled, isTrue);
      node.requestFocus();
      await tester.pumpAndSettle();
      expect(node.hasFocus, isTrue);
      expect(
        find.descendant(
          of: find.byType(PaperButton),
          matching: find.byType(DecoratedBox),
        ),
        findsWidgets,
      );
    });
  });

  group('PaperCard', () {
    testWidgets('内容表面、圆角 20；重点容器用 2 像素主文字色轮廓', (tester) async {
      await pumpPaper(
        tester,
        const Column(
          children: <Widget>[
            PaperCard(child: Text('普通')),
            PaperCard(emphasized: true, child: Text('重点')),
          ],
        ),
      );
      final BoxDecoration plain = cardDecoration(
        tester,
        find.ancestor(of: find.text('普通'), matching: find.byType(PaperCard)),
      );
      final BoxDecoration strong = cardDecoration(
        tester,
        find.ancestor(of: find.text('重点'), matching: find.byType(PaperCard)),
      );
      expect(plain.color, AppColors.light.surface);
      expect(plain.borderRadius, AppRadius.cardBorder);
      expect(plain.border!.top.width, AppStroke.hair);
      expect(strong.border!.top.width, AppStroke.strong);
      expect(strong.border!.top.color, AppColors.light.ink);
    });

    testWidgets('整卡可点时按点击语义呈现', (tester) async {
      // bySemanticsLabel 要求语义树已启用。
      final SemanticsHandle handle = tester.ensureSemantics();
      int taps = 0;
      await pumpPaper(
        tester,
        PaperCard(
          semanticLabel: '打开任务',
          onTap: () => taps += 1,
          child: const Text('任务标题'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('任务标题'));
      await tester.pump();
      expect(taps, 1);
      // 可点击卡片的可访问名称包含动作和内容，框架可合并子文本。
      expect(find.bySemanticsLabel(RegExp('打开任务')), findsOneWidget);
      handle.dispose();
    });
  });

  group('TaskStatusChip：四状态 + 完整状态名称', () {
    testWidgets('四种状态都显示完整名称，底色为低饱和半透明合成色', (tester) async {
      await pumpPaper(
        tester,
        const Column(
          children: <Widget>[
            TaskStatusChip(status: TaskStatus.pendingReview),
            TaskStatusChip(status: TaskStatus.rejected),
            TaskStatusChip(status: TaskStatus.ongoing),
            TaskStatusChip(status: TaskStatus.closed),
          ],
        ),
      );

      for (final TaskStatus status in TaskStatus.values) {
        expect(find.text(status.label), findsOneWidget);
      }

      final List<Container> chips = tester
          .widgetList<Container>(find.byType(Container))
          .toList();
      expect(chips.length, 4);
      for (int i = 0; i < 4; i++) {
        final BoxDecoration decoration = chips[i].decoration! as BoxDecoration;
        expect(
          decoration.color,
          AppColors.light.taskTint(TaskStatus.values[i]),
        );
        expect(decoration.borderRadius, AppRadius.chipBorder);
      }
    });

    testWidgets('状态型进度与状态名称同时显示', (tester) async {
      await pumpPaper(
        tester,
        const TaskStatusChip(status: TaskStatus.ongoing, progress: '3/5'),
      );
      expect(find.text('进行中 3/5'), findsOneWidget);
    });

    testWidgets('深色主题使用当前主题色板', (tester) async {
      await pumpPaper(
        tester,
        const TaskStatusChip(status: TaskStatus.rejected),
        brightness: Brightness.dark,
      );
      final BoxDecoration decoration =
          tester.widget<Container>(find.byType(Container)).decoration!
              as BoxDecoration;
      expect(decoration.color, AppColors.dark.taskTint(TaskStatus.rejected));
      expect(find.text('已驳回'), findsOneWidget);
    });
  });

  group('AsyncRegion：加载 / 空 / 失败 / 权限', () {
    testWidgets('加载态给出进行中说明', (tester) async {
      await pumpPaper(tester, const AsyncRegion(phase: AsyncPhase.loading));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('正在读取'), findsOneWidget);
    });

    testWidgets('空态不显示可见重试，读屏仍可触发同一刷新', (tester) async {
      int refreshes = 0;
      await pumpPaper(
        tester,
        AsyncRegion(
          phase: AsyncPhase.empty,
          emptyMessage: '本月还没有日志',
          onRefreshSemanticsAction: () => refreshes += 1,
        ),
      );
      expect(find.text('暂无数据'), findsOneWidget);
      expect(find.text('本月还没有日志'), findsOneWidget);
      // 空不是失败：不出现「重新读取」或任何可见按钮。
      expect(find.text('重新读取'), findsNothing);
      expect(find.byType(PaperButton), findsNothing);

      // 等价刷新以不可见自定义语义动作保留，且走同一个回调。
      final Semantics node = tester.widget<Semantics>(
        find.byWidgetPredicate(
          (Widget widget) =>
              widget is Semantics &&
              widget.properties.customSemanticsActions?.containsKey(
                    emptyRefreshSemanticsAction,
                  ) ==
                  true,
        ),
      );
      final Map<CustomSemanticsAction, VoidCallback> actions =
          node.properties.customSemanticsActions!;
      actions[emptyRefreshSemanticsAction]!();
      await tester.pump();
      expect(refreshes, 1);
    });

    testWidgets('空态的自定义刷新动作在真实语义树中可发现并触发', (tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      try {
        int refreshes = 0;
        await pumpPaper(
          tester,
          AsyncRegion(
            phase: AsyncPhase.empty,
            emptyMessage: '本月还没有日志',
            onRefreshSemanticsAction: () => refreshes += 1,
          ),
        );
        final SemanticsNode node = tester.semantics.find(find.text('暂无数据'));
        final int actionId = CustomSemanticsAction.getIdentifier(
          emptyRefreshSemanticsAction,
        );
        expect(
          node.getSemanticsData().customSemanticsActionIds,
          contains(actionId),
        );

        tester.binding.performSemanticsAction(
          ui.SemanticsActionEvent(
            type: SemanticsAction.customAction,
            viewId: tester.view.viewId,
            nodeId: node.id,
            arguments: actionId,
          ),
        );
        await tester.pump();
        expect(refreshes, 1);
      } finally {
        handle.dispose();
      }
    });

    testWidgets('空态的业务动作（新建 / 新增）仍然可见且真实生效', (tester) async {
      int creates = 0;
      int refreshes = 0;
      await pumpPaper(
        tester,
        AsyncRegion(
          phase: AsyncPhase.empty,
          emptyMessage: '还没有成员',
          emptyAction: PaperButton(
            label: '新增成员',
            onPressed: () => creates += 1,
          ),
          onRefreshSemanticsAction: () => refreshes += 1,
        ),
      );

      expect(find.text('新增成员'), findsOneWidget);
      expect(find.text('重新读取'), findsNothing);
      await tester.tap(find.text('新增成员'));
      await tester.pump();
      expect(creates, 1);
      // 刷新仍是辅助技术动作，不与业务动作混为同一个可见按钮。
      expect(refreshes, 0);
      expect(find.byType(PaperButton), findsOneWidget);
    });

    testWidgets('空态没有等价刷新回调时不伪造动作', (tester) async {
      await pumpPaper(
        tester,
        const AsyncRegion(phase: AsyncPhase.empty, emptyMessage: '暂无记录'),
      );
      expect(find.text('暂无记录'), findsOneWidget);
      expect(find.text('重新读取'), findsNothing);
      expect(find.byType(PaperButton), findsNothing);
      expect(
        find.byWidgetPredicate(
          (Widget widget) =>
              widget is Semantics &&
              (widget.properties.customSemanticsActions?.isNotEmpty ?? false),
        ),
        findsNothing,
      );
    });

    testWidgets('失败态：明确错误文字 + 数据区重试入口，且不与下拉刷新冲突', (tester) async {
      int retries = 0;
      await pumpPaper(
        tester,
        AsyncRegion(
          phase: AsyncPhase.failed,
          errorMessage: '网络不可达',
          onRetry: () => retries += 1,
        ),
      );
      expect(find.text('读取失败'), findsOneWidget);
      expect(find.text('网络不可达'), findsOneWidget);
      await tester.tap(find.text('重新读取'));
      await tester.pump();
      expect(retries, 1);
    });

    testWidgets('权限不足：文字说明 + 不给出越权动作', (tester) async {
      await pumpPaper(
        tester,
        const AsyncRegion(
          phase: AsyncPhase.denied,
          deniedMessage: '该日志仅本人与管理员可见',
        ),
      );
      expect(find.text('没有访问权限'), findsOneWidget);
      expect(find.text('该日志仅本人与管理员可见'), findsOneWidget);
      expect(find.text('重新读取'), findsNothing);
    });

    testWidgets('有旧数据时刷新：轻量提示，不遮旧内容、不把旧数据标为已更新', (tester) async {
      await pumpPaper(
        tester,
        const AsyncRegion(
          phase: AsyncPhase.ready,
          isRefreshing: true,
          child: Text('上一轮的数据'),
        ),
      );
      expect(find.text('上一轮的数据'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('ready + 刷新中 + 可滚动 child：内容仍拿到有界高度约束', (tester) async {
      // 回归：刷新条与滚动 child 同列时，child 必须保持有界高度约束，
      // 否则 ListView / SingleChildScrollView 会在无界高度下布局失败。
      await pumpPaper(
        tester,
        AsyncRegion(
          phase: AsyncPhase.ready,
          isRefreshing: true,
          child: ListView(
            children: <Widget>[
              for (int i = 0; i < 30; i++)
                SizedBox(height: 48, child: Center(child: Text('刷新中的第 $i 行'))),
            ],
          ),
        ),
      );

      expect(tester.takeException(), isNull, reason: '不得出现无界高度布局异常');
      expect(find.text('刷新中的第 0 行'), findsOneWidget);

      final ScrollableState scrollable = tester.state<ScrollableState>(
        find.byType(Scrollable),
      );
      // 有界：视口高度有效且内容确实可滚动。
      expect(scrollable.position.viewportDimension, greaterThan(0));
      expect(scrollable.position.maxScrollExtent, greaterThan(0));
      // 刷新条 + 内容整体不超过可用高度（child 只拿到剩余空间）。
      final double bodyBottom = tester.getRect(find.byType(Scaffold)).bottom;
      expect(
        tester.getRect(find.byType(Scrollable)).bottom,
        lessThanOrEqualTo(bodyBottom + 0.5),
      );

      // 有界约束下滚动照常工作。
      await tester.drag(find.byType(ListView), const Offset(0, -200));
      // 不用 pumpAndSettle：`_RefreshingBar` 的进度指示器持续动画，settle 永不返回。
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(scrollable.position.pixels, greaterThan(0));
      expect(tester.takeException(), isNull);
    });
  });

  group('PaperListFooter：加载 / 失败 / 末页', () {
    testWidgets('末页显式呈现，不呈现加载中', (tester) async {
      await pumpPaper(tester, const PaperListFooter(hasMore: false));
      expect(find.text('没有更多了'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets('失败给出重试且不显示为已到末尾', (tester) async {
      int retries = 0;
      await pumpPaper(
        tester,
        PaperListFooter(
          error: '下一页加载失败',
          hasMore: true,
          onRetry: () => retries += 1,
        ),
      );
      expect(find.textContaining('下一页加载失败'), findsOneWidget);
      expect(find.text('没有更多了'), findsNothing);
      await tester.tap(find.text('重新加载'));
      await tester.pump();
      expect(retries, 1);
    });
  });

  group('手绘图标：同一系列且随产物内嵌', () {
    testWidgets('全部图形可绘制且尺寸一致', (tester) async {
      await pumpPaper(
        tester,
        Wrap(
          children: <Widget>[
            for (final PaperGlyph glyph in PaperGlyph.values)
              PaperIcon(glyph, size: AppIconSize.action),
          ],
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.byType(PaperIcon), findsNWidgets(PaperGlyph.values.length));
      final Size size = tester.getSize(find.byType(PaperIcon).first);
      expect(size, const Size(AppIconSize.action, AppIconSize.action));
    });

    testWidgets('粉彩填色为同一系列角色，珊瑚强调色不承担操作识别', (tester) async {
      const AppColors colors = AppColors.light;
      expect(PaperIcon.pastelFor(PaperGlyph.home, colors), colors.butter);
      expect(PaperIcon.pastelFor(PaperGlyph.ai, colors), colors.lilac);
      expect(PaperIcon.pastelFor(PaperGlyph.journal, colors), colors.mint);
      // 图标笔画一致：24 单位栅格上 2 单位。
      expect(PaperIconPainter.grid, 24);
      expect(AppStroke.glyphStroke(PaperIconPainter.grid), 2);
    });

    testWidgets('图标动作有准确无障碍名称与命中范围', (tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      int taps = 0;
      await pumpPaper(
        tester,
        PaperIconButton(
          glyph: PaperGlyph.remove,
          semanticLabel: '从个人十大任务移出',
          tooltip: '移出后不再出现在名单中',
          onPressed: () => taps += 1,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('从个人十大任务移出'), findsOneWidget);
      expect(
        tester.getSize(find.byType(PaperIconButton)),
        const Size(AppIconSize.headerHit, AppIconSize.headerHit),
      );
      await tester.tap(find.byType(PaperIconButton));
      await tester.pump();
      expect(taps, 1);
      handle.dispose();
    });

    testWidgets('禁用的图标动作不接收操作', (tester) async {
      int taps = 0;
      await pumpPaper(
        tester,
        PaperIconButton(
          glyph: PaperGlyph.save,
          semanticLabel: '保存',
          enabled: false,
          onPressed: () => taps += 1,
        ),
      );
      await tester.tap(find.byType(PaperIconButton), warnIfMissed: false);
      await tester.pump();
      expect(taps, 0);
    });
  });

  group('表单字段：失败有明确文字与字段定位', () {
    testWidgets('校验失败给出错误文字，不只表现为边框变色', (tester) async {
      final GlobalKey<FormState> key = GlobalKey<FormState>();
      await pumpPaper(
        tester,
        PaperForm(
          formKey: key,
          child: PaperTextField(
            label: '任务名称',
            validator: (String? value) =>
                (value == null || value.isEmpty) ? '任务名称不能为空' : null,
          ),
        ),
      );

      final PaperFormState state = tester.state<PaperFormState>(
        find.byType(PaperForm),
      );
      final bool ok = await state.submit();
      await tester.pump();
      expect(ok, isFalse);
      expect(find.text('任务名称不能为空'), findsOneWidget);
      expect(state.summaryError, isNotNull);
    });

    testWidgets('输入框圆角 12、聚焦 2 像素轮廓来自统一主题', (tester) async {
      await pumpPaper(tester, const PaperTextField(label: '说明'));
      final TextField field = tester.widget<TextField>(find.byType(TextField));
      expect(field.decoration!.labelText, '说明');
      final ThemeData theme = Theme.of(
        tester.element(find.byType(PaperTextField)),
      );
      expect(
        (theme.inputDecorationTheme.focusedBorder! as OutlineInputBorder)
            .borderSide
            .width,
        AppStroke.strong,
      );
    });

    testWidgets('勾选有明确标记与说明', (tester) async {
      bool? value = false;
      await pumpPaper(
        tester,
        StatefulBuilder(
          builder: (BuildContext context, StateSetter setState) {
            return PaperCheckboxField(
              value: value,
              label: '整理九月复盘',
              description: '已勾选的任务会进入个人十大任务草稿',
              onChanged: (bool? next) => setState(() => value = next),
            );
          },
        ),
      );
      expect(find.byType(Checkbox), findsOneWidget);
      await tester.tap(find.byType(Checkbox));
      await tester.pump();
      expect(value, isTrue);
    });
  });

  group('布局辅助', () {
    testWidgets('空状态给出来由与可选动作', (tester) async {
      await pumpPaper(
        tester,
        PaperEmptyState(
          message: '本月还没有记录',
          action: PaperButton(label: '写今天', onPressed: () {}),
        ),
      );
      expect(find.text('暂无数据'), findsOneWidget);
      expect(find.text('本月还没有记录'), findsOneWidget);
      expect(find.text('写今天'), findsOneWidget);
    });

    testWidgets('区块标题使用 20 / 600 层级', (tester) async {
      await pumpPaper(
        tester,
        const PaperSectionTitle('公司十大任务', subtitle: '由管理端设置'),
      );
      final Text title = tester.widget<Text>(find.text('公司十大任务'));
      expect(title.style!.fontSize, 20);
      expect(title.style!.fontWeight, FontWeight.w600);
    });

    testWidgets('确认对话框：危险动作有明确文字', (tester) async {
      bool? confirmed;
      await pumpPaper(
        tester,
        Builder(
          builder: (BuildContext context) => PaperButton(
            label: '打开',
            onPressed: () async {
              confirmed = await showPaperConfirmDialog(
                context,
                title: '退出登录',
                message: '退出后需要重新登录才能继续使用。',
                confirmLabel: '退出登录',
                danger: true,
              );
            },
          ),
        ),
      );
      await tester.tap(find.text('打开'));
      // 不用 pumpAndSettle：确认按钮进入「提交中」后进度指示器持续动画，
      // settle 永远不会返回。逐帧推进到对话框可见即可。
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('退出登录'), findsWidgets);
      expect(find.text('退出后需要重新登录才能继续使用。'), findsOneWidget);
      expect(find.text('取消'), findsOneWidget);

      // 确认动作返回 true，且对话框关闭。
      await tester.tap(find.text('退出登录').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(confirmed, isTrue);
      expect(find.text('退出后需要重新登录才能继续使用。'), findsNothing);
    });
  });

  group('文字缩放与两主题', () {
    testWidgets('放大字体后按钮与标签仍可辨识', (tester) async {
      await pumpPaper(
        tester,
        Column(
          children: <Widget>[
            PaperButton(label: '保存草稿', onPressed: () {}),
            const TaskStatusChip(status: TaskStatus.pendingReview),
          ],
        ),
        textScale: 1.6,
      );
      expect(tester.takeException(), isNull);
      expect(find.text('保存草稿'), findsOneWidget);
      expect(find.text('待审核'), findsOneWidget);
    });

    testWidgets('深色主题下同一状态名称与含义不变', (tester) async {
      await pumpPaper(
        tester,
        const TaskStatusChip(status: TaskStatus.ongoing),
        brightness: Brightness.dark,
      );
      expect(find.text('进行中'), findsOneWidget);
      expect(TaskColor.accessibleLabel(TaskStatus.ongoing), '进行中');
      final ThemeData theme = Theme.of(
        tester.element(find.byType(TaskStatusChip)),
      );
      expect(theme.brightness, Brightness.dark);
      expect(
        AppTheme.colors(tester.element(find.byType(TaskStatusChip))),
        AppColors.dark,
      );
    });
  });
}
