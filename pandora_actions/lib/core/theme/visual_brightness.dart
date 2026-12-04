import 'package:flutter/material.dart';

import 'field_visual_style_store.dart';

/// 两端共享的明暗偏好：跟随系统、显式白天或显式夜间。
enum VisualBrightness {
  system,
  light,
  dark;

  /// 只接受契约内的三个值；未知值明确失败，不静默回退。
  static VisualBrightness parse(String value) => switch (value) {
    'system' => system,
    'light' => light,
    'dark' => dark,
    _ => throw ArgumentError.value(
      value,
      'VisualBrightness',
      '仅支持 system/light/dark',
    ),
  };

  ThemeMode get themeMode => switch (this) {
    system => ThemeMode.system,
    light => ThemeMode.light,
    dark => ThemeMode.dark,
  };

  /// 当前实际呈现的亮度；只有 [system] 读取系统值。
  Brightness resolve(Brightness systemBrightness) => switch (this) {
    system => systemBrightness,
    light => Brightness.light,
    dark => Brightness.dark,
  };
}

/// 与员工端风格偏好共用同一本机存储实例，但只读写明暗键。
class VisualBrightnessController extends ValueNotifier<VisualBrightness> {
  VisualBrightnessController([VisualBrightness? initial, this.store])
    : super(initial ?? VisualBrightness.system);

  final FieldVisualStyleStore? store;
  bool _saving = false;
  bool _disposed = false;
  int _revision = 0;
  String? _storageWarning;

  bool get isSaving => _saving;
  String? get storageWarning => _storageWarning;
  ThemeMode get themeMode => value.themeMode;
  Brightness resolve(Brightness systemBrightness) =>
      value.resolve(systemBrightness);

  @override
  set value(VisualBrightness next) {
    _revision++;
    super.value = next;
  }

  /// 在挂载业务页面前恢复；晚到的读取不能覆盖后续用户选择。
  Future<void> restore() async {
    if (store == null) return;
    final revision = _revision;
    try {
      final raw = await store!.readBrightness();
      if (_disposed || revision != _revision) return;
      if (raw != null) value = VisualBrightness.parse(raw);
      _storageWarning = null;
    } on Object {
      if (_disposed || revision != _revision) return;
      value = VisualBrightness.system;
      _storageWarning = '无法读取明暗设置，已跟随系统，可重试保存。';
    }
    _notify();
  }

  Future<void> select(VisualBrightness next) async {
    if (_disposed || _saving) return;
    value = next;
    await save();
  }

  /// 按当前实际亮度选择相反项；只改明暗，不改风格或认证。
  Future<void> toggle(Brightness systemBrightness) async {
    final next = resolve(systemBrightness) == Brightness.dark
        ? VisualBrightness.light
        : VisualBrightness.dark;
    await select(next);
  }

  /// 重试只保存当前明暗；不重读、不改风格或认证。
  Future<void> save() async {
    if (_disposed || _saving || store == null) return;
    _saving = true;
    _storageWarning = null;
    _notify();
    try {
      await store!.writeBrightness(value.name);
    } on Object {
      if (!_disposed) {
        _storageWarning = '明暗设置仅本次生效，未能保存到本机，请重试。';
      }
    } finally {
      _saving = false;
      _notify();
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// 员工端与 Web 管理端读取同一份明暗状态的入口。
class VisualBrightnessScope
    extends InheritedNotifier<VisualBrightnessController> {
  const VisualBrightnessScope({
    super.key,
    required VisualBrightnessController controller,
    required super.child,
  }) : super(notifier: controller);

  static VisualBrightnessController? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<VisualBrightnessScope>()
      ?.notifier;
}
