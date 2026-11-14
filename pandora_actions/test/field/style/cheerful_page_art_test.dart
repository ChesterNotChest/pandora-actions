import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/theme/cheerful_theme.dart';
import 'package:pandora_actions/core/ui/cheerful_art.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/core/ui/cheerful_paper.dart';

import 'style_app_support.dart';
import 'style_preview_support.dart';

void main() {
  testWidgets('共享页眉图案不占用业务触点且按空间隐藏', (tester) async {
    addTearDown(tester.view.reset);
    var back = 0, save = 0;
    Future<void> mount({
      double width = 390,
      double scale = 1,
      bool classic = false,
      Widget? contextWidget,
      bool bookmark = false,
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
              appBar: PageHeader(
                showBack: true,
                onBack: () => back++,
                contextWidget: contextWidget,
                actions: [
                  HeaderAction(
                    glyph: PaperGlyph.check,
                    semanticLabel: '保存',
                    onPressed: () => save++,
                  ),
                  if (bookmark) HeaderAction.context('很长的上下文书签'),
                ],
              ),
              body: const SizedBox(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await mount();
    expect(find.byKey(const ValueKey('cheerful-header-art')), findsOneWidget);
    final initialHeaderSize = tester.getSize(find.byType(PageHeader));
    final backRect = tester.getRect(find.bySemanticsLabel('返回'));
    final saveRect = tester.getRect(find.bySemanticsLabel('保存'));
    final artRect = tester.getRect(find.byType(CheerfulArt));
    expect(backRect.width, greaterThanOrEqualTo(48));
    expect(saveRect.width, greaterThanOrEqualTo(48));
    expect(artRect.overlaps(backRect), isFalse);
    expect(artRect.overlaps(saveRect), isFalse);
    await tester.tap(find.bySemanticsLabel('返回'));
    await tester.tap(find.bySemanticsLabel('保存'));
    expect(back, 1);
    expect(save, 1);
    await mount(classic: true);
    expect(find.byType(CheerfulArt), findsNothing);
    expect(tester.getSize(find.byType(PageHeader)), initialHeaderSize);
    await mount(width: 320);
    expect(find.byType(CheerfulArt), findsNothing);
    await tester.tap(find.bySemanticsLabel('保存'));
    expect(save, 2);
    await mount(scale: 1.5);
    expect(find.byType(CheerfulArt), findsNothing);
    await mount(contextWidget: const Text('2026年11月完整日期上下文'));
    expect(find.byType(CheerfulArt), findsNothing);
    await mount(bookmark: true);
    expect(find.byType(CheerfulArt), findsNothing);
    expect(tester.takeException(), isNull);
  });
  testWidgets('多页面图案与例外清单浅深窄屏实际截图', (tester) async {
    await tester.runAsync(() async {
      await (FontLoader(
        AppTheme.fontFamily,
      )..addFont(rootBundle.load('assets/fonts/NotoSansSC-VF.ttf'))).load();
      await (FontLoader(
        'MaterialIcons',
      )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    });
    addTearDown(() => resetPreviewView(tester));
    for (final mode in ['light', 'dark', 'narrow']) {
      for (final entry in routeCases.entries) {
        final f = PreviewFixture();
        await pumpActualApp(tester, f, entry.value, mode: mode);
        expect(tester.takeException(), isNull, reason: '${entry.key}-$mode');
        if (mode != 'narrow' &&
            [
              'login',
              'home',
              'journal',
              'notifications',
              'profile',
              'ai',
              'taskDetail',
              'profileEdit',
              'profilePassword',
              'calendar',
            ].contains(entry.key)) {
          if (entry.key == 'calendar') {
            // The month title hides its small art when the real font fills its
            // slot; the page still has the dedicated scenic background.
            final backdrop = find.byType(CheerfulPaper);
            expect(backdrop, findsOneWidget);
            final paint = tester.widget<CustomPaint>(
              find
                  .descendant(of: backdrop, matching: find.byType(CustomPaint))
                  .first,
            );
            expect(paint.painter, isNotNull);
            expect(tester.getSize(backdrop).height, greaterThan(600));
          } else {
            expect(find.byType(CheerfulArt), findsWidgets, reason: entry.key);
          }
        }
        if (mode == 'narrow') {
          expect(
            find.byKey(const ValueKey('cheerful-header-art')),
            findsNothing,
          );
          expect(
            find.byKey(const ValueKey('cheerful-profile-art')),
            findsNothing,
          );
          expect(
            find.byKey(const ValueKey('cheerful-calendar-art')),
            findsNothing,
          );
        }
        await savePreview(tester, '${entry.key}-$mode', folder: 'page-art');
        await tester.pumpWidget(const SizedBox.shrink());
        f.dispose();
      }
    }
  });
}
