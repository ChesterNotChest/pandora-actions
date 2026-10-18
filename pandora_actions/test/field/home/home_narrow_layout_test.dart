import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart' show AppSpace;
import 'package:pandora_actions/core/ui/paper_feedback.dart'
    show emptyRefreshSemanticsAction;
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/home/home_grid.dart';
import 'package:pandora_actions/field/features/home/home_models.dart';
import 'package:pandora_actions/field/features/home/home_repository.dart';

import 'home_audit_support.dart';

/// 主页四宫格在真实窄屏与 1.3 字号下的版式/可读性回归。
///
/// 断言的是用户能看到的结果：四格仍等大、标题不被截断、失败恢复按钮完整
/// 且触点不缩小、空态没有可见重试、读屏仍可经外层刷新协调重读。
void main() {
  const List<Size> viewports = <Size>[Size(360, 800), Size(390, 844)];
  const List<Brightness> brightnesses = <Brightness>[
    Brightness.light,
    Brightness.dark,
  ];

  group('360x800 / 390x844 · 1.3 · 失败态', () {
    for (final Size viewport in viewports) {
      for (final Brightness brightness in brightnesses) {
        final String label =
            '${viewportToken(viewport)} ${brightnessToken(brightness)}';

        testWidgets('$label：四格等大、标题与失败说明不截断、重试可完整到达', (
          WidgetTester tester,
        ) async {
          final HomeTestRepository repository = failedHomeRepository();
          await pumpHomeAudit(
            tester,
            repository: repository,
            viewport: viewport,
            brightness: brightness,
          );
          expect(tester.takeException(), isNull);

          _expectFourEqualCells(tester);
          for (final HomeSectionId id in HomeSectionId.values) {
            _expectTitleNotTruncated(tester, id);
            _expectSectionMessageNotTruncated(tester, id, '服务暂时不可用，请稍后重试。');
          }

          // 错误恢复仍在：每个失败格都有可见重试，触点为 48 高。
          expect(find.text('读取失败'), findsNWidgets(4));
          final Finder retries = find.widgetWithText(PaperButton, '重新读取');
          expect(retries, findsNWidgets(4));
          for (int i = 0; i < retries.evaluate().length; i++) {
            expect(tester.getSize(retries.at(i)).height, 48);
            final RenderParagraph label = tester.renderObject<RenderParagraph>(
              find.descendant(of: retries.at(i), matching: find.text('重新读取')),
            );
            expect(
              label.didExceedMaxLines,
              isFalse,
              reason: '失败重试的按钮文字不得被截成「重…」',
            );
          }

          // 1.3 字号下正文超过一格时，格内状态区必须可纵向滚动到按钮，
          // 而不是把按钮永久截在格底。滚到底后按钮完整落在格内容区内。
          final Finder cell = _cellOf(HomeSectionId.companyTasks);
          final Finder button = find.descendant(
            of: cell,
            matching: find.byType(PaperButton),
          );
          final Rect cellRect = tester.getRect(cell);
          final Finder scroller = find
              .descendant(of: cell, matching: find.byType(Scrollable))
              .first;
          final ScrollableState state = tester.state<ScrollableState>(scroller);
          debugPrint(
            'LAYOUT $label '
            'cell=${cellRect.height.toStringAsFixed(1)} '
            'buttonBottom=${tester.getRect(button).bottom.toStringAsFixed(1)} '
            'cellBottom=${cellRect.bottom.toStringAsFixed(1)} '
            'maxScroll=${state.position.maxScrollExtent.toStringAsFixed(1)}',
          );
          if (state.position.maxScrollExtent > 0) {
            await tester.drag(scroller, const Offset(0, -400));
            await tester.pump();
          }
          final Rect buttonRect = tester.getRect(button);
          expect(
            buttonRect.top,
            greaterThanOrEqualTo(cellRect.top),
            reason: '按钮不得被滚出格顶',
          );
          expect(
            buttonRect.bottom,
            lessThanOrEqualTo(cellRect.bottom + 0.5),
            reason: '滚到底后重试按钮必须完整可见，不能被格底裁切',
          );
        });
      }
    }
  });

  group('360x800 / 390x844 · 1.3 · 空态', () {
    for (final Size viewport in viewports) {
      for (final Brightness brightness in brightnesses) {
        final String label =
            '${viewportToken(viewport)} ${brightnessToken(brightness)}';

        testWidgets('$label：无可见重试，读屏刷新仍走页面下拉协调', (WidgetTester tester) async {
          final HomeTestRepository repository = emptyHomeRepository();
          await pumpHomeAudit(
            tester,
            repository: repository,
            viewport: viewport,
            brightness: brightness,
          );
          expect(tester.takeException(), isNull);

          _expectFourEqualCells(tester);
          expect(find.text('暂无内容'), findsNWidgets(3));
          expect(
            find.text(HomeSectionId.recentJournals.emptyTitle),
            findsOneWidget,
          );
          expect(find.text('重新读取'), findsNothing);
          expect(find.widgetWithText(PaperButton, '重新读取'), findsNothing);
          expect(find.widgetWithText(PaperButton, '写今天的日志'), findsOneWidget);
          for (final HomeSectionId id in HomeSectionId.values) {
            _expectTitleNotTruncated(tester, id);
            _expectSectionMessageNotTruncated(tester, id, id.emptyMessage);
            expect(
              find.descendant(
                of: _cellOf(id),
                matching: find.byWidgetPredicate(
                  (Widget widget) =>
                      widget is Semantics &&
                      widget.properties.customSemanticsActions?.containsKey(
                            emptyRefreshSemanticsAction,
                          ) ==
                          true,
                ),
              ),
              findsOneWidget,
              reason: '${id.name} 应保留不可见的等价刷新语义',
            );
          }

          // 触发左上格的辅助技术动作：走页面级 RefreshScope → 同一刷新协调，
          // 四格各重读一次（与下拉刷新相同），不产生额外请求路径。
          final Semantics semantics = tester.widget<Semantics>(
            find
                .descendant(
                  of: _cellOf(HomeSectionId.companyGoals),
                  matching: find.byWidgetPredicate(
                    (Widget widget) =>
                        widget is Semantics &&
                        widget.properties.customSemanticsActions?.containsKey(
                              emptyRefreshSemanticsAction,
                            ) ==
                            true,
                  ),
                )
                .first,
          );
          semantics
              .properties
              .customSemanticsActions![emptyRefreshSemanticsAction]!();
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 32));
          expect(repository.goalsCalls, 2);
          expect(repository.companyTaskCalls, 2);
          expect(repository.relatedCalls, 2);
          expect(repository.journalCalls, 2);
          // 刷新后仍是空态，仍没有可见重试；业务写日志入口保留。
          expect(find.text('重新读取'), findsNothing);
          expect(find.widgetWithText(PaperButton, '重新读取'), findsNothing);
          expect(find.widgetWithText(PaperButton, '写今天的日志'), findsOneWidget);
        });
      }
    }
  });

  group('360x800 / 390x844 · 1.3 · 有内容', () {
    for (final Size viewport in viewports) {
      for (final Brightness brightness in brightnesses) {
        final String label =
            '${viewportToken(viewport)} ${brightnessToken(brightness)}';

        testWidgets('$label：四格等大，标题与条目完整呈现', (WidgetTester tester) async {
          final HomeTestRepository repository = readyHomeRepository()
            ..related = <HomeTaskSummary>[
              for (int i = 1; i <= 10; i++)
                testTask('r$i', dueAt: DateTime(2026, 9, 20 + i)),
            ];
          await pumpHomeAudit(
            tester,
            repository: repository,
            viewport: viewport,
            brightness: brightness,
          );
          expect(tester.takeException(), isNull);

          _expectFourEqualCells(tester);
          for (final HomeSectionId id in HomeSectionId.values) {
            _expectTitleNotTruncated(tester, id);
          }
          expect(find.text('目标 g1'), findsOneWidget);
          expect(find.text('任务 t1'), findsOneWidget);
          expect(find.text('任务 r1'), findsOneWidget);
          expect(find.text('j1 的日志原文'), findsOneWidget);

          // 长列表仍在格内纵向滚动，不撑高格。
          final Finder cell = _cellOf(HomeSectionId.myRelatedTasks);
          final Finder stackScroller = find
              .descendant(
                of: find.descendant(
                  of: cell,
                  matching: find.byType(OverflowStack),
                ),
                matching: find.byType(Scrollable),
              )
              .first;
          final ScrollableState state = tester.state<ScrollableState>(
            stackScroller,
          );
          expect(state.position.maxScrollExtent, greaterThan(0));
        });
      }
    }
  });

  group('360x800 · 正常字号 1.0 · 失败态', () {
    for (final Brightness brightness in brightnesses) {
      testWidgets('${brightnessToken(brightness)}：恢复按钮首屏完整、无需滚动', (
        WidgetTester tester,
      ) async {
        await pumpHomeAudit(
          tester,
          repository: failedHomeRepository(),
          viewport: const Size(360, 800),
          brightness: brightness,
          textScale: 1.0,
        );
        expect(tester.takeException(), isNull);
        _expectFourEqualCells(tester);

        final Finder cell = _cellOf(HomeSectionId.companyTasks);
        final Rect cellRect = tester.getRect(cell);
        final Finder button = find.descendant(
          of: cell,
          matching: find.byType(PaperButton),
        );
        final Rect buttonRect = tester.getRect(button);
        expect(tester.getSize(button).height, 48);
        final RenderParagraph label = tester.renderObject<RenderParagraph>(
          find.descendant(of: button, matching: find.text('重新读取')),
        );
        expect(label.didExceedMaxLines, isFalse);
        expect(buttonRect.top, greaterThanOrEqualTo(cellRect.top));
        expect(
          buttonRect.bottom,
          lessThanOrEqualTo(cellRect.bottom - AppSpace.xs + 0.5),
          reason: '正常字号下按钮应完整落在卡片内容区，不贴边裁切',
        );
        final Finder scroller = find
            .descendant(of: cell, matching: find.byType(Scrollable))
            .first;
        final ScrollableState state = tester.state<ScrollableState>(scroller);
        expect(state.position.maxScrollExtent, 0, reason: '正常字号下失败说明与按钮应一屏放下');
      });
    }
  });

  testWidgets('360x800 · 1.3：失败说明变长时格内可滚动到完整重试按钮', (WidgetTester tester) async {
    final HomeTestRepository repository = failedHomeRepository()
      ..companyTasksError = const FieldHomeFailure(
        HomeFailureKind.unknown,
        '服务暂时不可用，请稍后重试。请检查网络连接后再试；也可以稍后下拉刷新本页。',
      );
    await pumpHomeAudit(
      tester,
      repository: repository,
      viewport: const Size(360, 800),
      brightness: Brightness.light,
    );
    expect(tester.takeException(), isNull);

    final Finder cell = _cellOf(HomeSectionId.companyTasks);
    final Finder scroller = find
        .descendant(of: cell, matching: find.byType(Scrollable))
        .first;
    final ScrollableState state = tester.state<ScrollableState>(scroller);
    expect(
      state.position.maxScrollExtent,
      greaterThan(0),
      reason: '长说明必须交给格内纵向滚动，而不是撑高格或截断',
    );

    final Finder button = find.descendant(
      of: cell,
      matching: find.byType(PaperButton),
    );
    await tester.drag(scroller, const Offset(0, -400));
    await tester.pump();
    final Rect cellRect = tester.getRect(cell);
    final Rect buttonRect = tester.getRect(button);
    expect(buttonRect.top, greaterThanOrEqualTo(cellRect.top));
    expect(buttonRect.bottom, lessThanOrEqualTo(cellRect.bottom + 0.5));
    expect(tester.getSize(button).height, 48);
  });

  testWidgets('360x800 · 1.3：空态辅助刷新不叠加并发请求', (WidgetTester tester) async {
    final HomeTestRepository repository = emptyHomeRepository();
    await pumpHomeAudit(
      tester,
      repository: repository,
      viewport: const Size(360, 800),
      brightness: Brightness.light,
    );
    expect(repository.goalsCalls, 1);

    // 让四个读取都停在在途状态，再连续触发两次辅助刷新。
    repository.goalsGate = Completer<List<HomeGoalSummary>>();
    repository.companyTasksGate = Completer<List<HomeTaskSummary>>();
    repository.relatedGate = Completer<List<HomeTaskSummary>>();
    repository.journalsGate = Completer<List<HomeJournalSummary>>();

    final Finder action = find
        .descendant(
          of: _cellOf(HomeSectionId.companyGoals),
          matching: find.byWidgetPredicate(
            (Widget widget) =>
                widget is Semantics &&
                widget.properties.customSemanticsActions?.containsKey(
                      emptyRefreshSemanticsAction,
                    ) ==
                    true,
          ),
        )
        .first;
    final VoidCallback refreshAction = tester
        .widget<Semantics>(action)
        .properties
        .customSemanticsActions![emptyRefreshSemanticsAction]!;

    // 连续触发两次：第一次让 UI 进入读取中，动作本身仍指同一刷新协调。
    refreshAction();
    await tester.pump();
    refreshAction();
    await tester.pump();

    // 第二次触发与在途刷新合并，不能为同一数据叠加第二组请求。
    expect(repository.goalsCalls, 2);
    expect(repository.companyTaskCalls, 2);
    expect(repository.relatedCalls, 2);
    expect(repository.journalCalls, 2);

    repository.goalsGate!.complete(const <Never>[]);
    repository.companyTasksGate!.complete(const <Never>[]);
    repository.relatedGate!.complete(const <Never>[]);
    repository.journalsGate!.complete(const <Never>[]);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 32));
    expect(find.text('暂无内容'), findsNWidgets(3));
    expect(find.text(HomeSectionId.recentJournals.emptyTitle), findsOneWidget);
  });
}

