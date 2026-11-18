import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/ui/task_status.dart';
import 'package:pandora_actions/field/style/field_visual_style.dart';
import 'package:pandora_actions/field/features/task_overview/task_overview_page.dart';
import 'package:pandora_actions/field/features/task_overview/task_overview_repository.dart';

class PinRepo implements TaskOverviewRepository {
  bool pinned = false;
  bool fail = false;
  int writes = 0;
  final pages = <int>[];
  Completer<void>? gate;
  @override
  Future<void> setPinned(String id, bool value) async {
    writes++;
    await gate?.future;
    if (fail) throw Exception('failed');
    pinned = value;
  }

  @override
  Future<OverviewPage> loadPage(
    int page, {
    Set<TaskStatus>? statuses,
    String? keyword,
    OverviewScope scope = OverviewScope.mine,
    OverviewPeriod period = OverviewPeriod.all,
  }) async {
    pages.add(page);
    return OverviewPage(
      items: [
        OverviewTask(
          id: '1',
          name: '任务一',
          status: TaskStatus.ongoing,
          deadline: DateTime(2026, 11, 18),
          pinned: pinned,
        ),
      ],
      total: 1,
      last: true,
    );
  }
}

void main() {
  Future<void> pump(
    WidgetTester tester,
    PinRepo repo, {
    FieldVisualStyle style = FieldVisualStyle.classic,
    Future<void> Function(String)? open,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: style.theme(Brightness.light),
        home: TaskOverviewPage(repository: repo, onOpenTask: open),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('filter overflow hint', (tester) async {
    final repo = PinRepo();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 844);
    addTearDown(tester.view.reset);
    await pump(tester, repo);
    final search = find.byType(TextField);
    expect(tester.getSize(search).width, 288);
    final arrow = find.byKey(const ValueKey('filter-scroll-right'));
    expect(arrow, findsOneWidget);
    final clipped = find.byKey(const ValueKey('filter-content-clip'));
    final clipRect = tester.getRect(clipped);
    final arrowRect = tester.getRect(arrow);
    expect(arrowRect.left - clipRect.right, greaterThanOrEqualTo(8));
    expect(arrowRect.center.dy, closeTo(clipRect.center.dy, .01));
    expect(tester.widget<ClipRect>(clipped).clipBehavior, Clip.hardEdge);
    final material = tester.widget<Material>(
      find.ancestor(of: arrow, matching: find.byType(Material)).first,
    );
    expect(material.type, MaterialType.transparency);
    final strip = tester.widget<SingleChildScrollView>(
      find.byKey(const ValueKey('filter-strip')),
    );
    for (var step = 0; step < 6 && arrow.evaluate().isNotEmpty; step++) {
      final before = strip.controller!.offset;
      await tester.tap(arrow);
      await tester.pumpAndSettle();
      if (arrow.evaluate().isNotEmpty) {
        expect(strip.controller!.offset, greaterThan(before));
      } else {
        // 箭头隐藏后归还右侧空间，视口变宽会将末尾偏移向前夹紧。
        expect(strip.controller!.position.extentAfter, lessThanOrEqualTo(1));
      }
    }
    expect(arrow, findsNothing);
    await tester.tap(find.text('重置筛选'));
    await tester.pumpAndSettle();
    expect(repo.pages.length, greaterThan(1));
    tester.view.physicalSize = const Size(1200, 844);
    await tester.pumpAndSettle();
    expect(arrow, findsNothing);
    expect(tester.getSize(search).width, 1168);
    tester.view.physicalSize = const Size(320, 844);
    await tester.pumpAndSettle();
    expect(arrow, findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('pin save reload failure', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    for (final style in FieldVisualStyle.values) {
      final repo = PinRepo();
      String? opened;
      await tester.pumpWidget(const SizedBox.shrink());
      await pump(
        tester,
        repo,
        style: style,
        open: (id) async {
          opened = id;
        },
      );
      final button = find.byKey(const ValueKey('task-pin-1'));
      repo.gate = Completer<void>();
      await tester.tap(button);
      await tester.pump();
      expect(tester.widget<TextButton>(button).onPressed, isNull);
      expect(repo.writes, 1);
      repo.gate!.complete();
      await tester.pumpAndSettle();
      expect(find.text('取消置顶'), findsOneWidget);
      expect(repo.pages, [0, 0]);
      repo.gate = null;
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(repo.pinned, isFalse);
      expect(repo.pages, [0, 0, 0]);
      repo.fail = true;
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(find.text('置顶保存失败，请重试。'), findsOneWidget);
      expect(find.text('置顶'), findsOneWidget);
      expect(repo.pinned, isFalse);
      await tester.tap(find.text('任务一'));
      await tester.pumpAndSettle();
      expect(opened, '1');
    }
  });
  testWidgets('pin stale context', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    final old = PinRepo()..gate = Completer<void>();
    await pump(tester, old);
    await tester.tap(find.byKey(const ValueKey('task-pin-1')));
    await tester.pump();
    await tester.enterText(find.byType(TextField), '新筛选');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    final calls = old.pages.length;
    old.gate!.complete();
    await tester.pumpAndSettle();
    expect(old.pages.length, calls);
    expect(find.text('取消置顶'), findsNothing);
    old.gate = Completer<void>();
    await tester.tap(find.byKey(const ValueKey('task-pin-1')));
    await tester.pump();
    final next = PinRepo();
    await pump(tester, next);
    old.gate!.complete();
    await tester.pumpAndSettle();
    expect(next.writes, 0);
    expect(next.pinned, isFalse);
    expect(find.text('取消置顶'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
