import 'package:image_picker/image_picker.dart';
import 'package:flutter/services.dart';
import 'package:image_picker_android/image_picker_android.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';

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
    // Android 15 及以下默认使用旧 GET_CONTENT；优先使用系统照片选择器，
    // 不可用时由插件的 ActivityResultContract 提供兼容回退。
    final implementation = ImagePickerPlatform.instance;
    if (implementation is ImagePickerAndroid) {
      implementation.useAndroidPhotoPicker = true;
    }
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

/// 仅输出可用于恢复操作的文案，平台原话可能含路径或其他内部信息。
String describeAvatarPickerError(Object error) {
  if (error is MissingPluginException) {
    return '相册功能未正确加载，请完全关闭应用后重开；仍无法使用时请安装最新完整版本';
  }
  if (error is PlatformException) {
    return switch (error.code) {
      'photo_access_denied' ||
      'photo_access_restricted' ||
      'permission_denied' => '无法访问照片，请在系统设置中允许照片访问后重新选择',
      // Pigeon 在原生 handler 未注册时抛 channel-error；这与「系统没有相册
      // 应用」不同，恢复动作是重新打开/安装完整版本，而不是让用户去相册里找。
      'channel-error' ||
      'missing-plugin' => '相册组件未加载，请完全关闭应用后重开；仍无法使用时请安装最新完整版本',
      'no_activity' => '当前没有可用的前台界面，请回到应用后重新选择；仍失败时请重启应用',
      'no_available_picker' ||
      'no_available_activity' ||
      'activity_not_found' => '没有可用的图片选择器，请检查系统相册或文件应用是否已启用后重试',
      'no_valid_image_uri' ||
      'no_valid_media_uri' => '无法读取所选图片，请重新选择；若图片在云端，请先下载到本机后再试',
      'already_active' => '相册已打开，请先完成或关闭当前选择，再重新选择',
      _ => '无法打开相册，请关闭相册后重试；仍失败时请重启应用',
    };
  }
  return '无法打开相册，请重新选择；仍失败时请重启应用';
}
