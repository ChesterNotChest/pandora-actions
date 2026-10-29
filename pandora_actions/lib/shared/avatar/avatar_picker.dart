import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';

/// 用户选择的本地头像字节。
class PickedAvatar {
  const PickedAvatar(this.bytes);

  final Uint8List bytes;
}

/// 选图端口：页面只依赖该接口，测试可注入不触碰平台插件的替身。
abstract interface class AvatarPicker {
  Future<PickedAvatar?> pick();
}

/// 真实选图：系统相册/文件选择器，限制预览尺寸并关闭不必要元数据。
///
/// 服务端仍会重新识别真实格式、校验 2 MiB/尺寸并重编码；这里不把客户端
/// 文件名或 MIME 当成安全结论。
class ImagePickerAvatarPicker implements AvatarPicker {
  ImagePickerAvatarPicker({ImagePicker? picker})
    : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  @override
  Future<PickedAvatar?> pick() async {
    final picked = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1024,
      maxHeight: 1024,
      imageQuality: 90,
      requestFullMetadata: false,
    );
    if (picked == null) return null;
    return PickedAvatar(await picked.readAsBytes());
  }
}
