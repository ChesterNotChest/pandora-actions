import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';

/// 桌面双列布局：公司十大目标展示配置与目标池两栏顶部、底部对齐且等高。
///
/// 高度由可用工作区统一确定（[LayoutBuilder] 的有限高度；无界时退回到
/// [minHeight]），两栏放在同一个固定高度行内，因此**任何内容量、空结果、
/// 加载与失败状态都保持等高**，不按各自条目数独立收缩；
/// 也不为凑高度补充占位目标、拉伸行高或缩小文字。
class GoalTwoColumnLayout extends StatelessWidget {
  const GoalTwoColumnLayout({
    super.key,
    required this.left,
    required this.right,
    this.minHeight = 420,
    this.gap = AppSpace.adminWork,
  });

  final Widget left;
  final Widget right;

  /// 父级高度无界时使用的统一高度（两栏仍等高）。
  final double minHeight;
  final double gap;

  /// 低于该可用宽度时改为上下排列（1024 工作区、200% 系统缩放下仍可用）。
  static const double stackedBreakpoint = 700;

  /// 文字放大超过该倍数时改为上下排列，避免两个窄列里标题与动作互相挤压。
  static const double stackedTextScale = 1.6;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double textScale = MediaQuery.textScalerOf(context).scale(1);
        final bool stacked =
            constraints.maxWidth < stackedBreakpoint ||
            textScale > stackedTextScale;
        final double available = constraints.maxHeight.isFinite
            ? constraints.maxHeight
            : math.max(minHeight, MediaQuery.sizeOf(context).height);
        if (stacked) {
          // 上下排列时不再把两栏各压进半屏：每栏保留完整列头、可滚动列表
          // 与页脚，整页纵向滚动。桌面 1600×900、100% 仍走下面的并排布局。
          final double panelHeight = math.max(
            minHeight,
            math.min(560.0, available * 0.78),
          );
          return SingleChildScrollView(
            key: const ValueKey<String>('goal-layout-scroll'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                SizedBox(height: panelHeight, child: left),
                SizedBox(height: gap),
                SizedBox(height: panelHeight, child: right),
              ],
            ),
          );
        }
        final double height = constraints.maxHeight.isFinite
            ? constraints.maxHeight
            : minHeight;
        return SizedBox(
          height: height,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(child: left),
              SizedBox(width: gap),
              Expanded(child: right),
            ],
          ),
        );
      },
    );
  }
}
