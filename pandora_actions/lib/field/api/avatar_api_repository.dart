import 'package:flutter/foundation.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/shared/avatar/avatar_repository.dart';
import 'package:pandora_actions/shared/avatar/avatar_transport.dart';

/// 真实头像端口：读取/上传都走共享认证/TLS 请求边界。
///
/// 读取结果按用户 id 缓存在本会话内；未设置、无权限、文件缺失都按“无图”
/// 返回 null，由 UI 回退文字头像。网络/服务端错误继续抛出，避免把失败伪装成
/// 没有头像。
///
/// 自身也是头像变化的通知源：上传成功写入缓存后广播，已挂载的头像组件
/// （首页问候、「我的」页、人员页）无需重建即可重读新字节。
class AvatarApiRepository extends ChangeNotifier implements AvatarRepository {
  AvatarApiRepository(this.transport);

  final AvatarTransport transport;
  final Map<String, Future<Uint8List?>> _cache = <String, Future<Uint8List?>>{};

  @override
  Listenable get updates => this;

  @override
  Future<Uint8List?> read(String userId, {bool refresh = false}) async {
    if (userId.trim().isEmpty) return null;
    if (refresh) _cache.remove(userId);
    final Future<Uint8List?> future = _cache[userId] ??= _readOrNull(userId);
    try {
      return await future;
    } catch (_) {
      if (identical(_cache[userId], future)) _cache.remove(userId);
      rethrow;
    }
  }

  Future<Uint8List?> _readOrNull(String userId) async {
    try {
      return await transport.fetchAvatar(userId);
    } on AppFailure catch (failure) {
      if (failure.kind == FailureKind.notFound ||
          failure.kind == FailureKind.forbidden) {
        return null;
      }
      rethrow;
    }
  }

  @override
  Future<Uint8List> uploadOwn(Uint8List bytes) async {
    await transport.uploadOwnAvatar(
      bytes: bytes,
      filename: 'avatar.png',
      contentType: 'image/png',
    );
    final String? userId = transport.currentUserId;
    if (userId == null || userId.trim().isEmpty) {
      throw AppFailure.unauthorized(message: '当前登录状态已失效，请重新登录');
    }
    // 上传已成功。后续取回服务端归一化字节只是刷新预览；若这一次读取失败，
    // 不能把已经生效的上传改判为失败。先用本地字节占住缓存，下一次读取再取
    // 服务端的 PNG。
    try {
      final Uint8List normalized = await transport.fetchAvatar(userId);
      put(userId, normalized);
      return normalized;
    } on Object {
      final Uint8List local = Uint8List.fromList(bytes);
      put(userId, local);
      return local;
    }
  }

  @override
  void put(String userId, Uint8List bytes) {
    final Uint8List copy = Uint8List.fromList(bytes);
    _cache[userId] = Future<Uint8List?>.value(copy);
    notifyListeners();
  }

  @override
  void invalidate(String userId) {
    if (_cache.remove(userId) == null) return;
    notifyListeners();
  }
}
