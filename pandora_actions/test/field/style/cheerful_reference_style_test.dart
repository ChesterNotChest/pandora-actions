import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/theme/cheerful_theme.dart';
import 'package:pandora_actions/core/ui/cheerful_art.dart';
import 'package:pandora_actions/field/style/field_visual_style.dart';

import 'style_app_support.dart';
import 'style_preview_support.dart';

void main() {
  testWidgets('手账色板与卡通按钮粉蓝选中统一且旧风格隔离', (tester) async {
    final theme = CheerfulTheme.of(Brightness.light);
    final c = theme.extension<AppColors>()!;
    final skin = theme.extension<CheerfulSkin>()!;
    expect(c.paper, const Color(0xFFFAFAF5));
    expect(c.sky, const Color(0xFFDAEDF8));
    expect(c.coral, const Color(0xFFF6DDDA));
    expect(c.mint, const Color(0xFFE5EEDB));
    expect(c.butter, const Color(0xFFFBE7A1));
    expect(c.lilac, const Color(0xFFE8E3F3));
    expect(skin.primary, const Color(0xFF353A38));
    expect(skin.navInk, const Color(0xFF38667F));
    const selected = {WidgetState.selected};
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: Scaffold(
          body: FilledButton(onPressed: () {}, child: const Text('确认')),
        ),
      ),
    );
    final face = tester.widget<AnimatedContainer>(
      find.descendant(
        of: find.byType(FilledButton),
        matching: find.byType(AnimatedContainer),
      ),
    );
    expect((face.decoration! as BoxDecoration).color, c.butter);
    expect(theme.navigationBarTheme.indicatorColor, c.sky);
    expect(theme.switchTheme.thumbColor!.resolve(selected), skin.navInk);
    expect(theme.switchTheme.trackColor!.resolve(selected), c.sky);
    for (final b in Brightness.values) {
      expect(
        FieldVisualStyle.classic.theme(b).extension<CheerfulSkin>(),
        isNull,
      );
      expect(AppTheme.of(b).extension<CheerfulSkin>(), isNull);
    }
    expect(c.exactTagColors, isTrue);
  });
  testWidgets('本地猫咪图案适配尺寸且不参与命中和读屏', (tester) async {
    for (final b in Brightness.values) {
      for (final size in [
        const Size(96, 72),
        const Size(192, 144),
        const Size(36, 27),
      ]) {
        for (final notebook in [true, false]) {
          await tester.pumpWidget(
            MaterialApp(
              theme: CheerfulTheme.of(b),
              home: Center(
                child: CheerfulArt(size: size, notebook: notebook),
              ),
            ),
          );
          final art = find.byType(CheerfulArt);
          expect(tester.getSize(art), size);
          expect(
            find.descendant(of: art, matching: find.byType(IgnorePointer)),
            findsOneWidget,
          );
          expect(
            find.descendant(of: art, matching: find.byType(ExcludeSemantics)),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
        }
      }
    }
  });
  testWidgets('手账风代表页浅深窄屏实际截图', (tester) async {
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
      for (final entry in {
        'login': '/login',
        'home': '/',
        'journal': '/journal',
        'notifications': '/notifications',
        'profile': '/profile',
      }.entries) {
        final f = PreviewFixture();
        await pumpActualApp(tester, f, entry.value, mode: mode);
        expect(tester.takeException(), isNull, reason: '${entry.key}-$mode');
        await savePreview(
          tester,
          '${entry.key}-$mode',
          folder: 'reference-update',
        );
        await tester.pumpWidget(const SizedBox.shrink());
        f.dispose();
      }
    }
  });
}
