import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/shared/avatar/user_avatar.dart';

import '../../support/avatar_test_support.dart';
import 'support/person_calendar_support.dart';

void main() {
  testWidgets('人员详情已有头像槽使用统一头像组件并保留文字回退', (tester) async {
    await pumpPersonCalendar(
      tester,
      tasks: targetTasks(),
      journals: FakePersonJournalRepository(),
    );

    final Finder slot = find.byKey(const Key('person-detail-avatar'));
    expect(slot, findsOneWidget);
    expect(tester.widget(slot), isA<UserAvatar>());
    expect(
      find.byKey(const Key('person-detail-avatar-initial')),
      findsOneWidget,
    );
    expect(find.text('张'), findsOneWidget);
    expect(find.byKey(const Key('person-detail-name')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('人员详情从统一认证端口显示真实头像', (tester) async {
    final FakeAvatarRepository avatars = FakeAvatarRepository(
      data: <String, Uint8List?>{'77': testAvatarPng()},
    );
    await pumpPersonCalendar(
      tester,
      tasks: targetTasks(),
      journals: FakePersonJournalRepository(),
      avatarRepository: avatars,
    );

    expect(
      find.descendant(
        of: find.byKey(const Key('person-detail-avatar')),
        matching: find.byType(Image),
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('person-detail-avatar-initial')), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
