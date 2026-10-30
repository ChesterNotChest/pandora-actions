import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/shared/avatar/user_avatar.dart';
import 'package:pandora_actions/shared/people_lookup/people_lookup_page.dart';
import 'package:pandora_actions/shared/people_lookup/people_lookup_repository.dart';

import '../support/avatar_test_support.dart';

class _OnePersonDirectory implements PeopleLookupRepository {
  static const LookupPerson person = LookupPerson(
    id: '1',
    name: '张三',
    username: 'zhangsan',
    position: '员工',
  );

  @override
  Future<List<PeopleLookupRow>> load(
    PeopleLookupLocation location, {
    required String keyword,
    required PeopleLookupScope scope,
  }) async => <PeopleLookupRow>[PeopleLookupRow.person(person)];

  @override
  void invalidate() {}
}

void main() {
  Future<void> pumpPeople(
    WidgetTester tester, {
    required FakeAvatarRepository avatars,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: PeopleLookupPage(
          repository: _OnePersonDirectory(),
          avatarRepository: avatars,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('人员行复用认证头像；无图回退姓名首字', (tester) async {
    final FakeAvatarRepository avatars = FakeAvatarRepository(
      data: <String, Uint8List?>{'1': testAvatarPng()},
    );
    await pumpPeople(tester, avatars: avatars);

    expect(find.byType(UserAvatar), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(UserAvatar),
        matching: find.byType(Image),
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('people-avatar-initial-1')), findsNothing);

    avatars.data.clear();
    await tester.pumpWidget(const SizedBox.shrink());
    await pumpPeople(tester, avatars: avatars);
    expect(find.byKey(const Key('people-avatar-initial-1')), findsOneWidget);
    expect(find.text('张'), findsOneWidget);
  });
}
