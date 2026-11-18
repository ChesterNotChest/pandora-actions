import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/cheerful_art.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/style/field_visual_style.dart';

import 'style_preview_support.dart';

class _NetworkCounter extends HttpOverrides {
  int calls = 0;
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    calls++;
    return super.createHttpClient(context);
  }
}

void main() {
  testWidgets('装饰在窄屏大字和不同状态下让位且不参与语义命中', (tester) async {
    final f = PreviewFixture();
    addTearDown(f.dispose);
    addTearDown(tester.view.reset);
    await pumpPreview(
      tester,
      f,
      'home',
      theme: FieldVisualStyle.cheerful.theme(Brightness.light),
    );
    expect(find.text('小林，早上好'), findsOneWidget);
    expect(find.text('小'), findsOneWidget);
    final decorations = tester
        .widgetList<CheerfulArt>(find.byType(CheerfulArt))
        .toList();
    expect(decorations.where((art) => art.notebook == false), hasLength(1));
    expect(
      decorations.where((art) => art.motif == CheerfulMotif.calendar),
      hasLength(1),
    );
    for (final element in find.byType(CheerfulArt).evaluate()) {
      final single = find.byWidget(element.widget);
      final pointer = find.descendant(
        of: single,
        matching: find.byType(IgnorePointer),
      );
      expect(pointer, findsOneWidget);
      expect(tester.widget<IgnorePointer>(pointer).ignoring, isTrue);
      expect(
        find.descendant(of: single, matching: find.byType(ExcludeSemantics)),
        findsOneWidget,
      );
    }
    await pumpPreview(
      tester,
      f,
      'home',
      theme: FieldVisualStyle.cheerful.theme(Brightness.light),
      size: const Size(320, 844),
      scale: 1.5,
    );
    expect(find.byType(CheerfulArt), findsNothing);
    expect(find.text('小林，早上好'), findsOneWidget);
    for (final phase in [
      AsyncPhase.loading,
      AsyncPhase.empty,
      AsyncPhase.failed,
      AsyncPhase.denied,
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: FieldVisualStyle.cheerful.theme(Brightness.light),
          home: Scaffold(
            body: AsyncRegion(
              phase: phase,
              child: const Text('正常内容'),
              onRetry: () {},
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      if (phase == AsyncPhase.failed) {
        expect(find.byType(CheerfulArt), findsNothing);
        expect(find.textContaining('重试'), findsWidgets);
      }
      if (phase == AsyncPhase.loading || phase == AsyncPhase.denied) {
        expect(find.byType(CheerfulArt), findsNothing);
      }
      expect(tester.takeException(), isNull);
    }
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('离线样式资源完整且减少动画无持续帧', (tester) async {
    final network = _NetworkCounter();
    final old = HttpOverrides.current;
    HttpOverrides.global = network;
    addTearDown(() => HttpOverrides.global = old);
    await tester.runAsync(() async {
      final font = FontLoader(AppTheme.fontFamily)
        ..addFont(rootBundle.load('assets/fonts/NotoSansSC-VF.ttf'));
      await font.load();
      final icons = FontLoader('MaterialIcons')
        ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
      await icons.load();
    });
    var taps = 0;
    for (final reduced in [false, true]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: FieldVisualStyle.cheerful.theme(Brightness.light),
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: reduced),
            child: Scaffold(
              body: Column(
                children: [
                  const CheerfulArt(),
                  const PaperIcon(PaperGlyph.home),
                  const Icon(Icons.chat_bubble_outline),
                  const Text('中文正常显示'),
                  PaperButton(label: '继续', onPressed: () => taps++),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(CheerfulArt), findsOneWidget);
      expect(find.byType(PaperIcon), findsOneWidget);
      expect(find.byIcon(Icons.chat_bubble_outline), findsOneWidget);
      final paints = find.descendant(
        of: find.byType(CheerfulArt),
        matching: find.byType(CustomPaint),
      );
      expect(tester.widget<CustomPaint>(paints).painter, isNotNull);
      expect(tester.getSize(paints), const Size(96, 72));
      await tester.tap(find.text('继续'));
      await tester.pumpAndSettle();
      expect(tester.binding.transientCallbackCount, 0);
      expect(tester.binding.hasScheduledFrame, isFalse);
      expect(tester.takeException(), isNull);
    }
    expect(taps, 2);
    expect(network.calls, 0);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
