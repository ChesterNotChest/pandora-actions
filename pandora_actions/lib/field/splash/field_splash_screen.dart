import 'package:flutter/material.dart';

/// 开屏最短停留时长：用于预热主题、字体与首帧，不预取任何登录后业务数据。
const Duration fieldSplashMinimumDuration = Duration(seconds: 3);

/// 计算开屏还需停留多久。
///
/// [minimum] 是要求的最短展示时间，[startedAt] 是进入开屏的时刻。已经在开屏
/// 上停留超过最短时长时返回 [Duration.zero]，不再额外等待。
Duration remainingSplashDelay({
  required DateTime startedAt,
  required DateTime now,
  required Duration minimum,
}) {
  final Duration elapsed = now.difference(startedAt);
  if (elapsed >= minimum) return Duration.zero;
  return minimum - elapsed;
}

/// 开屏界面：品牌展示与预热占位。
///
/// 只做视觉与语义呈现，计时与切换由调用方（`_FieldVisualStyleRootState`）负责，
/// 便于用短时长测试。
class FieldSplashScreen extends StatelessWidget {
  const FieldSplashScreen({super.key, this.showProgress = true});

  /// 是否显示「正在准备…」提示。关闭动画时仍保留文字，不依赖动效表意。
  final bool showProgress;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colors = theme.colorScheme;

    final Widget brand = Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 72,
          height: 72,
          decoration: BoxDecoration(
            color: colors.primary,
            borderRadius: BorderRadius.circular(22),
          ),
          child: Icon(Icons.check_rounded, size: 40, color: colors.onPrimary),
        ),
        const SizedBox(height: 20),
        Text(
          'Pandora Actions',
          style: theme.textTheme.headlineSmall?.copyWith(
            color: colors.onSurface,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.4,
          ),
        ),
        if (showProgress) ...<Widget>[
          const SizedBox(height: 10),
          Text(
            '正在准备…',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );

    return Scaffold(
      backgroundColor: colors.surface,
      body: Center(
        child: Semantics(
          label: 'Pandora Actions 正在启动',
          container: true,
          child: brand,
        ),
      ),
    );
  }
}
