import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/visual_brightness.dart';
import '../../../core/ui/paper_ui.dart';
import '../../style/field_visual_style.dart';
import 'profile_widgets.dart';

/// 修改密码下方的并排外观控制：左侧风格、右侧明暗，均为共享按钮。
class ProfileThemeSwitch extends StatelessWidget {
  const ProfileThemeSwitch({super.key});

  static const rowKey = ValueKey('profile-theme-row');
  static const styleKey = ValueKey('profile-theme-style');
  static const brightnessKey = ValueKey('profile-theme-brightness');
  static const styleRetryKey = ValueKey('profile-theme-style-retry');
  static const brightnessRetryKey = ValueKey('profile-theme-brightness-retry');

  @override
  Widget build(BuildContext context) {
    final styleController = FieldVisualStyleScope.maybeOf(context)!;
    final brightnessController = VisualBrightnessScope.maybeOf(context)!;
    final text = AppTheme.text(context);
    final cheerful = styleController.value == FieldVisualStyle.cheerful;
    final cartoon = cheerful;
    final resolvedBrightness = brightnessController.value.resolve(
      Theme.of(context).brightness,
    );
    final darkNow = resolvedBrightness == Brightness.dark;

    return Column(
      key: rowKey,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
              child: PaperButton(
                key: styleKey,
                label: cheerful ? '卡通主题' : '办公主题',
                variant: PaperButtonVariant.secondary,
                cartoon: cartoon,
                expand: true,
                height: 40,
                semanticHint: cheerful ? '切换到办公主题' : '切换到卡通主题',
                onPressed: styleController.isSaving
                    ? null
                    : () => styleController.select(
                        cheerful
                            ? FieldVisualStyle.classic
                            : FieldVisualStyle.cheerful,
                      ),
              ),
            ),
            const SizedBox(width: AppSpace.xs),
            Expanded(
              child: PaperButton(
                key: brightnessKey,
                label: darkNow ? '夜间' : '白天',
                variant: PaperButtonVariant.secondary,
                cartoon: cartoon,
                expand: true,
                height: 40,
                semanticHint: darkNow ? '切换到白天模式' : '切换到夜间模式',
                onPressed: brightnessController.isSaving
                    ? null
                    : () => brightnessController.toggle(
                        Theme.of(context).brightness,
                      ),
              ),
            ),
          ],
        ),
        if (styleController.isSaving || brightnessController.isSaving) ...[
          const SizedBox(height: AppSpace.xxs),
          Text(
            styleController.isSaving
                ? '正在保存风格…'
                : (brightnessController.isSaving ? '正在保存明暗…' : ''),
            style: text.dense,
          ),
        ],
        if (styleController.storageWarning != null) ...[
          const SizedBox(height: AppSpace.xs),
          ProfileNotice(
            title: '风格设置未保存',
            message: styleController.storageWarning!,
            glyph: PaperGlyph.warning,
            actionLabel: '重试保存风格',
            actionKey: styleRetryKey,
            onAction: styleController.isSaving ? null : styleController.save,
          ),
        ],
        if (brightnessController.storageWarning != null) ...[
          const SizedBox(height: AppSpace.xs),
          ProfileNotice(
            title: '明暗设置未保存',
            message: brightnessController.storageWarning!,
            glyph: PaperGlyph.warning,
            actionLabel: '重试保存明暗',
            actionKey: brightnessRetryKey,
            onAction: brightnessController.isSaving
                ? null
                : brightnessController.save,
          ),
        ],
      ],
    );
  }
}
