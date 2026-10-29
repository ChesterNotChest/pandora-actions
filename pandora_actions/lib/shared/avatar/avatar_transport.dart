import 'dart:typed_data';

/// 头像字节的最小认证传输边界。
///
/// 与通用 OpenAPI `FieldApi` 分开：头像读取返回二进制、上传是 multipart，
/// generated 客户端无法表达；生产实现仍复用同一 `BackendApi`/TLS 客户端。
abstract interface class AvatarTransport {
  /// 当前登录用户 id；没有会话时为 null。
  String? get currentUserId;

  /// 带认证读取指定用户头像字节。
  Future<Uint8List> fetchAvatar(String userId);

  /// 带认证上传本人头像，返回服务端受控的 `avatarUrl`。
  Future<String> uploadOwnAvatar({
    required Uint8List bytes,
    required String filename,
    required String contentType,
  });
}
