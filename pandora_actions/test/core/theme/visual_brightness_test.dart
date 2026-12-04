import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/field_visual_style_store.dart';
import 'package:pandora_actions/core/theme/visual_brightness.dart';
import 'package:pandora_actions/field/style/field_visual_style.dart';

class _Store implements FieldVisualStyleStore {
  String? style;
  String? brightness;
  bool readBrightnessFails = false;
  bool writeBrightnessFails = false;
  int styleWrites = 0;
  int brightnessWrites = 0;

  @override
  Future<String?> read() async => style;

  @override
  Future<void> write(String value) async {
    styleWrites++;
    style = value;
  }

  @override
  Future<String?> readBrightness() async {
    if (readBrightnessFails) throw StateError('read brightness');
    return brightness;
  }

  @override
  Future<void> writeBrightness(String value) async {
    brightnessWrites++;
    if (writeBrightnessFails) throw StateError('write brightness');
    brightness = value;
  }
}

void main() {
  test('无偏好跟随系统', () async {
    final store = _Store();
    final controller = VisualBrightnessController(
      VisualBrightness.system,
      store,
    );
    addTearDown(controller.dispose);

    await controller.restore();
    expect(controller.value, VisualBrightness.system);
    expect(controller.themeMode, ThemeMode.system);
    expect(controller.resolve(Brightness.light), Brightness.light);
    expect(controller.resolve(Brightness.dark), Brightness.dark);
    expect(store.brightnessWrites, 0);
    expect(store.styleWrites, 0);
  });

  test('显式白天夜间持久化', () async {
    final store = _Store();
    final controller = VisualBrightnessController(
      VisualBrightness.system,
      store,
    );
    addTearDown(controller.dispose);

    await controller.select(VisualBrightness.light);
    expect(store.brightness, 'light');
    final restoredLight = VisualBrightnessController(null, store);
    addTearDown(restoredLight.dispose);
    await restoredLight.restore();
    expect(restoredLight.value, VisualBrightness.light);
    expect(restoredLight.themeMode, ThemeMode.light);

    await restoredLight.select(VisualBrightness.dark);
    final restoredDark = VisualBrightnessController(null, store);
    addTearDown(restoredDark.dispose);
    await restoredDark.restore();
    expect(restoredDark.value, VisualBrightness.dark);
    expect(restoredDark.themeMode, ThemeMode.dark);
  });

  test('风格与明暗使用独立键', () async {
    final store = _Store();
    final style = FieldVisualStyleController(FieldVisualStyle.cheerful, store);
    final brightness = VisualBrightnessController(
      VisualBrightness.system,
      store,
    );
    addTearDown(style.dispose);
    addTearDown(brightness.dispose);

    await style.select(FieldVisualStyle.classic);
    await brightness.select(VisualBrightness.dark);
    expect(store.style, 'classic');
    expect(store.brightness, 'dark');
    expect(store.styleWrites, 1);
    expect(store.brightnessWrites, 1);

    final restoredStyle = FieldVisualStyleController(null, store);
    final restoredBrightness = VisualBrightnessController(null, store);
    addTearDown(restoredStyle.dispose);
    addTearDown(restoredBrightness.dispose);
    await restoredStyle.restore();
    await restoredBrightness.restore();
    expect(restoredStyle.value, FieldVisualStyle.classic);
    expect(restoredBrightness.value, VisualBrightness.dark);

    await restoredStyle.select(FieldVisualStyle.cheerful);
    expect(restoredBrightness.value, VisualBrightness.dark);
    await restoredBrightness.select(VisualBrightness.light);
    expect(restoredStyle.value, FieldVisualStyle.cheerful);
  });

  test('明暗读取失败回退系统保存失败可重试', () async {
    final store = _Store()..readBrightnessFails = true;
    final controller = VisualBrightnessController(VisualBrightness.dark, store);
    addTearDown(controller.dispose);

    await controller.restore();
    expect(controller.value, VisualBrightness.system);
    expect(controller.storageWarning, contains('无法读取'));

    store
      ..readBrightnessFails = false
      ..writeBrightnessFails = true;
    await controller.select(VisualBrightness.light);
    expect(controller.value, VisualBrightness.light);
    expect(controller.storageWarning, contains('明暗设置仅本次生效'));
    expect(store.brightnessWrites, 1);
    expect(store.styleWrites, 0);

    store.writeBrightnessFails = false;
    await controller.save();
    expect(controller.storageWarning, isNull);
    expect(store.brightness, 'light');
    expect(store.brightnessWrites, 2);
    expect(store.styleWrites, 0);
    expect(
      () => VisualBrightness.parse('sepia'),
      throwsA(isA<ArgumentError>()),
    );
  });
}
