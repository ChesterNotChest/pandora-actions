import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/field/features/profile/profile_edit_section.dart';
import 'package:pandora_actions/field/features/profile/profile_models.dart';
import 'package:pandora_actions/field/features/profile/profile_overview.dart';
import 'package:pandora_actions/field/pages/field_profile_page.dart';
import 'package:pandora_actions/shared/avatar/avatar_picker.dart';
import 'package:pandora_actions/shared/avatar/avatar_repository.dart';

import '../../support/avatar_test_support.dart';
import 'profile_test_doubles.dart';

void main() {
  Future<void> pumpProfile(
    WidgetTester tester, {
    required FakeProfileRepository repository,
    required FakeAvatarPicker picker,
    AvatarRepository? avatars,
  }) async {
    tester.view.physicalSize = const Size(900, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final Widget page = FieldProfilePage(
      repository: repository,
      avatarPicker: picker,
      clock: fixedClock(),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: avatars == null
            ? page
            : AvatarRepositoryScope(repository: avatars, child: page),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder avatarImage() => find.descendant(
    of: find.byKey(ProfileOverviewSection.avatarKey),
    matching: find.byType(Image),
  );

  testWidgets('概览现有头像直接选图并立即生效，不经过资料编辑表单', (tester) async {
    final FakeProfileRepository repository = FakeProfileRepository();
    final FakeAvatarRepository avatars = FakeAvatarRepository(
      currentUserId: 'u-1001',
    );
    repository.onAvatarUploaded = (Uint8List bytes) {
      avatars.put('u-1001', testAvatarPng());
    };
    final FakeAvatarPicker picker = FakeAvatarPicker()
      ..next = PickedAvatar(testAvatarPng());
    await pumpProfile(
      tester,
      repository: repository,
      picker: picker,
      avatars: avatars,
    );

    expect(find.byType(ProfileEditSection), findsNothing);
    expect(find.byKey(const Key('profile-avatar-initial')), findsOneWidget);
    expect(find.text('点击头像更换'), findsOneWidget);
    await tester.tap(find.byKey(ProfileOverviewSection.avatarKey));
    await tester.pumpAndSettle();

    expect(picker.calls, 1);
    expect(repository.uploadAvatarCalls, 1);
    expect(repository.lastAvatarBytes, testAvatarPng());
    expect(find.text('头像已更新'), findsOneWidget);
    expect(find.byType(ProfileEditSection), findsNothing);
    expect(avatarImage(), findsOneWidget);
    expect(find.byKey(const Key('profile-avatar-initial')), findsNothing);
    expect(avatars.readIds.last, 'u-1001:cached');
  });

  testWidgets('上传中显示本地预览；失败后清预览并保留旧文字头像与重试', (tester) async {
    final FakeProfileRepository repository = FakeProfileRepository();
    final FakeAvatarPicker picker = FakeAvatarPicker()
      ..next = PickedAvatar(testAvatarPng());
    repository.uploadAvatarGate = Completer<void>();
    await pumpProfile(tester, repository: repository, picker: picker);

    await tester.tap(find.byKey(ProfileOverviewSection.avatarKey));
    await tester.pump();
    expect(avatarImage(), findsOneWidget);
    expect(find.byKey(const Key('profile-avatar-initial')), findsNothing);

    repository.uploadAvatarError = const ProfileFailure(
      ProfileFailureKind.server,
      message: '头像上传失败，请重试',
    );
    repository.uploadAvatarGate!.complete();
    await tester.pumpAndSettle();

    expect(avatarImage(), findsNothing);
    expect(find.byKey(const Key('profile-avatar-initial')), findsOneWidget);
    expect(find.byKey(ProfileOverviewSection.avatarErrorKey), findsOneWidget);
    expect(find.text('头像上传失败，请重试'), findsOneWidget);
    expect(find.byKey(ProfileOverviewSection.avatarRetryKey), findsOneWidget);
  });

  testWidgets('客户端预检：超限/伪格式不调用上传，旧头像与资料保留', (tester) async {
    final FakeProfileRepository repository = FakeProfileRepository();
    final FakeAvatarPicker picker = FakeAvatarPicker()
      ..next = PickedAvatar(Uint8List.fromList('not-an-image'.codeUnits));
    await pumpProfile(tester, repository: repository, picker: picker);

    await tester.tap(find.byKey(ProfileOverviewSection.avatarKey));
    await tester.pumpAndSettle();

    expect(repository.uploadAvatarCalls, 0);
    expect(find.byKey(ProfileOverviewSection.avatarErrorKey), findsOneWidget);
    expect(find.text('只支持 PNG 或 JPEG 图片'), findsOneWidget);
    expect(find.byKey(const Key('profile-avatar-initial')), findsOneWidget);
    expect(find.text('张三'), findsWidgets);
  });

  testWidgets('取消选择不改变头像、不报错', (tester) async {
    final FakeProfileRepository repository = FakeProfileRepository();
    final FakeAvatarPicker picker = FakeAvatarPicker()..next = null;
    await pumpProfile(tester, repository: repository, picker: picker);

    await tester.tap(find.byKey(ProfileOverviewSection.avatarKey));
    await tester.pumpAndSettle();

    expect(picker.calls, 1);
    expect(repository.uploadAvatarCalls, 0);
    expect(find.byKey(ProfileOverviewSection.avatarErrorKey), findsNothing);
    expect(find.byKey(const Key('profile-avatar-initial')), findsOneWidget);
  });

  testWidgets('上传进行中重复点击不发起第二次上传', (tester) async {
    final FakeProfileRepository repository = FakeProfileRepository();
    final FakeAvatarPicker picker = FakeAvatarPicker()
      ..next = PickedAvatar(testAvatarPng());
    repository.uploadAvatarGate = Completer<void>();
    await pumpProfile(tester, repository: repository, picker: picker);

    await tester.tap(find.byKey(ProfileOverviewSection.avatarKey));
    await tester.pump();
    await tester.tap(find.byKey(ProfileOverviewSection.avatarKey));
    await tester.pump();
    expect(picker.calls, 1);
    expect(repository.uploadAvatarCalls, 1);

    repository.uploadAvatarGate!.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('选图器异常给出可重试提示，保留旧头像', (tester) async {
    final FakeProfileRepository repository = FakeProfileRepository();
    final FakeAvatarPicker picker = FakeAvatarPicker()
      ..error = StateError('permission denied');
    await pumpProfile(tester, repository: repository, picker: picker);

    await tester.tap(find.byKey(ProfileOverviewSection.avatarKey));
    await tester.pumpAndSettle();

    expect(repository.uploadAvatarCalls, 0);
    expect(find.byKey(ProfileOverviewSection.avatarErrorKey), findsOneWidget);
    expect(find.byKey(const Key('profile-avatar-initial')), findsOneWidget);
  });
}
