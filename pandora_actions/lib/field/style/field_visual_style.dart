import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/cheerful_theme.dart';
import 'field_visual_style_store.dart';

/// 构建初值、程序控制与“我的”页共享同一主题定义。
enum FieldVisualStyle {
  classic,
  cheerful;

  static FieldVisualStyle parse(String value) => switch (value) {
    'classic' => classic,
    'cheerful' => cheerful,
    _ => throw ArgumentError.value(
      value,
      'PANDORA_FIELD_STYLE',
      '仅支持 classic 或 cheerful',
    ),
  };
  static FieldVisualStyle configured({String? rawValue}) => parse(
    rawValue ??
        const String.fromEnvironment(
          'PANDORA_FIELD_STYLE',
          defaultValue: 'cheerful',
        ),
  );
  ThemeData theme(Brightness brightness) => this == cheerful
      ? CheerfulTheme.of(brightness)
      : brightness == Brightness.dark
      ? AppTheme.dark()
      : AppTheme.fieldLight();
}

class FieldVisualStyleController extends ValueNotifier<FieldVisualStyle> {
  FieldVisualStyleController([FieldVisualStyle? initial, this.store])
    : super(initial ?? FieldVisualStyle.configured());
  final FieldVisualStyleStore? store;
  bool _saving = false;
  bool _disposed = false;
  int _revision = 0;
  String? _storageWarning;
  bool get isSaving => _saving;
  String? get storageWarning => _storageWarning;

  @override
  set value(FieldVisualStyle next) {
    _revision++;
    super.value = next;
  }

  /// 在挂载业务页面前恢复；晚到的读取不能覆盖后续程序选择。
  Future<void> restore() async {
    if (store == null) return;
    final revision = _revision;
    try {
      final raw = await store!.read();
      if (_disposed || revision != _revision) return;
      if (raw != null) value = FieldVisualStyle.parse(raw);
      _storageWarning = null;
    } on Object {
      if (_disposed || revision != _revision) return;
      _storageWarning = '无法读取主题设置，已使用默认主题，可重试保存。';
    }
    _notify();
  }

  Future<void> select(FieldVisualStyle next) async {
    if (_disposed || _saving) return;
    value = next;
    await save();
  }

  /// 重试只保存当前偏好；不会再次切换或刷新业务。
  Future<void> save() async {
    if (_disposed || _saving || store == null) return;
    _saving = true;
    _storageWarning = null;
    _notify();
    try {
      await store!.write(value.name);
    } on Object {
      if (!_disposed) {
        _storageWarning = '主题仅本次生效，未能保存到本机，请重试。';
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

/// 保持主题源可写而不把主题依赖混入业务会话或数据仓库。
class FieldVisualStyleScope
    extends InheritedNotifier<FieldVisualStyleController> {
  const FieldVisualStyleScope({
    super.key,
    required FieldVisualStyleController controller,
    required super.child,
  }) : super(notifier: controller);
  static FieldVisualStyleController? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<FieldVisualStyleScope>()
      ?.notifier;
}
