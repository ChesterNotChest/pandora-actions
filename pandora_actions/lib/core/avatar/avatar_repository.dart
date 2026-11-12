import 'dart:typed_data';

import 'package:flutter/widgets.dart';

/// 头像字节读取与本人上传的应用层端口。
///
/// 图片字节必须由共享认证/TLS 传输层携带当前会话凭据获取；本端口不提供
/// 公开 URL 或裸 `NetworkImage` 路径。读取失败由实现映射为 null 或异常，
/// UI 统一回退姓名首字。
abstract interface class AvatarRepository {
  /// 读取指定用户的头像；未设置、无权限或文件缺失时返回 null。
  Future<Uint8List?> read(String userId, {bool refresh = false});

  /// 上传当前登录用户的头像，成功返回服务端归一化后的字节。
  Future<Uint8List> uploadOwn(Uint8List bytes);

  /// 把已知字节写入本会话缓存（上传成功后使用）。
  void put(String userId, Uint8List bytes);

  /// 丢弃某用户的缓存，下一次读取重新请求。
  void invalidate(String userId);

  /// 头像字节变化通知（写入、失效）。
  ///
  /// 已挂载的头像组件（首页问候、「我的」、人员页）都监听同一个端口：
  /// 本人上传成功后，无需重建页面也能重读本会话缓存拿到新图。
  Listenable get updates;
}

/// 未接线时的显式回退：读取无图，上传明确失败。
class UnavailableAvatarRepository implements AvatarRepository {
  const UnavailableAvatarRepository();

  /// 从不发通知：该实现没有任何字节写入。
  static final ChangeNotifier _never = ChangeNotifier();

  @override
  Future<Uint8List?> read(String userId, {bool refresh = false}) async => null;

  @override
  Future<Uint8List> uploadOwn(Uint8List bytes) async {
    throw StateError('头像上传端口未接入');
  }

  @override
  void put(String userId, Uint8List bytes) {}

  @override
  void invalidate(String userId) {}

  @override
  Listenable get updates => _never;
}

/// 把共享头像端口放到路由树上方；独立测试可显式包一层。
class AvatarRepositoryScope extends InheritedWidget {
  const AvatarRepositoryScope({
    super.key,
    required this.repository,
    required super.child,
  });

  final AvatarRepository? repository;

  static AvatarRepository? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<AvatarRepositoryScope>()
      ?.repository;

  @override
  bool updateShouldNotify(AvatarRepositoryScope oldWidget) =>
      oldWidget.repository != repository;
}
