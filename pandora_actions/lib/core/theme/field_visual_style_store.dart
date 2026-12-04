import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// 与会话凭据独立的本机外观偏好；不调用业务接口。
///
/// 风格与明暗使用不同存储键，读写互不覆盖；员工端与 Web 管理端共享本接口，
/// 不复制第二份安全存储实现。
abstract interface class FieldVisualStyleStore {
  Future<String?> read();
  Future<void> write(String style);
  Future<String?> readBrightness();
  Future<void> writeBrightness(String brightness);
}

/// 生产实现：两个键分别读写，任一失败都向调用方显式抛出。
class SecureFieldVisualStyleStore implements FieldVisualStyleStore {
  const SecureFieldVisualStyleStore({
    this.storage = const FlutterSecureStorage(),
  });

  /// 既有员工端风格键，保持不变。
  static const key = 'pandora.field.visual_style.v1';

  /// 明暗偏好独立键；不得与 [key] 互相覆盖。
  static const brightnessKey = 'pandora.visual.brightness.v1';

  final FlutterSecureStorage storage;

  @override
  Future<String?> read() => storage.read(key: key);

  @override
  Future<void> write(String style) => storage.write(key: key, value: style);

  @override
  Future<String?> readBrightness() => storage.read(key: brightnessKey);

  @override
  Future<void> writeBrightness(String brightness) =>
      storage.write(key: brightnessKey, value: brightness);
}
