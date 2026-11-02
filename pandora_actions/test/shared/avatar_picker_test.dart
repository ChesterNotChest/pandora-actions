import 'dart:io';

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
}
