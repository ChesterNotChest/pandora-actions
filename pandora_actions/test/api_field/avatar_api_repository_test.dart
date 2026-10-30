import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/field/api/avatar_api_repository.dart';
import 'package:pandora_actions/shared/avatar/avatar_transport.dart';

import '../support/avatar_test_support.dart';

class _FakeTransport implements AvatarTransport {
  @override
  String? currentUserId = '7';

  Uint8List? avatar;
  Object? readError;
  Object? uploadError;
  int readCalls = 0;
  int uploadCalls = 0;
  final List<bool> refreshes = <bool>[];
  Uint8List? uploaded;

  @override
  Future<Uint8List> fetchAvatar(String userId) async {
    readCalls++;
    if (readError != null) throw readError!;
    return avatar ?? testAvatarPng();
  }

  @override
  Future<String> uploadOwnAvatar({
    required Uint8List bytes,
    required String filename,
    required String contentType,
  }) async {
    uploadCalls++;
    uploadBase = bytes;
    uploadFilename = filename;
    uploadContentType = contentType;
    if (uploadError != null) throw uploadError!;
    return '/api/users/7/avatar?v=test';
  }

  Uint8List? uploadBase;
  String? uploadFilename;
  String? uploadContentType;
}

void main() {
  test('读取缓存、强制刷新与 404/403 回退为 null', () async {
    final _FakeTransport transport = _FakeTransport();
    final AvatarApiRepository repo = AvatarApiRepository(transport);

    expect(await repo.read('7'), isNotNull);
    expect(await repo.read('7'), isNotNull);
    expect(transport.readCalls, 1);

    await repo.read('7', refresh: true);
    expect(transport.readCalls, 2);

    transport.readError = AppFailure.notFound();
    await repo.read('8');
    expect(await repo.read('8'), isNull);

    transport.readError = AppFailure.forbidden();
    expect(await repo.read('9'), isNull);
  });

  test('网络/服务端失败继续抛错，不伪装成没有头像', () async {
    final _FakeTransport transport = _FakeTransport()
      ..readError = AppFailure.server();
    final AvatarApiRepository repo = AvatarApiRepository(transport);

    await expectLater(repo.read('7'), throwsA(isA<AppFailure>()));
    // 失败不留在缓存：下一次会重试。
    transport.readError = null;
    expect(await repo.read('7'), isNotNull);
  });

  test('上传后读取服务端归一化字节并写回缓存', () async {
    final _FakeTransport transport = _FakeTransport();
    final AvatarApiRepository repo = AvatarApiRepository(transport);
    final Uint8List source = testAvatarPng();

    final Uint8List result = await repo.uploadOwn(source);

    expect(transport.uploadCalls, 1);
    expect(transport.uploadBase, source);
    expect(transport.uploadFilename, 'avatar.png');
    expect(transport.uploadContentType, 'image/png');
    expect(result, transport.avatar ?? testAvatarPng());
    expect(await repo.read('7'), result);
    expect(transport.readCalls, 1);
  });

  test('上传失败抛错，不伪造成功或覆盖缓存', () async {
    final _FakeTransport transport = _FakeTransport()
      ..avatar = Uint8List.fromList(<int>[1, 2, 3])
      ..uploadError = AppFailure.server();
    final AvatarApiRepository repo = AvatarApiRepository(transport);
    await repo.read('7');

    await expectLater(
      repo.uploadOwn(testAvatarPng()),
      throwsA(isA<AppFailure>()),
    );
    expect(await repo.read('7'), Uint8List.fromList(<int>[1, 2, 3]));
  });

  test('上传已成功但回读失败时仍返回本地预览，不误报上传失败', () async {
    final _FakeTransport transport = _FakeTransport()
      ..readError = AppFailure.server();
    final AvatarApiRepository repo = AvatarApiRepository(transport);
    final Uint8List source = testAvatarPng();

    final Uint8List result = await repo.uploadOwn(source);
    expect(result, source);
    expect(await repo.read('7'), source);
    expect(transport.uploadCalls, 1);
  });

  test('无当前用户上传明确失败', () async {
    final _FakeTransport transport = _FakeTransport()..currentUserId = null;
    final AvatarApiRepository repo = AvatarApiRepository(transport);

    await expectLater(
      repo.uploadOwn(testAvatarPng()),
      throwsA(
        isA<AppFailure>().having(
          (AppFailure failure) => failure.kind,
          'kind',
          FailureKind.unauthorized,
        ),
      ),
    );
  });
}
