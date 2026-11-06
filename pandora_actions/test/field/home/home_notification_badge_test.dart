import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/home/home_grid.dart';
import 'package:pandora_actions/field/features/home/home_greeting_header.dart';
import 'package:pandora_actions/field/features/notifications/notification_bell.dart';

import 'home_test_support.dart';

void main() {
  for (final Brightness brightness in Brightness.values) {
    for (final int count in <int>[0, 1, 99, 100, 128]) {
      testWidgets('首页${brightness.name}未读数$count在铃铛内完整显示', (tester) async {
        final repository = FixedNotificationRepository(count);
        addTearDown(repository.dispose);
        await pumpHome(
          tester,
          brightness: brightness,
          notificationRepository: repository,
          user: testUser(name: '顾言'),
          withDownloads: true,
        );
        final bell = find.byType(NotificationBell);
        final Rect button = tester.getRect(bell);
        final Rect card = tester.getRect(find.byType(HomeSummaryStrip));
        final Rect header = tester.getRect(find.byType(HomeGreetingHeader));
        expect(button.size, const Size(48, 48));
        expect(header.contains(button.center), isTrue);
        expect(button.bottom, lessThanOrEqualTo(card.top));
        final text = find.descendant(
          of: bell,
          matching: find.text(count > 99 ? '99+' : '$count'),
        );
        if (count == 0) {
          expect(text, findsNothing);
        } else {
          expect(text, findsOneWidget);
          final Rect badge = tester.getRect(text);
          expect(button.contains(badge.topLeft), isTrue);
          expect(button.contains(badge.bottomRight), isTrue);
          expect(find.bySemanticsLabel(RegExp('通知，$count 条未读')), findsWidgets);
        }
        expect(tester.takeException(), isNull);
        if (count == 128) {
          final boundary = tester.renderObject<RenderRepaintBoundary>(
            find.byKey(homeRootBoundaryKey),
          );
          await tester.runAsync(() async {
            final ui.Image image = await boundary.toImage(pixelRatio: 1);
            final data = await image.toByteData(format: ui.ImageByteFormat.png);
            final directory = Directory('build/home-notification-badges')
              ..createSync(recursive: true);
            File('${directory.path}/${brightness.name}-99-plus.png')
                .writeAsBytesSync(data!.buffer.asUint8List());
            image.dispose();
          });
        }
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      });
    }
  }
}
