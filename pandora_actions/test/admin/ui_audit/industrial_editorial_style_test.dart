import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:pandora_actions/core/ui/editorial_icon.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_density.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

double contrast(Color foreground, Color background) {
  final a = Color.alphaBlend(foreground, background).computeLuminance();
  final b = background.computeLuminance();
  return (math.max(a, b) + .05) / (math.min(a, b) + .05);
}

ThemeData adminTheme(Brightness b) => b == Brightness.light
    ? AppTheme.of(b, palette: AppColors.adminLight)
    : AppTheme.dark(admin: true);

Widget host(Widget child, {Brightness brightness = Brightness.light}) =>
    PaperDensityScope(
      density: const PaperDensity(),
      child: MaterialApp(
        theme: adminTheme(brightness),
        home: Scaffold(body: Center(child: child)),
      ),
    );

void main() {
  testWidgets('同一操作跨页面出现 · 多个页面并排检查', (tester) async {
    final c = AppColors.adminLight;
    await tester.pumpWidget(
      host(
        Row(
          children: [
            for (final name in ['人员管理', '组织架构'])
              Expanded(
                child: PaperCard(
                  outerBorder: true,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(name),
                      Divider(color: c.hairline),
                      PaperButton(
                        label: '刷新',
                        onPressed: () {},
                        icon: PaperGlyph.refreshHint,
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
    final frames = find.byType(PaperCard);
    expect(tester.getSize(frames.first), tester.getSize(frames.last));
    final actions = find.byType(PaperButton);
    expect(tester.getSize(actions.first), tester.getSize(actions.last));
    for (final frame in [frames.first, frames.last]) {
      final card = tester.widget<AnimatedContainer>(
        find
            .descendant(of: frame, matching: find.byType(AnimatedContainer))
            .first,
      );
      final surface = card.decoration! as BoxDecoration;
      expect(surface.borderRadius, BorderRadius.zero);
      expect(surface.border!.top.color, c.hairline);
      final top = (card.foregroundDecoration! as BoxDecoration).border!.top;
      expect(top.width, greaterThan(surface.border!.top.width));
      expect(
        contrast(top.color, c.surface),
        greaterThan(contrast(c.hairline, c.surface)),
      );
      expect(
        tester
            .widget<Divider>(
              find.descendant(of: frame, matching: find.byType(Divider)),
            )
            .color,
        c.hairline,
      );
    }
  });
  testWidgets('系统切换深色', (tester) async {
    final dispatcher = tester.platformDispatcher;
    dispatcher.platformBrightnessTestValue = Brightness.light;
    addTearDown(dispatcher.clearPlatformBrightnessTestValue);
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: adminTheme(Brightness.light),
        darkTheme: adminTheme(Brightness.dark),
        home: Scaffold(
          body: SingleChildScrollView(
            controller: scroll,
            child: const Column(
              children: [
                SizedBox(height: 240),
                PaperCard(outerBorder: true, child: TextField()),
                SizedBox(height: 900),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.enterText(find.byType(TextField), '保留草稿');
    await tester.pumpAndSettle();
    scroll.jumpTo(140);
    await tester.pumpAndSettle();
    dispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    expect(
      AppTheme.colors(tester.element(find.byType(TextField))),
      AppColors.dark.copyWith(isAdmin: true),
    );
    expect(find.text('保留草稿'), findsOneWidget);
    expect(scroll.offset, 140);
  });

  test('管理端浅色外观 · 页面整体观感与重点与普通信息并存', () {
    final c = AppColors.adminLight;
    expect(
      [c.paper, c.surface, c.ink],
      [const Color(0xfff4f4f4), Colors.white, const Color(0xff111111)],
    );
    expect(
      contrast(c.hairline, c.surface),
      lessThan(contrast(c.ink, c.surface)),
    );
    for (final bg in [
      c.surface,
      c.paper,
      c.sky,
      c.mint,
      c.coral,
      c.lilac,
      c.butter,
    ]) {
      for (final ink in [c.ink, c.inkMuted]) {
        expect(
          contrast(ink, bg),
          greaterThanOrEqualTo(4.5),
          reason: '$ink / $bg',
        );
      }
      for (final icon in [
        c.focus,
        c.coralAccent,
        c.blueIcon,
        c.greenIcon,
        c.ochreIcon,
        c.redIcon,
        c.violetIcon,
      ]) {
        expect(
          contrast(icon, bg),
          greaterThanOrEqualTo(3),
          reason: '$icon / $bg',
        );
      }
    }
    expect(contrast(c.surface, c.danger), greaterThanOrEqualTo(4.5));
    final dark = adminTheme(Brightness.dark).extension<AppColors>()!;
    expect(dark, AppColors.dark.copyWith(isAdmin: true));
  });
  testWidgets('管理端明暗轮廓一致', (tester) async {
    for (final brightness in Brightness.values) {
      await tester.pumpWidget(
        host(
          PaperCard(
            outerBorder: true,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const TextField(),
                TaskStatusChip(status: TaskStatus.values.first),
                FilledButton(onPressed: () {}, child: const Text('确定')),
              ],
            ),
          ),
          brightness: brightness,
        ),
      );
      await tester.pumpAndSettle();
      final theme = Theme.of(tester.element(find.byType(TextField)));
      final frame = tester.widget<AnimatedContainer>(
        find
            .descendant(
              of: find.byType(PaperCard),
              matching: find.byType(AnimatedContainer),
            )
            .first,
      );
      expect(
        (frame.decoration! as BoxDecoration).borderRadius,
        BorderRadius.zero,
      );
      expect(
        theme.inputDecorationTheme.enabledBorder,
        isA<UnderlineInputBorder>(),
      );
      final tag = tester.widget<Container>(
        find.descendant(
          of: find.byType(TaskStatusChip),
          matching: find.byType(Container),
        ),
      );
      expect(
        (tag.decoration! as BoxDecoration).borderRadius,
        BorderRadius.zero,
      );
      for (final style in [
        theme.filledButtonTheme.style,
        theme.elevatedButtonTheme.style,
        theme.outlinedButtonTheme.style,
        theme.textButtonTheme.style,
      ]) {
        final shape = style!.shape!.resolve({})! as RoundedRectangleBorder;
        expect(shape.borderRadius, BorderRadius.zero);
      }
    }
  });
  testWidgets('普通主题与显式详情按钮边界保持 · 文字动作按钮按端使用统一轮廓', (tester) async {
    for (final b in Brightness.values) {
      await tester.pumpWidget(
        host(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final variant in PaperButtonVariant.values)
                PaperButton(
                  label: variant.name,
                  onPressed: () {},
                  variant: variant,
                ),
            ],
          ),
          brightness: b,
        ),
      );
      await tester.pumpAndSettle();
      for (final variant in PaperButtonVariant.values) {
        final control = find.widgetWithText(PaperButton, variant.name);
        final surface = find.descendant(
          of: control,
          matching: find.byType(AnimatedContainer),
        );
        expect(tester.getSize(surface).height, 28);
        expect(tester.getSize(control).height, 44);
        final box =
            tester.widget<AnimatedContainer>(surface).decoration!
                as BoxDecoration;
        expect(box.borderRadius, BorderRadius.zero);
        expect(box.boxShadow, isNull);
      }
    }
  });
  testWidgets('导航图标并排展示 · 手绘图标位于列表中', (tester) async {
    for (final b in Brightness.values) {
      await tester.pumpWidget(
        host(
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final size in [44.0, 48.0])
                PaperIconButton(
                  glyph: PaperGlyph.edit,
                  semanticLabel: '编辑',
                  hitSize: size,
                  onPressed: () {},
                ),
            ],
          ),
          brightness: b,
        ),
      );
      await tester.pumpAndSettle();
      final controls = find.byType(PaperIconButton);
      expect(tester.getSize(controls.first), const Size.square(44));
      expect(tester.getSize(controls.last), const Size.square(48));
      expect(
        tester.getSize(
          find
              .descendant(of: controls.first, matching: find.byType(Container))
              .first,
        ),
        const Size.square(28),
      );
      expect(
        find.byWidgetPredicate(
          (w) => w is EditorialIcon && w.glyph == EditorialGlyph.edit,
        ),
        b == Brightness.light ? findsNWidgets(2) : findsNothing,
      );
      expect(
        find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is PaperIconPainter,
        ),
        b == Brightness.dark ? findsNWidgets(2) : findsNothing,
      );
    }
  });
  testWidgets('管理端键盘操作 · 按下焦点与提交状态保持真实交互', (tester) async {
    final done = Completer<void>();
    int calls = 0;
    final focus = FocusNode();
    addTearDown(focus.dispose);
    await tester.pumpWidget(
      host(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PaperButton(
              label: '确认',
              focusNode: focus,
              onPressed: () {
                calls++;
                return done.future;
              },
            ),
            const PaperButton(label: '禁用', onPressed: null),
          ],
        ),
      ),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(focus.hasFocus, isTrue);
    expect(
      find.descendant(
        of: find.byType(PaperButton).first,
        matching: find.byWidgetPredicate(
          (w) =>
              w is DecoratedBox && w.position == DecorationPosition.foreground,
        ),
      ),
      findsWidgets,
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.tap(find.byType(PaperButton).first);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.tap(find.text('禁用'));
    expect(calls, 1);
    done.complete();
    await tester.pumpAndSettle();
    expect(find.text('确认'), findsOneWidget);
  });
  testWidgets('两主题显示同一任务 · 颜色不被推断成业务规则', (tester) async {
    for (final b in Brightness.values) {
      await tester.pumpWidget(
        host(
          Column(
            children: [
              for (final status in TaskStatus.values)
                TaskStatusChip(status: status),
            ],
          ),
          brightness: b,
        ),
      );
      final c = adminTheme(b).extension<AppColors>()!;
      for (final status in TaskStatus.values) {
        expect(find.text(status.label), findsOneWidget);
        expect(
          contrast(
            c.taskInk(status),
            Color.alphaBlend(c.taskTint(status), c.surface),
          ),
          greaterThanOrEqualTo(4.5),
        );
      }
    }
  });
  testWidgets('输入失败 · 管理端呈现业务表格', (tester) async {
    await tester.pumpWidget(
      host(const PaperTextField(label: '客户名称', errorText: '请填写客户名称')),
    );
    expect(find.text('请填写客户名称'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('请填写客户名称')).dy,
      greaterThan(tester.getTopLeft(find.byType(EditableText)).dy),
    );
  });
  test('复用参考图风格不打包样例图', () {
    expect(
      File('pubspec.yaml').readAsStringSync(),
      isNot(contains('reference-assets')),
    );
    expect(
      Directory('assets')
          .listSync(recursive: true)
          .where((file) => file.path.contains('admin-ui-redesign-v2')),
      isEmpty,
    );
  });
}
