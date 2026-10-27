import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/home/home_expanded_page.dart';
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
Future<void> _verifyFixedFailure(
  WidgetTester tester,
  Size viewport,
  Brightness brightness,
  double scale, {
  bool longFailure = false,
}) async {
  final repo = failedHomeRepository();
  if (longFailure) {
    final error = FieldHomeFailure(
      HomeFailureKind.unknown,
      '读取说明较长，请稍后重试。' * 40,
    );
    repo.goalsError = error;
    repo.companyTasksError = error;
    repo.relatedError = error;
    repo.journalError = error;
  }
  await pumpHomeAudit(
    tester,
    repository: repo,
    viewport: viewport,
    brightness: brightness,
    textScale: scale,
  );
  expect(tester.takeException(), isNull);
  _expectFourEqualCells(tester);
  for (final id in HomeSectionId.values) {
    _expectTitleNotTruncated(tester, id);
    final cell = _cellOf(id);
    expect(
      find.descendant(of: cell, matching: find.byType(Scrollable)),
      findsNothing,
    );
    final button = find.descendant(
      of: cell,
      matching: find.widgetWithText(PaperButton, '重新读取'),
    );
    expect(button, findsOneWidget);
    final area = tester.getRect(cell), hit = tester.getRect(button);
    expect(hit.height, 48);
    expect(hit.bottom, lessThanOrEqualTo(area.bottom + 0.5));
    expect(hit.top, greaterThanOrEqualTo(area.top));
  }
  final calls = repo.companyTaskCalls;
  repo.companyTasksError = null;
  await tester.tap(
    find.descendant(
      of: _cellOf(HomeSectionId.companyTasks),
      matching: find.text('重新读取'),
    ),
  );
  await tester.pumpAndSettle();
  expect(repo.companyTaskCalls, calls + 1);
  expect(repo.goalsCalls, 1);
  if (longFailure) {
    await tester.tap(find.text(HomeSectionId.companyGoals.title));
    await tester.pumpAndSettle();
    expect(find.byType(HomeExpandedPage), findsOneWidget);
    expect(find.text('读取说明较长，请稍后重试。' * 40), findsOneWidget);
  }
}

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
          await _verifyFixedFailure(tester, viewport, brightness, 1.3);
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
          final repo = readyHomeRepository()
            ..related = [for (int i = 1; i <= 12; i++) testTask('r$i')];
          await pumpHomeAudit(
            tester,
            repository: repo,
            viewport: viewport,
            brightness: brightness,
            textScale: 1.3,
          );
          expect(tester.takeException(), isNull);
          _expectFourEqualCells(tester);
          for (final id in HomeSectionId.values) {
            _expectTitleNotTruncated(tester, id);
            expect(
              find.descendant(
                of: _cellOf(id),
                matching: find.byType(Scrollable),
              ),
              findsNothing,
            );
          }
          expect(
            find.descendant(
              of: _cellOf(HomeSectionId.myRelatedTasks),
              matching: find.textContaining('+'),
            ),
            findsOneWidget,
          );
        });
      }
    }
  });

  group('360x800 · 正常字号 1.0 · 失败态', () {
    for (final Brightness brightness in brightnesses) {
      testWidgets('${brightnessToken(brightness)}：恢复按钮首屏完整、无需滚动', (
        WidgetTester tester,
      ) async {
        await _verifyFixedFailure(
          tester,
          const Size(360, 800),
          brightness,
          1.0,
        );
      });
    }
  });

  testWidgets('360x800 · 1.3：失败说明变长时格内可滚动到完整重试按钮', (WidgetTester tester) async {
    await _verifyFixedFailure(
      tester,
      const Size(360, 800),
      Brightness.light,
      1.3,
      longFailure: true,
    );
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

  testWidgets('fourAreasRemainTwoByTwoAcrossStates', (tester) async {
    Map<HomeSectionId, Rect> rectsOf(WidgetTester tester) =>
        <HomeSectionId, Rect>{
          for (final HomeSectionId id in HomeSectionId.values)
            id: tester.getRect(_cellOf(id)),
        };
    void expectTwoByTwo(Map<HomeSectionId, Rect> rects) {
      final Rect goals = rects[HomeSectionId.companyGoals]!;
      final Rect tasks = rects[HomeSectionId.companyTasks]!;
      final Rect related = rects[HomeSectionId.myRelatedTasks]!;
      final Rect journals = rects[HomeSectionId.recentJournals]!;
      expect(goals.top, closeTo(tasks.top, 0.5));
      expect(related.top, closeTo(journals.top, 0.5));
      expect(goals.left, closeTo(related.left, 0.5));
      expect(tasks.left, closeTo(journals.left, 0.5));
      expect(related.top, greaterThan(goals.bottom));
      expect(journals.top, greaterThan(tasks.bottom));
      expect(tasks.left, greaterThan(goals.right));
      expect(journals.left, greaterThan(related.right));
    }

    final HomeTestRepository ready = readyHomeRepository()
      ..related = [for (int i = 1; i <= 12; i++) testTask('r$i')];
    await pumpHomeAudit(
      tester,
      repository: ready,
      viewport: const Size(360, 800),
      brightness: Brightness.light,
      textScale: 1.3,
    );
    expect(tester.takeException(), isNull);
    _expectFourEqualCells(tester);
    final Map<HomeSectionId, Rect> readyRects = rectsOf(tester);
    expectTwoByTwo(readyRects);

    await pumpHomeAudit(
      tester,
      repository: emptyHomeRepository(),
      viewport: const Size(360, 800),
      brightness: Brightness.light,
      textScale: 1.3,
    );
    expect(tester.takeException(), isNull);
    final Map<HomeSectionId, Rect> emptyRects = rectsOf(tester);
    expectTwoByTwo(emptyRects);

    await pumpHomeAudit(
      tester,
      repository: failedHomeRepository(),
      viewport: const Size(360, 800),
      brightness: Brightness.light,
      textScale: 1.3,
    );
    expect(tester.takeException(), isNull);
    final Map<HomeSectionId, Rect> failedRects = rectsOf(tester);
    expectTwoByTwo(failedRects);

    for (final HomeSectionId id in HomeSectionId.values) {
      expect(emptyRects[id]!.left, closeTo(readyRects[id]!.left, 0.5));
      expect(emptyRects[id]!.top, closeTo(readyRects[id]!.top, 0.5));
      expect(failedRects[id]!.left, closeTo(readyRects[id]!.left, 0.5));
      expect(failedRects[id]!.top, closeTo(readyRects[id]!.top, 0.5));
    }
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
