import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/paper_ui.dart';
import '../../style/field_visual_style.dart';
import 'profile_widgets.dart';

/// 与修改入口共用卡片，仅将箭头替换为原地开关。
class ProfileThemeSwitch extends StatelessWidget {
  const ProfileThemeSwitch({super.key});
  static const rowKey = ValueKey('profile-theme-row');
  static const switchKey = ValueKey('profile-theme-switch');
  static const retryKey = ValueKey('profile-theme-retry');
  @override
  Widget build(BuildContext context) {
    final controller = FieldVisualStyleScope.maybeOf(context)!;
    final cheerful = controller.value == FieldVisualStyle.cheerful;
    void toggle() => controller.select(
      cheerful ? FieldVisualStyle.classic : FieldVisualStyle.cheerful,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ProfileActionRow(
          key: rowKey,
          glyph: PaperGlyph.edit,
          label: cheerful ? '卡通主题' : '办公主题',
          onTap: controller.isSaving ? null : toggle,
          trailing: Semantics(
            label: '卡通主题，关闭切换办公主题',
            child: Switch(
              key: switchKey,
              value: cheerful,
              onChanged: controller.isSaving ? null : (_) => toggle(),
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
        ),
        if (controller.storageWarning != null) ...[
          const SizedBox(height: AppSpace.xs),
          ProfileNotice(
            title: '主题设置未保存',
            message: controller.storageWarning!,
            glyph: PaperGlyph.warning,
            actionLabel: '重试保存',
            actionKey: retryKey,
            onAction: controller.isSaving ? null : controller.save,
          ),
        ],
        if (controller.isSaving)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.xxs),
            child: Text('正在保存主题…', style: AppTheme.text(context).dense),
          ),
      ],
    );
  }
}
