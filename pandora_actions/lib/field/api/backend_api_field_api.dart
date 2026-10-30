import 'dart:typed_data';

import 'package:chopper/chopper.dart';
import 'package:pandora_actions/core/api/backend_api.dart';
import 'package:pandora_actions/core/api/generated/client_index.dart';
import 'package:pandora_actions/core/runtime/runtime_scope.dart';
import 'package:pandora_actions/shared/avatar/avatar_transport.dart';

import 'field_api.dart';

/// 把共享 [BackendApi] 包装成员工端请求边界。
///
/// 生产路径只在 `RuntimeHandle` 存在且配置了 `PANDORA_API_BASE_URL` 时创建。
/// Bearer 注入、普通成功响应解码、统一失败分类与失败响应携带的分阶段 data
/// 都由共享 [BackendApi] 完成；员工端不复制 HTTP 细节。
class BackendApiFieldApi implements FieldApi, AvatarTransport {
  BackendApiFieldApi(this._runtime, {BackendApi? backend})
    : _backend = backend ?? BackendApi.fromRuntime(_runtime),
      _ownsBackend = backend == null;

  final RuntimeHandle _runtime;
  final BackendApi _backend;
  final bool _ownsBackend;

  @override
  String? get authorization => _backend.authorization;

  @override
  Future<dynamic> invoke(
    Future<Response<dynamic>> Function(Openapi client, String? authorization)
    request,
  ) => _backend.invoke(request);

  @override
  String? get currentUserId => _runtime.session.user?.id;

  @override
  Future<Uint8List> fetchAvatar(String userId) => _backend.fetchAvatar(userId);

  @override
  Future<String> uploadOwnAvatar({
    required Uint8List bytes,
    required String filename,
    required String contentType,
  }) => _backend.uploadOwnAvatar(
    bytes: bytes,
    filename: filename,
    contentType: contentType,
  );

  /// 只关闭本包装自己创建的 Http 客户端。
  void close() {
    if (_ownsBackend) _backend.close();
  }
}
