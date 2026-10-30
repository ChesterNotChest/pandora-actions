import 'dart:typed_data';

/// 客户端头像预检。
///
/// 与 `backend--user` 的 2 MiB 上限和 PNG/JPEG 真实格式一致；尺寸由服务端
/// 解码后复核。客户端只做即时反馈，不能替代服务端校验。
class AvatarRules {
  const AvatarRules._();

  static const int maxBytes = 2 * 1024 * 1024;

  static String? validate(Uint8List bytes) {
    if (bytes.isEmpty) return '请选择 PNG 或 JPEG 图片';
    if (bytes.length > maxBytes) return '头像不能超过 2 MiB';
    if (!_isPng(bytes) && !_isJpeg(bytes)) {
      return '只支持 PNG 或 JPEG 图片';
    }
    return null;
  }

  static bool _isPng(Uint8List bytes) =>
      bytes.length >= 8 &&
      bytes[0] == 0x89 &&
      bytes[1] == 0x50 &&
      bytes[2] == 0x4E &&
      bytes[3] == 0x47 &&
      bytes[4] == 0x0D &&
      bytes[5] == 0x0A &&
      bytes[6] == 0x1A &&
      bytes[7] == 0x0A;

  static bool _isJpeg(Uint8List bytes) =>
      bytes.length >= 3 &&
      bytes[0] == 0xFF &&
      bytes[1] == 0xD8 &&
      bytes[2] == 0xFF;
}
