import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import 'paper_test_host.dart';

void main() {
  testWidgets('刷新容器保留子按钮点击与真实滚动，不在按下时抢手势', (tester) async {
    int taps = 0;
    int refreshes = 0;
    final ScrollController scroll = ScrollController();
    addTearDown(scroll.dispose);
    await pumpPaper(
      tester,
      PullToRefresh(
        onRefresh: () async {
          refreshes++;
        },
        child: ListView(
          controller: scroll,
          children: [
            PaperButton(
              label: '保存',
              onPressed: () {
                taps++;
              },
            ),
            const SizedBox(height: 2000),
          ],
        ),
      ),
    );
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(taps, 1);
    expect(refreshes, 0);
    await tester.drag(find.byType(ListView), const Offset(0, -200));
    await tester.pumpAndSettle();
    expect(scroll.offset, greaterThan(0));
    expect(refreshes, 0);
  });

  testWidgets('拉动与反馈回位不重建内容或丢失未保存输入', (tester) async {
    final Completer<void> pending = Completer<void>();
    final RefreshController refresh = RefreshController();
    addTearDown(refresh.dispose);
    await pumpPaper(
      tester,
      PullToRefresh(
        controller: refresh,
        onRefresh: () => pending.future,
        child: ListView(children: const [TextField(), SizedBox(height: 1800)]),
      ),
    );
    await tester.enterText(find.byType(TextField), '未保存的内容');
    final State before = tester.state(find.byType(TextField));
    await dragVertically(tester, const Offset(200, 200), 110);
    await tester.pump();
    expect(refresh.isRefreshing, isTrue);
    expect(tester.state(find.byType(TextField)), same(before));
    pending.complete();
    await tester.pumpAndSettle();
    expect(refresh.state?.dragOffset, 0);
    expect(tester.state(find.byType(TextField)), same(before));
    expect(find.text('未保存的内容'), findsOneWidget);
  });

  testWidgets('鼠标选字动作与取消触摸均不发起刷新', (tester) async {
    int refreshes = 0;
    final RefreshController refresh = RefreshController();
    addTearDown(refresh.dispose);
    await pumpPaper(
      tester,
      PullToRefresh(
        controller: refresh,
        onRefresh: () async {
          refreshes++;
        },
        child: const Center(child: SelectableText('可以选中的原文')),
      ),
    );
    final TestGesture mouse = await tester.startGesture(
      const Offset(200, 200),
      kind: PointerDeviceKind.mouse,
    );
    await mouse.moveBy(const Offset(0, 150));
    await mouse.up();
    await tester.pumpAndSettle();
    expect(refreshes, 0);
    final TestGesture touch = await tester.startGesture(const Offset(200, 200));
    await touch.moveBy(const Offset(0, 150));
    await tester.pump();
    expect(refresh.state?.armed, isTrue);
    await touch.cancel();
    await tester.pumpAndSettle();
    expect(refreshes, 0);
    expect(refresh.state?.dragOffset, 0);
  });
}
