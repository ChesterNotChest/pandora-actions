import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/theme/cheerful_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

Finder _button(String key) => find.byKey(ValueKey<String>(key));

Finder _surface(String key) =>
    find.descendant(of: _button(key), matching: find.byType(AnimatedContainer));

AnimatedContainer _surfaceWidget(WidgetTester tester, String key) =>
    tester.widget<AnimatedContainer>(_surface(key));

Text _label(WidgetTester tester, String key, String label) =>
    tester.widget<Text>(
      find.descendant(of: _button(key), matching: find.text(label)),
    );

BoxDecoration _surfaceDecoration(WidgetTester tester, String key) =>
    _surfaceWidget(tester, key).decoration! as BoxDecoration;

double _contrast(Color foreground, Color background) {
  final double a = foreground.computeLuminance();
  final double b = background.computeLuminance();
  return ((a > b ? a : b) + .05) / ((a < b ? a : b) + .05);
}

Future<void> _pump(
  WidgetTester tester, {
  required ThemeData theme,
  required Widget child,
  double textScale = 1.0,
  Size size = const Size(420, 800),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: theme,
      builder: (BuildContext context, Widget? inner) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: inner ?? const SizedBox.shrink(),
      ),
      home: Scaffold(body: child),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('compact cartoon buttons share both employee themes', (
    tester,
  ) async {
    final Map<String, ThemeData> themes = <String, ThemeData>{
      'classic light': AppTheme.fieldLight(),
      'classic dark': AppTheme.dark(),
      'cheerful light': CheerfulTheme.of(Brightness.light),
      'cheerful dark': CheerfulTheme.of(Brightness.dark),
    };

    for (final MapEntry<String, ThemeData> entry in themes.entries) {
      int primaryCalls = 0;
      final Completer<void> gate = Completer<void>();
      await _pump(
        tester,
        theme: entry.value,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              PaperButton(
                key: const ValueKey<String>('cartoon-primary'),
                label: '申请验收',
                cartoon: true,
                onPressed: () {
                  primaryCalls++;
                  return gate.future;
                },
              ),
              const SizedBox(height: AppSpace.xs),
              PaperButton(
                key: const ValueKey<String>('cartoon-secondary'),
                label: '编辑任务',
                variant: PaperButtonVariant.secondary,
                cartoon: true,
                onPressed: () {},
              ),
            ],
          ),
        ),
      );

      final AppColors colors = entry.value.extension<AppColors>()!;
      final BoxDecoration primary = _surfaceDecoration(
        tester,
        'cartoon-primary',
      );
      final BoxDecoration secondary = _surfaceDecoration(
        tester,
        'cartoon-secondary',
      );
      expect(primary.color, colors.butter, reason: entry.key);
      expect(secondary.color, colors.sky, reason: entry.key);
      expect(
        primary.borderRadius,
        BorderRadius.circular(12),
        reason: entry.key,
      );
      expect(primary.border!.top.width, 1.5, reason: entry.key);
      expect(primary.border!.top.color, colors.ink, reason: entry.key);
      expect(primary.boxShadow, isNotEmpty, reason: entry.key);
      expect(primary.boxShadow!.single.offset.dy, 3, reason: entry.key);
      expect(primary.boxShadow!.single.blurRadius, 0, reason: entry.key);
      expect(
        tester.getSize(_surface('cartoon-primary')).height,
        closeTo(44, .1),
        reason: '${entry.key} 的视觉高度必须紧凑',
      );
      for (final String key in <String>[
        'cartoon-primary',
        'cartoon-secondary',
      ]) {
        expect(
          tester.getSize(_button(key)).height,
          greaterThanOrEqualTo(48),
          reason: '${entry.key} 的 $key 触点不得缩小',
        );
        expect(
          tester.getSize(_button(key)).width,
          greaterThanOrEqualTo(48),
          reason: '${entry.key} 的 $key 触点宽度不得缩小',
        );
      }

      final Text primaryText = _label(tester, 'cartoon-primary', '申请验收');
      final Text secondaryText = _label(tester, 'cartoon-secondary', '编辑任务');
      final Color primaryInk = primaryText.style!.color!;
      final Color secondaryInk = secondaryText.style!.color!;
      expect(
        _contrast(primaryInk, colors.butter),
        greaterThanOrEqualTo(4.5),
        reason: '${entry.key} 主按钮前景必须可读',
      );
      expect(
        _contrast(secondaryInk, colors.sky),
        greaterThanOrEqualTo(4.5),
        reason: '${entry.key} 次按钮前景必须可读',
      );

      await tester.tap(_button('cartoon-primary'));
      await tester.pump();
      expect(primaryCalls, 1, reason: entry.key);
      expect(
        find.descendant(
          of: _button('cartoon-primary'),
          matching: find.byType(CircularProgressIndicator),
        ),
        findsOneWidget,
        reason: '${entry.key} 的提交反馈必须在按钮内部',
      );
      gate.complete();
      await tester.pumpAndSettle();
      expect(find.text('申请验收'), findsOneWidget, reason: entry.key);
    }
  });

  testWidgets('cartoon button preserves press focus and async exclusion', (
    tester,
  ) async {
    int tapCalls = 0;
    int asyncCalls = 0;
    int longPressCalls = 0;
    final Completer<void> gate = Completer<void>();
    final FocusNode focus = FocusNode();
    addTearDown(focus.dispose);
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
    addTearDown(() {
      FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic;
    });

    await _pump(
      tester,
      theme: AppTheme.fieldLight(),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            PaperButton(
              key: const ValueKey<String>('press-target'),
              label: '编辑任务',
              variant: PaperButtonVariant.secondary,
              cartoon: true,
              onPressed: () => tapCalls++,
            ),
            const SizedBox(height: AppSpace.xs),
            PaperButton(
              key: const ValueKey<String>('async-target'),
              label: '申请验收',
              cartoon: true,
              focusNode: focus,
              onPressed: () {
                asyncCalls++;
                return gate.future;
              },
            ),
            const SizedBox(height: AppSpace.xs),
            PaperButton(
              key: const ValueKey<String>('long-press-target'),
              label: '长按动作',
              cartoon: true,
              onPressed: () {},
              onLongPress: () => longPressCalls++,
            ),
            const SizedBox(height: AppSpace.xs),
            PaperButton(
              key: const ValueKey<String>('failure-target'),
              label: '会失败',
              cartoon: true,
              onPressed: () async => throw StateError('测试中的提交失败'),
            ),
            const SizedBox(height: AppSpace.xs),
            const PaperButton(
              key: ValueKey<String>('disabled-target'),
              label: '不可用',
              cartoon: true,
            ),
          ],
        ),
      ),
    );

    final TestGesture gesture = await tester.startGesture(
      tester.getCenter(_button('press-target')),
    );
    await tester.pump(const Duration(milliseconds: 120));
    expect(tapCalls, 0);
    final AnimatedContainer pressed = _surfaceWidget(tester, 'press-target');
    final BoxDecoration pressedDecoration = _surfaceDecoration(
      tester,
      'press-target',
    );
    expect(pressedDecoration.boxShadow, isEmpty);
    expect(pressed.transform, isNotNull);
    expect(pressed.transform!.storage[13], 3);

    await gesture.cancel();
    await tester.pumpAndSettle();
    final AnimatedContainer released = _surfaceWidget(tester, 'press-target');
    expect(_surfaceDecoration(tester, 'press-target').boxShadow, isNotEmpty);
    expect(released.transform, isNull);
    expect(tapCalls, 0);

    await tester.tap(_button('press-target'));
    await tester.pumpAndSettle();
    expect(tapCalls, 1);

    focus.requestFocus();
    await tester.pumpAndSettle();
    expect(focus.hasFocus, isTrue);
    final AppColors colors = AppTheme.fieldLight().extension<AppColors>()!;
    final bool hasFocusOutline = tester
        .widgetList<DecoratedBox>(
          find.descendant(
            of: _button('async-target'),
            matching: find.byType(DecoratedBox),
          ),
        )
        .any((DecoratedBox box) {
          final Decoration decoration = box.decoration;
          if (decoration is! BoxDecoration) return false;
          final BoxBorder? border = decoration.border;
          return border is Border &&
              border.top.color == colors.focus &&
              border.top.width == AppStroke.strong;
        });
    expect(hasFocusOutline, isTrue);

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(asyncCalls, 1, reason: '键盘激活必须走同一提交路径');
    expect(
      find.descendant(
        of: _button('async-target'),
        matching: find.byType(CircularProgressIndicator),
      ),
      findsOneWidget,
    );

    await tester.tap(_button('async-target'), warnIfMissed: false);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(asyncCalls, 1, reason: '提交中必须忽略重复点击与重复键盘激活');

    gate.complete();
    await tester.pumpAndSettle();
    expect(find.text('申请验收'), findsOneWidget);

    await tester.longPress(_button('long-press-target'));
    await tester.pumpAndSettle();
    expect(longPressCalls, 1);

    await tester.tap(_button('failure-target'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('会失败'), findsOneWidget);

    await tester.tap(_button('disabled-target'), warnIfMissed: false);
    await tester.pump();
    final Semantics semantics = tester.widget<Semantics>(
      find
          .descendant(
            of: _button('disabled-target'),
            matching: find.byType(Semantics),
          )
          .first,
    );
    expect(semantics.properties.enabled, isFalse);
  });

  testWidgets('long cartoon actions fit narrow large text', (tester) async {
    const String longSecondary = '修改并重新提交完整任务资料';
    const String longPrimary = '申请验收全部交付材料';
    int taps = 0;

    await _pump(
      tester,
      theme: CheerfulTheme.of(Brightness.light),
      textScale: 1.5,
      size: const Size(320, 800),
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: 320,
          child: Wrap(
            spacing: AppSpace.xs,
            runSpacing: AppSpace.xs,
            children: <Widget>[
              PaperButton(
                key: const ValueKey<String>('long-secondary'),
                label: longSecondary,
                variant: PaperButtonVariant.secondary,
                cartoon: true,
                icon: PaperGlyph.edit,
                onPressed: () => taps++,
              ),
              PaperButton(
                key: const ValueKey<String>('long-primary'),
                label: longPrimary,
                cartoon: true,
                icon: PaperGlyph.check,
                onPressed: () => taps++,
              ),
            ],
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    for (final String key in <String>['long-secondary', 'long-primary']) {
      final String label = key == 'long-secondary'
          ? longSecondary
          : longPrimary;
      final Finder button = _button(key);
      expect(button, findsOneWidget);
      expect(
        find.descendant(of: button, matching: find.text(label)),
        findsOneWidget,
      );
      final Text text = _label(tester, key, label);
      expect(text.maxLines, isNull);
      expect(text.overflow, isNot(TextOverflow.ellipsis));
      expect(
        tester.getSize(button).height,
        greaterThanOrEqualTo(48),
        reason: '大字换行后仍保留至少 48 的点击区域',
      );
      expect(tester.getSize(_surface(key)).height, greaterThanOrEqualTo(44));
    }

    final Rect secondaryRect = tester.getRect(_button('long-secondary'));
    final Rect primaryRect = tester.getRect(_button('long-primary'));
    expect(primaryRect.top, greaterThanOrEqualTo(secondaryRect.bottom));

    await tester.tap(_button('long-secondary'));
    await tester.pump();
    expect(taps, 1);
    await tester.tap(_button('long-primary'));
    await tester.pump();
    expect(taps, 2);
    expect(tester.takeException(), isNull);
  });
}
