import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';

import 'organization_test_support.dart';
import 'organization_dense_fixture.dart';

void main() {
  group('组织树详情与用户池主从布局', () {
    testWidgets('窗口切换保留浏览位置', (tester) async {
      await pumpOrganizationPage(
        tester,
        repository: denseOrganizationRepository(),
        initialTeamId: 'dense-d1-t1',
      );
      final secondTeam = find.byKey(
        const ValueKey('org.toggle.team.dense-d1-t2'),
      );
      await tester.ensureVisible(secondTeam);
      await tester.tap(secondTeam);
      await tester.pumpAndSettle();
      final tree = find.byKey(const Key('org.tree'));
      await tester.sendEventToBinding(
        PointerScrollEvent(
          position: tester.getCenter(tree),
          scrollDelta: const Offset(0, 250),
        ),
      );
      await tester.pumpAndSettle();
      ScrollableState scroll() => tester.state<ScrollableState>(
        find.descendant(of: tree, matching: find.byType(Scrollable)).first,
      );
      final before = scroll().position.pixels;
      expect(before, greaterThan(0));
      tester.view.physicalSize = const Size(700, 900);
      await tester.pumpAndSettle();
      expect(scroll().position.pixels, closeTo(before, 1));
      tester.view.physicalSize = const Size(1440, 1000);
      await tester.pumpAndSettle();
      expect(scroll().position.pixels, closeTo(before, 1));
      expect(tester.takeException(), isNull);
    });

    for (final size in [
      const Size(1440, 1000),
      const Size(800, 600),
      const Size(516, 335),
      const Size(390, 780),
    ]) {
      for (final scale in [1.0, 1.5, 2.0]) {
        testWidgets('$size scale=$scale', (tester) async {
          await pumpOrganizationPage(
            tester,
            repository: BoardPlacementRepository(),
            size: size,
            textScale: scale,
            initialTeamId: 't1',
          );
          expect(tester.takeException(), isNull);
          Future<void> wheelTo(Finder child) async {
            for (
              var i = 0;
              i < 150 && child.hitTestable().evaluate().isEmpty;
              i++
            ) {
              await tester.sendEventToBinding(
                PointerScrollEvent(
                  position: tester.getCenter(find.byKey(const Key('org.tree'))),
                  scrollDelta: const Offset(0, 48),
                ),
              );
              await tester.pumpAndSettle();
            }
            expect(child.hitTestable(), findsOneWidget);
          }

          final target = find.byKey(const ValueKey('org.drop.teamMember.t1'));
          final label = find.descendant(
            of: target,
            matching: find.text('团队成员'),
          );
          await wheelTo(label);
          expect(tester.takeException(), isNull);
          final search = find.byWidgetPredicate(
            (w) => w is TextField && w.decoration?.labelText == '姓名或账号',
          );
          await wheelTo(search);
          expect(find.text('用户池'), findsOneWidget);
          expect(
            find.byType(AlertDialog),
            findsNothing,
            reason: '滚轮浏览不会触发拖拽确认',
          );
        });
      }
    }
  });
}
