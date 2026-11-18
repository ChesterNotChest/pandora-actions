import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/theme/cheerful_theme.dart';
import 'package:pandora_actions/core/ui/cheerful_art.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/core/ui/cheerful_sketch_border.dart';

import 'style_app_support.dart';
import 'style_preview_support.dart';

void main() {
  testWidgets('不同功能图案与内容区手账槽位', (tester) async {
    final hashes = <String>{};
    final boundary = GlobalKey();
    for (final brightness in Brightness.values) {
      for (final motif in CheerfulMotif.values) {
        await tester.pumpWidget(
          MaterialApp(
            theme: CheerfulTheme.of(brightness),
            home: CheerfulArtScope(
              motif: motif,
              child: Center(
                child: RepaintBoundary(
                  key: boundary,
                  child: const CheerfulArt(),
                ),
              ),
            ),
          ),
        );
        final art = find.byType(CheerfulArt);
        expect(CheerfulArtScope.of(tester.element(art)), motif);
        expect(
          find.descendant(of: art, matching: find.byType(IgnorePointer)),
          findsOneWidget,
        );
        expect(
          find.descendant(of: art, matching: find.byType(ExcludeSemantics)),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
        if (brightness == Brightness.light) {
          final render =
              boundary.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary;
          await tester.runAsync(() async {
            final image = await render.toImage();
            final bytes = await image.toByteData(
              format: ui.ImageByteFormat.rawRgba,
            );
            hashes.add(base64Encode(bytes!.buffer.asUint8List()));
            image.dispose();
          });
        }
      }
    }
    expect(hashes, hasLength(CheerfulMotif.values.length));
    Future<void> card({
      bool classic = false,
      Color? color,
      EdgeInsets? padding,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: classic
              ? AppTheme.fieldLight()
              : CheerfulTheme.of(Brightness.light),
          home: Center(
            child: PaperCard(
              color: color,
              padding: padding,
              child: const Text('真实内容'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await card();
    expect(find.byType(CheerfulCardTrim), findsOneWidget);
    await card(color: const Color(0xFFC8E9BC));
    expect(find.byType(CheerfulCardTrim), findsNothing);
    final box = tester.widget<AnimatedContainer>(
      find.descendant(
        of: find.byType(PaperCard),
        matching: find.byType(AnimatedContainer),
      ),
    );
    final paintedCard = tester.widget<CustomPaint>(
      find
          .ancestor(of: find.byWidget(box), matching: find.byType(CustomPaint))
          .first,
    );
    expect(
      (paintedCard.painter! as CheerfulSketchFramePainter).fillColor,
      const Color(0xFFC8E9BC),
    );
    await card(padding: EdgeInsets.zero);
    expect(find.byType(CheerfulCardTrim), findsNothing);
    await card(classic: true);
    expect(
      tester
          .widget<CustomPaint>(find.byKey(const ValueKey('cheerful-card-trim')))
          .painter,
      isNull,
    );
  });
  testWidgets('内容装饰适配与业务触点不相交', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    addTearDown(tester.view.reset);
    var edits = 0;
    Future<void> mount({
      double width = 390,
      double scale = 1,
      bool classic = false,
    }) async {
      tester.view.physicalSize = Size(width, 844);
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(
        MaterialApp(
          theme: classic
              ? AppTheme.fieldLight()
              : CheerfulTheme.of(Brightness.light),
          home: MediaQuery(
            data: MediaQueryData(
              size: Size(width, 844),
              textScaler: TextScaler.linear(scale),
            ),
            child: Scaffold(
              body: CheerfulArtScope(
                motif: CheerfulMotif.checklist,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: CheerfulIllustratedRow(
                    child: TextField(
                      controller: controller,
                      onChanged: (_) => edits++,
                      decoration: const InputDecoration(hintText: '搜索任务'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await mount();
    expect(find.byType(CheerfulArt), findsOneWidget);
    expect(
      tester
          .getRect(find.byType(CheerfulArt))
          .overlaps(tester.getRect(find.byType(TextField))),
      isFalse,
    );
    await tester.tap(find.byType(TextField));
    await tester.enterText(find.byType(TextField), '需要搜索的任务');
    expect(edits, 1);
    await mount(width: 320);
    expect(find.byType(CheerfulArt), findsNothing);
    await tester.tap(find.byType(TextField));
    await tester.enterText(find.byType(TextField), '窄屏搜索');
    expect(edits, 2);
    await mount(scale: 1.5);
    expect(find.byType(CheerfulArt), findsNothing);
    expect(controller.text, '窄屏搜索');
    await mount(classic: true);
    expect(find.byType(CheerfulArt), findsNothing);
    expect(controller.text, '窄屏搜索');
    expect(tester.takeException(), isNull);
  });
  testWidgets('多图案代表页浅深窄屏实际截图', (tester) async {
    await tester.runAsync(() async {
      await (FontLoader(
        AppTheme.fontFamily,
      )..addFont(rootBundle.load('assets/fonts/NotoSansSC-VF.ttf'))).load();
      await (FontLoader(
        'MaterialIcons',
      )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    });
    addTearDown(() => resetPreviewView(tester));
    const cases = {
      'home': ('/', CheerfulMotif.cat),
      'calendar': ('/calendar', CheerfulMotif.calendar),
      'taskOverview': ('/calendar/tasks', CheerfulMotif.checklist),
      'taskDetail': ('/task/t1', CheerfulMotif.checklist),
      'journal': ('/journal', CheerfulMotif.journal),
      'notifications': ('/notifications', CheerfulMotif.envelope),
      'notificationDetail': ('/notifications/1', CheerfulMotif.letter),
      'ai': ('/ai', CheerfulMotif.bulb),
      'profile': ('/profile', CheerfulMotif.coffee),
    };
    for (final mode in ['light', 'dark', 'narrow']) {
      for (final entry in cases.entries) {
        final f = PreviewFixture();
        await pumpActualApp(tester, f, entry.value.$1, mode: mode);
        expect(tester.takeException(), isNull, reason: '${entry.key}-$mode');
        final scopes = tester.widgetList<CheerfulArtScope>(
          find.byType(CheerfulArtScope),
        );
        expect(
          scopes.any((s) => s.motif == entry.value.$2),
          isTrue,
          reason: entry.key,
        );
        if (['notifications', 'notificationDetail', 'ai'].contains(entry.key)) {
          expect(find.byType(CheerfulIllustratedRow), findsWidgets);
          expect(
            find.byKey(const ValueKey('cheerful-header-art')),
            findsNothing,
          );
          expect(
            find.byKey(const ValueKey('cheerful-content-art')),
            mode == 'narrow' ? findsNothing : findsWidgets,
          );
        }
        if (entry.key == 'journal' && mode != 'narrow') {
          expect(find.byType(CheerfulRuledPaper), findsWidgets);
        }
        await savePreview(tester, '${entry.key}-$mode', folder: 'varied-art');
        await tester.pumpWidget(const SizedBox.shrink());
        f.dispose();
      }
    }
  });
}
