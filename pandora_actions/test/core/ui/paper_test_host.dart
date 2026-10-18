import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';

/// 控件测试的统一宿主：同一套主题、可选文字缩放与主题模式。
///
/// 主题通过生产用 [AppTheme] 注入，测试不自己拼一套色板 —— 否则测的就不是真实外观。
class PaperTestHost extends StatelessWidget {
  const PaperTestHost({
    super.key,
    required this.child,
    this.brightness = Brightness.light,
    this.textScale = 1.0,
    this.mediaSize = const Size(420, 800),
    this.padding = EdgeInsets.zero,
  });

  final Widget child;
  final Brightness brightness;
  final double textScale;
  final Size mediaSize;

  /// 模拟状态栏/刘海等安全区；[PageHeader] 的 `SafeArea` 会消费它。
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: brightness == Brightness.dark
          ? ThemeMode.dark
          : ThemeMode.light,
      builder: (BuildContext context, Widget? inner) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
            padding: padding,
            viewPadding: padding,
          ),
          child: inner ?? const SizedBox.shrink(),
        );
      },
      home: Scaffold(body: child),
    );
  }
}

/// 在测试宿主里挂载控件。
Future<void> pumpPaper(
  WidgetTester tester,
  Widget child, {
  Brightness brightness = Brightness.light,
  double textScale = 1.0,
  Size mediaSize = const Size(420, 800),
  EdgeInsets padding = EdgeInsets.zero,
}) async {
  tester.view.physicalSize = mediaSize;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    PaperTestHost(
      brightness: brightness,
      textScale: textScale,
      mediaSize: mediaSize,
      padding: padding,
      child: child,
    ),
  );
  await tester.pump();
}

/// 从给定位置向下拖动 [distance]，返回松手前的指针位置。
///
/// 用多次小位移而不是一次大跳：手势识别器按主位移方向仲裁，
/// 一次大跳会让测试绕过真实的竞技场行为。
Future<TestGesture> dragVertically(
  WidgetTester tester,
  Offset start,
  double distance, {
  int steps = 12,
  bool release = true,
}) async {
  final TestGesture gesture = await tester.startGesture(start);
  await tester.pump(const Duration(milliseconds: 16));
  final double step = distance / steps;
  for (int i = 0; i < steps; i++) {
    await gesture.moveBy(Offset(0, step));
    await tester.pump(const Duration(milliseconds: 16));
  }
  if (release) {
    await gesture.up();
    await tester.pump();
  }
  return gesture;
}

/// 横向拖动，用于验证「横向占优不触发下拉刷新」。
Future<TestGesture> dragHorizontally(
  WidgetTester tester,
  Offset start,
  double distance, {
  int steps = 12,
  bool release = true,
}) async {
  final TestGesture gesture = await tester.startGesture(start);
  await tester.pump(const Duration(milliseconds: 16));
  final double step = distance / steps;
  for (int i = 0; i < steps; i++) {
    await gesture.moveBy(Offset(step, 0));
    await tester.pump(const Duration(milliseconds: 16));
  }
  if (release) {
    await gesture.up();
    await tester.pump();
  }
  return gesture;
}

/// 让在下一次微任务/动画里完成的 Future 落地。
Future<void> settleAsync(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pumpAndSettle();
}
