import 'package:flutter_test/flutter_test.dart';

/// **有限** pump，代替 `pumpAndSettle`。
///
/// 员工端外壳的用例里，页面会**持续**呈现「进行中」（那正是被测行为：
/// 不可见时不该有、可见时该有），而加载指示是无限动画 ——
/// `pumpAndSettle` 会一直等到它静止，直接超时。
///
/// 这里推进固定帧数（默认 600ms > Material 路由过渡 300ms），只让过渡、动画的
/// 有限部分与微任务跑完，然后由断言检查**明确状态**；
/// 不把「等到没有动画」当成通过条件，也不靠放大超时掩盖问题。
Future<void> pumpFrames(
  WidgetTester tester, {
  int frames = 6,
  Duration step = const Duration(milliseconds: 100),
}) async {
  for (int i = 0; i < frames; i++) {
    await tester.pump(step);
  }
}
