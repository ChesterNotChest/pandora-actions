import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/theme/cheerful_theme.dart';
import 'package:pandora_actions/core/ui/paper_button.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_compact_action_button.dart';

Finder surface(Key key) => find.descendant(
  of: find.byKey(key),
  matching: find.byType(AnimatedContainer),
);

BoxDecoration decoration(WidgetTester tester, Key key) =>
    tester.widget<AnimatedContainer>(surface(key)).decoration! as BoxDecoration;

Future<void> pumpButtons(
  WidgetTester tester,
  ThemeData theme,
  Widget child,
) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: theme,
      home: Scaffold(body: Center(child: child)),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('卡通主题自动覆盖共享及全部原生文字按钮并保留图标按钮', (tester) async {
    for (final brightness in Brightness.values) {
      final theme = CheerfulTheme.of(brightness);
      final colors = theme.extension<AppColors>()!;
      final classic = brightness == Brightness.dark
          ? AppTheme.dark()
          : AppTheme.fieldLight();
      expect(theme.iconButtonTheme, classic.iconButtonTheme);
      int taps = 0;
      await pumpButtons(
        tester,
        theme,
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PaperButton(
              key: const ValueKey('paper'),
              label: '提交任务',
              onPressed: () => taps++,
            ),
            FilledButton(
              key: const ValueKey('filled'),
              onPressed: () => taps++,
              child: const Text('确认客户'),
            ),
            ElevatedButton(
              key: const ValueKey('elevated'),
              onPressed: () => taps++,
              child: const Text('保存资料'),
            ),
            OutlinedButton.icon(
              key: const ValueKey('outlined'),
              onPressed: () => taps++,
              icon: const Icon(Icons.edit),
              label: const Text('编辑客户'),
            ),
            TextButton(
              key: const ValueKey('text'),
              onPressed: () => taps++,
              child: const Text('加载更多'),
            ),
            JournalCompactActionButton(
              key: const ValueKey('journal'),
              label: '保存日志',
              onPressed: () => taps++,
            ),
            IconButton(
              key: const ValueKey('icon'),
              onPressed: () => taps++,
              icon: const Icon(Icons.close),
            ),
          ],
        ),
      );
      for (final name in [
        'paper',
        'filled',
        'elevated',
        'outlined',
        'text',
        'journal',
      ]) {
        final key = ValueKey(name);
        final face = decoration(tester, key);
        expect(face.borderRadius, BorderRadius.circular(12), reason: name);
        expect(face.border!.top.width, 1.5, reason: name);
        expect(face.boxShadow!.single.offset, const Offset(0, 3), reason: name);
        expect(face.boxShadow!.single.blurRadius, 0, reason: name);
        expect(
          face.color,
          ['outlined', 'text', 'journal'].contains(name)
              ? colors.sky
              : colors.butter,
          reason: name,
        );
        expect(
          tester.getSize(find.byKey(key)).height,
          greaterThanOrEqualTo(48),
        );
        expect(tester.getSize(surface(key)).height, inInclusiveRange(40, 44));
        await tester.tap(find.byKey(key));
        await tester.pumpAndSettle();
      }
      expect(taps, 6);
      expect(surface(const ValueKey('icon')), findsNothing);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('弹窗原生按钮保留按压焦点禁用及既有危险底色', (tester) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final theme = CheerfulTheme.of(Brightness.light);
    final colors = theme.extension<AppColors>()!;
    int taps = 0;
    await pumpButtons(
      tester,
      theme,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => showDialog<void>(
            context: context,
            builder: (_) => AlertDialog(
              title: const Text('确认操作'),
              actions: [
                TextButton(
                  key: const ValueKey('disabled'),
                  onPressed: null,
                  child: const Text('不可提交'),
                ),
                TextButton(
                  key: const ValueKey('dialog'),
                  focusNode: focus,
                  style: TextButton.styleFrom(
                    backgroundColor: colors.danger,
                    foregroundColor: colors.paper,
                  ),
                  onPressed: () => taps++,
                  child: const Text('确认删除'),
                ),
              ],
            ),
          ),
          child: const Text('打开弹窗'),
        ),
      ),
    );
    await tester.tap(find.text('打开弹窗'));
    await tester.pumpAndSettle();
    const key = ValueKey('dialog');
    expect(decoration(tester, key).color, colors.danger);
    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(key)),
    );
    await tester.pump(const Duration(milliseconds: 120));
    expect(decoration(tester, key).boxShadow, isEmpty);
    expect(
      tester.widget<AnimatedContainer>(surface(key)).transform!.storage[13],
      3,
    );
    await gesture.cancel();
    await tester.pumpAndSettle();
    expect(taps, 0);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    focus.requestFocus();
    await tester.pumpAndSettle();
    expect(decoration(tester, key).border!.top.width, AppStroke.strong);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(taps, 1);
    await tester.tap(find.byKey(const ValueKey('disabled')));
    await tester.pumpAndSettle();
    expect(taps, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('办公管理主题默认按钮保持旧外观且显式卡通仍生效', (tester) async {
    for (final theme in [
      AppTheme.fieldLight(),
      AppTheme.dark(),
      AppTheme.light(),
    ]) {
      await pumpButtons(
        tester,
        theme,
        Column(
          children: [
            PaperButton(
              key: const ValueKey('old'),
              label: '普通按钮',
              onPressed: () {},
            ),
            PaperButton(
              key: const ValueKey('explicit'),
              label: '详情按钮',
              cartoon: true,
              onPressed: () {},
            ),
            TextButton(onPressed: () {}, child: const Text('原生按钮')),
          ],
        ),
      );
      expect(decoration(tester, const ValueKey('old')).boxShadow, isNull);
      expect(
        decoration(tester, const ValueKey('explicit')).boxShadow,
        isNotEmpty,
      );
      expect(theme.textButtonTheme.style!.backgroundBuilder, isNull);
    }
  });
}
