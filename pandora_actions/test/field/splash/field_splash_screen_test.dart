import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/splash/field_splash_screen.dart';

void main() {
  group('开屏最短停留', () {
    final DateTime started = DateTime(2026, 11, 25, 9);

    test('刚进入时还剩完整时长', () {
      expect(
        remainingSplashDelay(
          startedAt: started,
          now: started,
          minimum: fieldSplashMinimumDuration,
        ),
        fieldSplashMinimumDuration,
      );
    });

    test('已停留一部分时按剩余补齐', () {
      expect(
        remainingSplashDelay(
          startedAt: started,
          now: started.add(const Duration(seconds: 1)),
          minimum: fieldSplashMinimumDuration,
        ),
        const Duration(seconds: 2),
      );
    });

    test('刚好满 3 秒不再等待', () {
      expect(
        remainingSplashDelay(
          startedAt: started,
          now: started.add(fieldSplashMinimumDuration),
          minimum: fieldSplashMinimumDuration,
        ),
        Duration.zero,
      );
    });

    test('超过 3 秒不再追加等待', () {
      expect(
        remainingSplashDelay(
          startedAt: started,
          now: started.add(const Duration(seconds: 8)),
          minimum: fieldSplashMinimumDuration,
        ),
        Duration.zero,
      );
    });
  });

  group('开屏界面', () {
    testWidgets('展示品牌与准备提示', (WidgetTester tester) async {
      await tester.pumpWidget(const MaterialApp(home: FieldSplashScreen()));
      await tester.pumpAndSettle();

      expect(find.text('Pandora Actions'), findsOneWidget);
      expect(find.text('正在准备…'), findsOneWidget);
      expect(find.text('把今天，安排得刚刚好'), findsOneWidget);
    });

    testWidgets('关闭动画时仍保留文字，不依赖动效表意', (WidgetTester tester) async {
      await tester.pumpWidget(
        const MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: MaterialApp(home: FieldSplashScreen()),
        ),
      );
      await tester.pump();

      expect(find.text('Pandora Actions'), findsOneWidget);
      expect(find.text('正在准备…'), findsOneWidget);
    });

    testWidgets('可不显示准备提示', (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: FieldSplashScreen(showProgress: false)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Pandora Actions'), findsOneWidget);
      expect(find.text('正在准备…'), findsNothing);
    });
  });
  testWidgets('卡通动画播放后收敛，减少动态效果时不启动动画', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: FieldSplashScreen()));
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpAndSettle();
    expect(tester.hasRunningAnimations, isFalse);
    await tester.pumpWidget(const SizedBox.shrink());
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(const MaterialApp(home: FieldSplashScreen()));
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
    expect(find.text('Pandora Actions'), findsOneWidget);
    expect(find.text('正在准备…'), findsOneWidget);
  });
  testWidgets('小屏大字号保留品牌与准备提示且无布局溢出', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(1.6)),
          child: child!,
        ),
        home: const FieldSplashScreen(),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Pandora Actions'), findsOneWidget);
    expect(find.text('正在准备…'), findsOneWidget);
  });
}
