import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image_picker_android/image_picker_android.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:pandora_actions/shared/avatar/avatar_picker.dart';

class RecordingPicker extends ImagePicker {
  int calls = 0;
  @override
  Future<XFile?> pickImage({
    required ImageSource source,
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
    bool requestFullMetadata = true,
  }) async {
    calls++;
    expect(source, ImageSource.gallery);
    expect(maxWidth, 1024);
    expect(maxHeight, 1024);
    expect(imageQuality, 90);
    expect(requestFullMetadata, isFalse);
    return XFile('test/fixtures/avatar_sample.png');
  }
}

class OtherPickerPlatform extends ImagePickerPlatform {}

void main() {
  test('androidPhotoPickerAndGalleryOptions', () async {
    final previous = ImagePickerPlatform.instance;
    addTearDown(() => ImagePickerPlatform.instance = previous);
    final android = ImagePickerAndroid();
    ImagePickerPlatform.instance = android;
    final recorder = RecordingPicker();
    final adapter = ImagePickerAvatarPicker(picker: recorder);
    expect(android.useAndroidPhotoPicker, isFalse);
    final selected = await adapter.pick();
    expect(android.useAndroidPhotoPicker, isTrue);
    expect(recorder.calls, 1);
    expect(
      selected!.bytes,
      File('test/fixtures/avatar_sample.png').readAsBytesSync(),
    );
    final other = OtherPickerPlatform();
    ImagePickerPlatform.instance = other;
    await adapter.pick();
    expect(identical(ImagePickerPlatform.instance, other), isTrue);
    expect(recorder.calls, 2);
  });

  test('channelErrorReportsMissingComponentNotMissingGallery', () {
    // Pigeon 在原生 handler 未注册时抛 channel-error；不能再把它说成
    // 「无法打开相册」，否则用户会被引导去检查相册应用而不是重装完整版本。
    final message = describeAvatarPickerError(
      PlatformException(
        code: 'channel-error',
        message: 'Unable to establish connection on channel secret/path',
      ),
    );
    expect(message, contains('相册组件未加载'));
    expect(message, isNot(contains('无法打开相册')));
    expect(message, isNot(contains('secret/path')));
  });

  test('pickerErrorCodesMapToRecoverableMessages', () {
    final cases = <String, String>{
      'no_activity': '当前没有可用的前台界面',
      'no_valid_media_uri': '无法读取所选图片',
      'photo_access_denied': '无法访问照片',
      'already_active': '相册已打开',
    };
    for (final entry in cases.entries) {
      final message = describeAvatarPickerError(
        PlatformException(code: entry.key, message: 'secret/path'),
      );
      expect(message, contains(entry.value), reason: entry.key);
      expect(message, isNot(contains('secret/path')), reason: entry.key);
    }
  });

  test('unknownPlatformErrorUsesGenericRecoveryCopy', () {
    expect(
      describeAvatarPickerError(
        PlatformException(code: 'unknown', message: 'secret/path'),
      ),
      contains('无法打开相册'),
    );
    expect(
      describeAvatarPickerError(StateError('secret/path')),
      contains('无法打开相册'),
    );
  });
}
