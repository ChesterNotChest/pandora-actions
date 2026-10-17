import 'package:flutter/material.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

/// 展示配置已入选行右侧的圆形 X 移出控件。
///
/// - 只把目标**移出展示配置**：不删除、不归档、不移出目标池；
/// - 圆形轮廓（图标控件不套用文字按钮的胶囊外形），主文字色轮廓、内容表面底色；
/// - 悬停、按压、焦点与禁用状态可辨识；
/// - 有准确的无障碍名称，可通过悬停/聚焦发现说明，不常驻中文按钮文字。
class GoalRemoveButton extends StatefulWidget {
  const GoalRemoveButton({
    super.key,
    required this.goalText,
    this.onPressed,
    this.enabled = true,
    this.focusNode,
    this.actionLabel = '从公司十大目标移出',
  });

  final String goalText;
  final VoidCallback? onPressed;
  final bool enabled;
  final FocusNode? focusNode;
  final String actionLabel;

  @override
  State<GoalRemoveButton> createState() => _GoalRemoveButtonState();
}

class _GoalRemoveButtonState extends State<GoalRemoveButton> {
  bool _hovered = false;
  bool _focused = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.colors(context);
    final bool active = widget.enabled;

    final Color borderColor = !active
        ? colors.inkMuted
        : (_focused ? colors.focus : colors.ink);
    final Color glyphColor = active ? colors.ink : colors.inkMuted;
    final Color background = !active
        ? colors.surface
        : (_pressed
              ? colors.butter
              : (_hovered ? colors.butter : colors.surface));

    return Tooltip(
      message: '${widget.actionLabel}（只移出配置，不删除、不归档）',
      child: Semantics(
        label: '${widget.actionLabel}：${widget.goalText}',
        child: InkWell(
          onTap: active ? widget.onPressed : null,
          focusNode: widget.focusNode,
          canRequestFocus: active,
          customBorder: const CircleBorder(),
          onHover: (bool value) => setState(() => _hovered = value),
          onFocusChange: (bool value) => setState(() => _focused = value),
          onHighlightChanged: (bool value) => setState(() => _pressed = value),
          child: SizedBox(
            width: 44,
            height: 44,
            child: Center(
              child: Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: background,
                  border: Border.all(
                    color: borderColor,
                    width: _focused ? AppStroke.strong : AppStroke.hair,
                  ),
                ),
                child: Center(
                  child: PaperIcon(
                    PaperGlyph.close,
                    size: 20,
                    color: glyphColor,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
