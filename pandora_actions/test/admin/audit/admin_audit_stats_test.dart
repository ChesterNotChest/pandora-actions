import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/audit/audit_models.dart';
import 'package:pandora_actions/admin/features/audit/audit_stats_models.dart';
import 'package:pandora_actions/admin/features/audit/audit_texts.dart';
import 'package:pandora_actions/admin/features/audit/widgets/audit_stats_panel.dart';

import 'audit_test_support.dart';

AuditStats _zeroStats() => auditStatsWith(
  const <String, ({int success, int failed})>{},
  asOf: auditStatsAsOf(),
);

Future<void> _pumpWithStats(
  WidgetTester tester, {
  required FakeAdminAuditRepository repository,
  Size viewport = const Size(1280, 1000),
}) async {
  await pumpAuditPage(tester, repository: repository, viewport: viewport);
  final toggle = find.byType(ExpansionTile);
  if (toggle.evaluate().isNotEmpty) {
    await tester.ensureVisible(toggle);
    await tester.tap(find.text('操作统计'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }
}

void main() {
  testWidgets('renders52WeeksWithMonthAndWeekdayLabels', (
    WidgetTester tester,
  ) async {
    final FakeAdminAuditRepository repository = FakeAdminAuditRepository(
      handler: (AuditQuery query) =>
          Future<AuditPage>.value(auditPageOf(const [])),
      statsHandler: () async => _zeroStats(),
    );
    await _pumpWithStats(tester, repository: repository);

    expect(find.byType(AuditResultWall), findsOneWidget);
    expect(find.text('周一'), findsOneWidget);
    expect(find.text('周三'), findsOneWidget);
    expect(find.text('周五'), findsOneWidget);
    expect(find.textContaining('月'), findsWidgets);
    // 业务日 2026-10-28（周三）：窗口 364 日，未来 4 日不渲染格子。
    expect(find.byType(AuditWallCell), findsNWidgets(360));
    expect(
      find.byKey(const ValueKey<String>('audit-wall-cell-2026-10-29')),
      findsNothing,
    );
  });

  testWidgets('mapsSuccessFailureEmptyAndMixedCellStyles', (
    WidgetTester tester,
  ) async {
    final AuditStats stats = auditStatsWith(
      <String, ({int success, int failed})>{
        '2026-09-07': (success: 1, failed: 0),
        '2026-09-08': (success: 2, failed: 0),
        '2026-09-09': (success: 3, failed: 0),
        '2026-09-10': (success: 4, failed: 0),
        '2026-09-14': (success: 0, failed: 1),
        '2026-09-15': (success: 0, failed: 2),
        '2026-09-16': (success: 0, failed: 3),
        '2026-09-17': (success: 0, failed: 4),
        '2026-09-21': (success: 2, failed: 2),
      },
      asOf: auditStatsAsOf(),
    );
    final FakeAdminAuditRepository repository = FakeAdminAuditRepository(
      handler: (AuditQuery query) =>
          Future<AuditPage>.value(auditPageOf(const [])),
      statsHandler: () async => stats,
    );
    await _pumpWithStats(tester, repository: repository);

    AuditWallCell cell(String date) => tester.widget<AuditWallCell>(
      find.byKey(ValueKey<String>('audit-wall-cell-$date')),
    );
    expect(cell('2026-09-22').color, AuditWallCellStyle.empty);
    for (int index = 0; index < 4; index++) {
      expect(
        cell('2026-09-${(7 + index).toString().padLeft(2, '0')}').color,
        AuditWallCellStyle.successColors[index],
      );
      expect(
        cell('2026-09-1${4 + index}').color,
        AuditWallCellStyle.failureColors[index],
      );
    }
    final AuditWallCell mixed = cell('2026-09-21');
    expect(mixed.gradient, isA<LinearGradient>());
    final LinearGradient gradient = mixed.gradient! as LinearGradient;
    expect(gradient.colors.first, AuditWallCellStyle.failureColors[1]);
    expect(gradient.colors.last, AuditWallCellStyle.successColors[1]);
  });

  testWidgets('tooltipAndSemanticsExposeCounts', (WidgetTester tester) async {
    final AuditStats stats = auditStatsWith(
      <String, ({int success, int failed})>{
        '2026-09-21': (success: 2, failed: 1),
      },
      asOf: auditStatsAsOf(),
    );
    final FakeAdminAuditRepository repository = FakeAdminAuditRepository(
      handler: (AuditQuery query) =>
          Future<AuditPage>.value(auditPageOf(const [])),
      statsHandler: () async => stats,
    );
    await _pumpWithStats(tester, repository: repository);

    final Finder cell = find.byKey(
      const ValueKey<String>('audit-wall-cell-2026-09-21'),
    );
    final Tooltip tooltip = tester.widget<Tooltip>(
      find.descendant(of: cell, matching: find.byType(Tooltip)),
    );
    expect(tooltip.message, contains('2026.09.21'));
    expect(tooltip.message, contains('成功 2'));
    expect(tooltip.message, contains('失败 1'));
    expect(tooltip.message, contains('总数 3'));
    expect(tooltip.message, contains('好坏参半'));

    final Iterable<Semantics> semantics = tester.widgetList<Semantics>(
      find.descendant(of: cell, matching: find.byType(Semantics)),
    );
    expect(
      semantics.any(
        (Semantics value) => value.properties.label?.contains('好坏参半') ?? false,
      ),
      isTrue,
    );
    expect(find.text(AuditTexts.legendNone), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(AuditWallLegend),
        matching: find.text(AuditTexts.legendSuccess),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(AuditWallLegend),
        matching: find.text(AuditTexts.legendFailure),
      ),
      findsOneWidget,
    );
    expect(find.text(AuditTexts.legendMixed), findsOneWidget);
    expect(find.textContaining('服务器存活'), findsNothing);
    expect(find.textContaining('运行状态'), findsNothing);
  });

  testWidgets('wideLayoutKeepsWallAndSummarySideBySide', (
    WidgetTester tester,
  ) async {
    final FakeAdminAuditRepository repository = FakeAdminAuditRepository(
      statsHandler: () async => _zeroStats(),
    );
    await _pumpWithStats(
      tester,
      repository: repository,
      viewport: const Size(1280, 1000),
    );

    final Rect wall = tester.getRect(find.byType(AuditResultWall));
    final Rect summary = tester.getRect(find.byKey(AuditStatsPanel.summaryKey));
    expect(wall.right, lessThanOrEqualTo(summary.left));
    expect(wall.top, lessThan(summary.bottom));
    expect(summary.top, lessThan(wall.bottom));
  });

  testWidgets('narrowWebScrollsWallWithoutShrinkingCells', (
    WidgetTester tester,
  ) async {
    final FakeAdminAuditRepository repository = FakeAdminAuditRepository(
      statsHandler: () async => _zeroStats(),
    );
    await _pumpWithStats(
      tester,
      repository: repository,
      viewport: const Size(640, 900),
    );

    final Finder horizontal = find.descendant(
      of: find.byType(AuditStatsPanel),
      matching: find.byWidgetPredicate(
        (Widget widget) =>
            widget is SingleChildScrollView &&
            widget.scrollDirection == Axis.horizontal,
      ),
    );
    expect(horizontal, findsOneWidget);
    final Finder cell = find.byType(AuditWallCell).first;
    expect(tester.getSize(cell).width, AuditResultWall.cellSize);
    expect(tester.takeException(), isNull);
  });

  testWidgets('wallTotalsAre52WeekAndSeparateFromListTotal', (
    WidgetTester tester,
  ) async {
    final FakeAdminAuditRepository repository = FakeAdminAuditRepository(
      handler: (AuditQuery query) => Future<AuditPage>.value(
        auditPageOf(<AuditEntry>[passwordResetEntry()], total: 3),
      ),
      statsHandler: () async =>
          auditStatsWith(<String, ({int success, int failed})>{
            '2026-09-21': (success: 499, failed: 1),
          }, asOf: auditStatsAsOf()),
    );
    await _pumpWithStats(tester, repository: repository);

    expect(find.text('500'), findsOneWidget);
    expect(find.text('最近 52 周'), findsOneWidget);
    expect(find.text('当前筛选共 3 条'), findsOneWidget);
    final int statsCalls = repository.statsCalls;

    await tester.enterText(
      find.byKey(const ValueKey<String>('audit-actor-keyword')),
      '张三',
    );
    await tester.tap(find.byKey(const ValueKey<String>('audit-apply')));
    await tester.pumpAndSettle();

    expect(repository.statsCalls, statsCalls);
    expect(find.text('500'), findsOneWidget);
  });

  testWidgets('dayCellDoesNotChangeListFilters', (WidgetTester tester) async {
    final FakeAdminAuditRepository repository = FakeAdminAuditRepository(
      handler: (AuditQuery query) => Future<AuditPage>.value(
        auditPageOf(<AuditEntry>[passwordResetEntry()]),
      ),
      statsHandler: () async => _zeroStats(),
    );
    await _pumpWithStats(tester, repository: repository);
    final int listCalls = repository.callCount;

    final Finder cell = find.byKey(
      const ValueKey<String>('audit-wall-cell-2026-10-01'),
    );
    expect(cell, findsOneWidget);
    await tester.tap(cell, warnIfMissed: false);
    await tester.pumpAndSettle();

    expect(repository.callCount, listCalls);
    expect(find.text('当前筛选共 1 条'), findsOneWidget);
  });

  testWidgets('loadingUsesNeutralSkeletonNotGreenWall', (
    WidgetTester tester,
  ) async {
    final Completer<AuditStats> pending = Completer<AuditStats>();
    final FakeAdminAuditRepository repository = FakeAdminAuditRepository(
      statsHandler: () => pending.future,
    );
    tester.view.physicalSize = const Size(1280, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(auditPageHarness(repository: repository));
    await tester.pump();

    await tester.ensureVisible(find.byKey(AuditStatsPanel.skeletonKey));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(AuditStatsPanel.skeletonKey), findsOneWidget);
    expect(find.byType(AuditWallCell), findsNothing);
    expect(find.text(AuditTexts.statsLoading), findsOneWidget);

    pending.complete(_zeroStats());
    await tester.pumpAndSettle();
    expect(find.byKey(AuditStatsPanel.skeletonKey), findsNothing);
    expect(find.byType(AuditWallCell), findsWidgets);
  });

  testWidgets('zeroWindowShowsGrayWallAndZeroTotals', (
    WidgetTester tester,
  ) async {
    final FakeAdminAuditRepository repository = FakeAdminAuditRepository(
      statsHandler: () async => _zeroStats(),
    );
    await _pumpWithStats(tester, repository: repository);

    expect(find.byKey(AuditStatsPanel.errorKey), findsNothing);
    expect(find.text(AuditTexts.deniedTitle), findsNothing);
    expect(find.text('0'), findsWidgets);
    final Iterable<AuditWallCell> cells = tester.widgetList<AuditWallCell>(
      find.byType(AuditWallCell),
    );
    expect(cells, isNotEmpty);
    expect(
      cells.every(
        (AuditWallCell cell) => cell.color == AuditWallCellStyle.empty,
      ),
      isTrue,
    );
    expect(cells.every((AuditWallCell cell) => cell.gradient == null), isTrue);
  });

  testWidgets('statsFailureShowsRetryAndNoWall', (WidgetTester tester) async {
    bool retry = false;
    final FakeAdminAuditRepository repository = FakeAdminAuditRepository(
      handler: (AuditQuery query) => Future<AuditPage>.value(
        auditPageOf(<AuditEntry>[passwordResetEntry()]),
      ),
      statsHandler: () async {
        if (!retry) {
          throw const AuditFailure(AuditFailureKind.server);
        }
        return _zeroStats();
      },
    );
    await _pumpWithStats(tester, repository: repository);

    expect(find.byKey(AuditStatsPanel.errorKey), findsOneWidget);
    expect(find.byKey(AuditStatsPanel.retryKey), findsOneWidget);
    expect(find.byType(AuditWallCell), findsNothing);
    expect(find.text('管理员甲（管理员）'), findsOneWidget);

    retry = true;
    await tester.ensureVisible(find.byKey(AuditStatsPanel.retryKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(AuditStatsPanel.retryKey));
    await tester.pumpAndSettle();
    expect(find.byKey(AuditStatsPanel.errorKey), findsNothing);
    expect(find.byType(AuditWallCell), findsWidgets);
  });

  testWidgets('statsForbiddenDeniesPageAndClearsWall', (
    WidgetTester tester,
  ) async {
    final FakeAdminAuditRepository repository = FakeAdminAuditRepository(
      handler: (AuditQuery query) => Future<AuditPage>.value(
        auditPageOf(<AuditEntry>[passwordResetEntry()], total: 3),
      ),
      statsHandler: () async {
        throw const AuditFailure(AuditFailureKind.forbidden);
      },
    );
    await _pumpWithStats(tester, repository: repository);

    expect(find.text(AuditTexts.deniedTitle), findsOneWidget);
    expect(find.byKey(AuditStatsPanel.summaryKey), findsNothing);
    expect(find.byType(AuditWallCell), findsNothing);
    expect(find.text('管理员甲（管理员）'), findsNothing);
    expect(find.text('当前筛选共 3 条'), findsNothing);
  });

  testWidgets('statsFailureKeepsListStateAndViceVersa', (
    WidgetTester tester,
  ) async {
    final FakeAdminAuditRepository statsFailed = FakeAdminAuditRepository(
      handler: (AuditQuery query) => Future<AuditPage>.value(
        auditPageOf(<AuditEntry>[passwordResetEntry()]),
      ),
      statsHandler: () async {
        throw const AuditFailure(AuditFailureKind.server);
      },
    );
    await _pumpWithStats(tester, repository: statsFailed);
    expect(find.text('管理员甲（管理员）'), findsOneWidget);
    expect(find.byKey(AuditStatsPanel.errorKey), findsOneWidget);

    final FakeAdminAuditRepository listFailed = FakeAdminAuditRepository(
      handler: (AuditQuery query) async {
        throw const AuditFailure(AuditFailureKind.server);
      },
      statsHandler: () async => _zeroStats(),
    );
    await _pumpWithStats(tester, repository: listFailed);
    expect(find.byType(AuditResultWall), findsOneWidget);
    expect(find.text(AuditTexts.errorTitle), findsOneWidget);
  });
}
