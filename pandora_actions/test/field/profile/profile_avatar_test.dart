import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/auth/auth.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/runtime/client_endpoint.dart';
import 'package:pandora_actions/field/navigation/field_page_dependencies.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/field/features/profile/profile_edit_section.dart';
import 'package:pandora_actions/field/features/profile/profile_models.dart';
import 'package:pandora_actions/field/features/profile/profile_overview.dart';
import 'package:pandora_actions/field/pages/field_profile_page.dart';
import 'package:pandora_actions/shared/avatar/avatar_picker.dart';
import 'package:pandora_actions/core/avatar/avatar_repository.dart';

import '../../support/avatar_test_support.dart';
import 'profile_test_doubles.dart';
import '../navigation/support/field_auth_harness.dart';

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

  testWidgets('头像本身是唯一入口并打开选图', (tester) async {
    final repository = FakeProfileRepository();
    final picker = FakeAvatarPicker();
    await pumpProfile(tester, repository: repository, picker: picker);

    expect(find.text('修改头像'), findsNothing);
    expect(find.text('点击头像更换，选择后自动上传'), findsOneWidget);
    final Size avatarSize = tester.getSize(
      find.byKey(ProfileOverviewSection.avatarKey),
    );
    expect(avatarSize.width, greaterThanOrEqualTo(48));
    expect(avatarSize.height, greaterThanOrEqualTo(48));

    await tester.tap(find.byKey(ProfileOverviewSection.avatarKey));
    await tester.pumpAndSettle();

    expect(picker.calls, 1);
    expect(find.byType(ProfileEditSection), findsNothing);
    expect(repository.uploadAvatarCalls, 0);
  });

  testWidgets('打开相册期间防重，取消后恢复且不上传', (tester) async {
    final repository = FakeProfileRepository();
    final picker = FakeAvatarPicker()..gate = Completer<void>();
    await pumpProfile(tester, repository: repository, picker: picker);

    await tester.tap(find.byKey(ProfileOverviewSection.avatarKey));
    // Before a frame too: the guard must be synchronous.
    await tester.tap(find.byKey(ProfileOverviewSection.avatarKey));
    await tester.pump();
    expect(find.text('正在打开相册'), findsOneWidget);
    await tester.tap(find.byKey(ProfileOverviewSection.avatarKey));
    expect(picker.calls, 1);

    picker.gate!.complete();
    await tester.pumpAndSettle();
    expect(find.text('点击头像更换，选择后自动上传'), findsOneWidget);
    expect(repository.uploadAvatarCalls, 0);
    expect(find.byKey(ProfileOverviewSection.avatarErrorKey), findsNothing);
    expect(find.byKey(const Key('profile-avatar-initial')), findsOneWidget);

    picker.gate = null;
    await tester.tap(find.byKey(ProfileOverviewSection.avatarKey));
    await tester.pumpAndSettle();
    expect(picker.calls, 2);
  });

  testWidgets('选图失败按原因提示并可重试', (tester) async {
    final cases = <Object, String>{
      PlatformException(code: 'photo_access_denied', message: 'secret/path'):
          '无法访问照片，请在系统设置中允许照片访问后重新选择',
      PlatformException(code: 'no_available_activity', message: 'secret/path'):
          '没有可用的图片选择器，请检查系统相册或文件应用是否已启用后重试',
      MissingPluginException('secret/path'):
          '相册功能未正确加载，请完全关闭应用后重开；仍无法使用时请安装最新完整版本',
      PlatformException(code: 'channel-error', message: 'secret/path'):
          '相册组件未加载，请完全关闭应用后重开；仍无法使用时请安装最新完整版本',
      PlatformException(code: 'no_valid_image_uri', message: 'secret/path'):
          '无法读取所选图片，请重新选择；若图片在云端，请先下载到本机后再试',
      PlatformException(code: 'already_active', message: 'secret/path'):
          '相册已打开，请先完成或关闭当前选择，再重新选择',
      PlatformException(code: 'unknown', message: 'secret/path'):
          '无法打开相册，请关闭相册后重试；仍失败时请重启应用',
    };
    for (final entry in cases.entries) {
      await tester.pumpWidget(const SizedBox.shrink());
      final repository = FakeProfileRepository();
      final picker = FakeAvatarPicker()..error = entry.key;
      await pumpProfile(tester, repository: repository, picker: picker);
      await tester.tap(find.byKey(ProfileOverviewSection.avatarKey));
      await tester.pumpAndSettle();
      expect(find.text(entry.value), findsOneWidget);
      expect(find.textContaining('secret/path'), findsNothing);
      expect(find.byKey(const Key('profile-avatar-initial')), findsOneWidget);
      expect(repository.uploadAvatarCalls, 0);
      expect(find.text('修改头像'), findsNothing);
      picker.error = null;
      await tester.tap(find.byKey(ProfileOverviewSection.avatarRetryKey));
      await tester.pumpAndSettle();
      expect(picker.calls, 2);
      expect(
        tester
            .widget<Text>(
              find.byKey(const ValueKey<String>('profile-avatar-hint')),
            )
            .data,
        '点击头像更换，选择后自动上传',
      );
    }
  });

  testWidgets('staleSelectionIsDiscarded', (tester) async {
    AuthSession session(String id) => AuthSession(
      endpoint: ClientEndpoint.field,
      token: 'test-$id',
      user: SessionUser(
        id: id,
        username: id,
        displayName: id,
        positionName: '员工',
      ),
      issuedAt: DateTime.utc(2026, 10, 30),
    );
    for (final disposed in [false, true]) {
      for (final failed in [false, true]) {
        await tester.pumpWidget(const SizedBox.shrink());
        final repository = FakeProfileRepository();
        final picker = FakeAvatarPicker()
          ..gate = Completer<void>()
          ..next = PickedAvatar(testAvatarPng())
          ..error = failed
              ? PlatformException(code: 'photo_access_denied')
              : null;
        final current = ValueNotifier<AuthSession>(session('a'));
        final page = FieldProfilePage(
          repository: repository,
          avatarPicker: picker,
          clock: fixedClock(),
        );
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light(),
            home: ValueListenableBuilder<AuthSession>(
              valueListenable: current,
              child: page,
              builder: (context, value, child) => FieldPageDependenciesScope(
                dependencies: FieldPageDependencies(session: value),
                child: child!,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(ProfileOverviewSection.avatarKey));
        await tester.pump();
        if (disposed) {
          await tester.pumpWidget(const SizedBox.shrink());
        } else {
          current.value = session('b');
          await tester.pump();
        }
        picker.gate!.complete();
        await tester.pumpAndSettle();
        expect(repository.uploadAvatarCalls, 0);
        expect(find.byKey(ProfileOverviewSection.avatarErrorKey), findsNothing);
        expect(find.text('头像已更新'), findsNothing);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
        current.dispose();
      }
    }
    // The session can expire before inherited widgets rebuild. Read the live
    // session controller too, rather than relying solely on the last frame.
    for (final failed in [false, true]) {
      final runtime = await FieldAuthHarness.signedInRuntime();
      final repository = FakeProfileRepository();
      final picker = FakeAvatarPicker()
        ..gate = Completer<void>()
        ..next = PickedAvatar(testAvatarPng())
        ..error = failed
            ? PlatformException(code: 'photo_access_denied')
            : null;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: FieldPageDependenciesScope(
            dependencies: FieldPageDependencies(
              sessionController: runtime.session,
              session: runtime.session.state.session,
            ),
            child: FieldProfilePage(
              repository: repository,
              avatarPicker: picker,
              clock: fixedClock(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ProfileOverviewSection.avatarKey));
      await tester.pump();
      await runtime.session.handleFailure(AppFailure.unauthorized());
      picker.gate!.complete();
      await tester.pumpAndSettle();
      expect(repository.uploadAvatarCalls, 0);
      expect(find.byKey(ProfileOverviewSection.avatarErrorKey), findsNothing);
      expect(find.text('头像已更新'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      runtime.dispose();
    }
  });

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
    expect(find.text('点击头像更换，选择后自动上传'), findsOneWidget);
    expect(find.text('修改头像'), findsNothing);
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
    expect(find.text('正在上传头像'), findsOneWidget);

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

  testWidgets('已有头像时上传失败：保留原头像图，不回退文字头像', (tester) async {
    final FakeProfileRepository repository = FakeProfileRepository();
    final FakeAvatarRepository avatars = FakeAvatarRepository(
      currentUserId: 'u-1001',
      data: <String, Uint8List?>{'u-1001': testAvatarPng()},
    );
    final FakeAvatarPicker picker = FakeAvatarPicker()
      ..next = PickedAvatar(testAvatarPng());
    repository.uploadAvatarError = const ProfileFailure(
      ProfileFailureKind.server,
      message: '头像上传失败，请重试',
    );
    await pumpProfile(
      tester,
      repository: repository,
      picker: picker,
      avatars: avatars,
    );

    expect(avatarImage(), findsOneWidget);
    expect(find.byKey(const Key('profile-avatar-initial')), findsNothing);
    await tester.tap(find.byKey(ProfileOverviewSection.avatarKey));
    await tester.pumpAndSettle();

    expect(repository.uploadAvatarCalls, 1);
    expect(avatarImage(), findsOneWidget);
    expect(find.byKey(const Key('profile-avatar-initial')), findsNothing);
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
    expect(find.byKey(ProfileOverviewSection.avatarRetryKey), findsOneWidget);
  });
}
