import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/field/features/profile/profile_models.dart';
import 'package:pandora_actions/field/pages/field_profile_page.dart';
import 'package:pandora_actions/shared/avatar/avatar_repository.dart';

import '../../support/avatar_test_support.dart';
import '../calendar/calendar_visual_support.dart';
import 'profile_test_doubles.dart';

void main() {
  setUpAll(loadNotoSansScForTests);

  testWidgets('我的头像成功态截图', (tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final FakeProfileRepository repository = FakeProfileRepository(
      stats: ProfileMonthlyStats.of(
        month: const ProfileMonth(2026, 2),
        savedDays: const <int>[3, 4, 10, 11, 17, 18, 24],
        referencedTaskIds: const <String>{'t1', 't2', 't3', 't4'},
      ),
    );
    final Uint8List avatarBytes = testAvatarPng();
    final FakeAvatarRepository avatars = FakeAvatarRepository(
      currentUserId: 'u-1001',
      data: <String, Uint8List?>{'u-1001': avatarBytes},
    );
    final GlobalKey boundaryKey = GlobalKey();

    await tester.pumpWidget(
      RepaintBoundary(
        key: boundaryKey,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(430, 932),
              devicePixelRatio: 1,
              padding: EdgeInsets.only(top: 24),
              viewPadding: EdgeInsets.only(top: 24),
            ),
            child: AvatarRepositoryScope(
              repository: avatars,
              child: FieldProfilePage(
                repository: repository,
                clock: fixedClock(),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await precacheImage(
        MemoryImage(avatarBytes),
        tester.element(find.byKey(const Key('profile-avatar'))),
      );
    });
    await tester.pump();

    expect(
      find.descendant(
        of: find.byKey(const Key('profile-avatar')),
        matching: find.byType(Image),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);

    await tester.runAsync(() async {
      final RenderRepaintBoundary boundary =
          boundaryKey.currentContext!.findRenderObject()!
              as RenderRepaintBoundary;
      final ui.Image image = await boundary.toImage(pixelRatio: 1);
      final ByteData? data = await image.toByteData(
        format: ui.ImageByteFormat.png,
      );
      final Directory evidence = Directory(
        '../openspec/changes/add-user-avatars/evidence',
      );
      await evidence.create(recursive: true);
      await File('${evidence.path}/profile-avatar.png')
          .writeAsBytes(data!.buffer.asUint8List(), flush: true);
    });
  });
}