Finder _cellOf(HomeSectionId id) => find.byKey(HomeSectionCard.keyFor(id));

void _expectFourEqualCells(WidgetTester tester) {
  final Size first = tester.getSize(_cellOf(HomeSectionId.companyGoals));
  for (final HomeSectionId id in HomeSectionId.values) {
    expect(tester.getSize(_cellOf(id)), first, reason: id.name);
  }
}

void _expectTitleNotTruncated(WidgetTester tester, HomeSectionId id) {
  final Finder title = find.descendant(
    of: _cellOf(id),
    matching: find.text(id.title),
  );
  expect(title, findsOneWidget, reason: id.name);
  final RenderParagraph paragraph = tester.renderObject<RenderParagraph>(title);
  expect(
    paragraph.didExceedMaxLines,
    isFalse,
    reason: '${id.name} 标题在窄格中不得被截断',
  );
}

void _expectSectionMessageNotTruncated(
  WidgetTester tester,
  HomeSectionId id,
  String message,
) {
  final Finder text = find.descendant(
    of: _cellOf(id),
    matching: find.text(message),
  );
  expect(text, findsOneWidget, reason: id.name);
  final RenderParagraph paragraph = tester.renderObject<RenderParagraph>(text);
  expect(paragraph.didExceedMaxLines, isFalse, reason: '${id.name} 说明不得被截断');
}
