import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// 与会话凭据独立的本机外观偏好；不调用业务接口。
abstract interface class FieldVisualStyleStore {
  Future<String?> read();
  Future<void> write(String style);
}

class SecureFieldVisualStyleStore implements FieldVisualStyleStore {
  const SecureFieldVisualStyleStore({
    this.storage = const FlutterSecureStorage(),
  });
  static const key = 'pandora.field.visual_style.v1';
  final FlutterSecureStorage storage;
  @override
  Future<String?> read() => storage.read(key: key);
  @override
  Future<void> write(String style) => storage.write(key: key, value: style);
}
