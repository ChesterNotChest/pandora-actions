import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/profile/profile_controller.dart';
import 'package:pandora_actions/field/features/profile/profile_models.dart';

import '../../support/avatar_test_support.dart';
import 'profile_test_doubles.dart';

void main() {
  test('合法头像上传成功：无审核态、预览清除、版本递增', () async {
    final FakeProfileRepository repo = FakeProfileRepository();
    final FieldProfileController controller = FieldProfileController(
      repository: repo,
      clock: fixedClock(),
    );
    controller.setVisible(true);
    await controller.load();

    final Uint8List image = testAvatarPng();
    final bool ok = await controller.uploadAvatar(image);

    expect(ok, isTrue);
    expect(repo.uploadAvatarCalls, 1);
    expect(controller.avatarPhase, ProfileAvatarPhase.idle);
    expect(controller.avatarError, isNull);
    expect(controller.avatarPreview, isNull);
    expect(controller.avatarRevision, 1);
  });

  test('客户端格式/体积预检失败不调用上传，旧资料与头像保持', () async {
    final FakeProfileRepository repo = FakeProfileRepository();
    final FieldProfileController controller = FieldProfileController(
      repository: repo,
      clock: fixedClock(),
    );
    controller.setVisible(true);
    await controller.load();

    final bool ok = await controller.uploadAvatar(
      Uint8List.fromList('not-an-image'.codeUnits),
    );

    expect(ok, isFalse);
    expect(repo.uploadAvatarCalls, 0);
    expect(controller.avatarPhase, ProfileAvatarPhase.failed);
    expect(controller.avatarRevision, 0);
    expect(controller.avatarPreview, isNull);
    expect(describeProfileError(controller.avatarError!), '只支持 PNG 或 JPEG 图片');
  });

  test('服务端失败保留旧头像并暴露错误；预览不残留', () async {
    final FakeProfileRepository repo = FakeProfileRepository(
      uploadAvatarError: const ProfileFailure(
        ProfileFailureKind.server,
        message: '头像上传失败，请重试',
      ),
    );
    final FieldProfileController controller = FieldProfileController(
      repository: repo,
      clock: fixedClock(),
    );
    controller.setVisible(true);
    await controller.load();

    final bool ok = await controller.uploadAvatar(testAvatarPng());

    expect(ok, isFalse);
    expect(controller.avatarPhase, ProfileAvatarPhase.failed);
    expect(controller.avatarPreview, isNull);
    expect(controller.avatarRevision, 0);
    expect(describeProfileError(controller.avatarError!), '头像上传失败，请重试');
  });

  test('上传进行中拒绝重复提交', () async {
    final FakeProfileRepository repo = FakeProfileRepository();
    repo.uploadAvatarGate = Completer<void>();
    final FieldProfileController controller = FieldProfileController(
      repository: repo,
      clock: fixedClock(),
    );
    controller.setVisible(true);
    await controller.load();

    final Future<bool> first = controller.uploadAvatar(testAvatarPng());
    await Future<void>.delayed(Duration.zero);
    final bool second = await controller.uploadAvatar(testAvatarPng());
    expect(second, isFalse);
    expect(controller.avatarPreview, isNotNull);

    repo.uploadAvatarGate!.complete();
    expect(await first, isTrue);
    expect(repo.uploadAvatarCalls, 1);
  });

  test('选图器异常呈现可重试错误，不改变头像版本', () async {
    final FakeProfileRepository repo = FakeProfileRepository();
    final FieldProfileController controller = FieldProfileController(
      repository: repo,
      clock: fixedClock(),
    );

    controller.reportAvatarSelectionError(StateError('permission denied'));

    expect(controller.avatarPhase, ProfileAvatarPhase.failed);
    expect(controller.avatarError, isNotNull);
    expect(controller.avatarPreview, isNull);
    expect(controller.avatarRevision, 0);
  });
}
