import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_button.dart';
import 'package:pandora_actions/core/ui/paper_date_field.dart';
import 'package:pandora_actions/core/ui/paper_density.dart';
import 'package:pandora_actions/core/ui/paper_fields.dart';
import 'package:pandora_actions/core/ui/paper_icon.dart';
import 'package:pandora_actions/core/ui/paper_icon_button.dart';

void main() {
  testWidgets('紧凑输入框的搜索图标不撑高，默认模式保持原尺寸', (tester) async {
    Future<double> height({required bool dense, required double scale}) async {
      Widget field = const PaperTextField(
        key: Key('search'),
        label: '任务名称或编号',
        prefixIcon: Icon(Icons.search),
      );
      if (dense) {
        field = PaperDensityScope(density: const PaperDensity(), child: field);
      }
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(scale)),
            child: Scaffold(
              body: Align(alignment: Alignment.topLeft, child: field),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('任务名称或编号'), findsOneWidget);
      expect(tester.takeException(), isNull);
      return tester.getSize(find.byKey(const Key('search'))).height;
    }

    expect(await height(dense: true, scale: 1), lessThanOrEqualTo(28));
    expect(await height(dense: false, scale: 1), greaterThanOrEqualTo(48));
    expect(await height(dense: true, scale: 2), greaterThan(28));
  });

  testWidgets('密度只改变字段密度，不移除标签、辅助文案和语义', (tester) async {
    final semantics = tester.ensureSemantics();
    Future<void> pump(bool dense) async {
      Widget form = const Scaffold(
        body: Column(
          children: [
            PaperTextField(label: '邮箱', helperText: '用于联系'),
            PaperTextField(semanticLabel: '外置姓名', errorText: '姓名必填'),
          ],
        ),
      );
      if (dense) {
        form = PaperDensityScope(density: const PaperDensity(), child: form);
      }
      await tester.pumpWidget(MaterialApp(theme: AppTheme.light(), home: form));
      await tester.pumpAndSettle();
    }

    for (final dense in [false, true]) {
      await pump(dense);
      final fields = tester
          .widgetList<InputDecorator>(find.byType(InputDecorator))
          .toList();
      expect(fields.first.decoration.isDense, dense);
      expect(fields.first.decoration.labelText, '邮箱');
      expect(fields.first.decoration.helperText, '用于联系');
      expect(fields.last.decoration.errorText, '姓名必填');
      expect(find.text('邮箱'), findsOneWidget);
      expect(find.text('用于联系'), findsOneWidget);
      expect(find.text('姓名必填'), findsOneWidget);
      expect(find.bySemanticsLabel('外置姓名'), findsWidgets);
    }
    semantics.dispose();
  });

  testWidgets('管理端紧凑控件保留点击区域和输入标签', (tester) async {
    var pressed = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: PaperDensityScope(
          density: const PaperDensity(),
          child: Scaffold(
            body: Column(
              children: [
                PaperButton(
                  key: const Key('button'),
                  height: 40,
                  label: '保存',
                  onPressed: () => pressed++,
                ),
                PaperIconButton(
                  key: const Key('icon'),
                  glyph: PaperGlyph.refreshHint,
                  semanticLabel: '刷新',
                  onPressed: () => pressed++,
                ),
                const PaperTextField(label: '姓名', errorText: '姓名不能为空'),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final button = find.byKey(const Key('button'));
    final surface = find.descendant(
      of: button,
      matching: find.byType(AnimatedContainer),
    );
    expect(tester.getSize(surface).height, 28);
    expect(tester.getSize(button).height, greaterThanOrEqualTo(44));
    final icon = find.byKey(const Key('icon'));
    expect(tester.getSize(icon).height, greaterThanOrEqualTo(44));
    final visualIcon = find.descendant(
      of: icon,
      matching: find.byType(Container),
    );
    expect(tester.getSize(visualIcon.first).height, 28);
    expect(find.text('姓名'), findsOneWidget);
    expect(find.text('姓名不能为空'), findsOneWidget);
    await tester.tap(button);
    await tester.tap(find.byKey(const Key('icon')));
    expect(pressed, 2);
  });
  testWidgets('默认尺寸不变，放大文字可自然增高', (tester) async {
    Future<void> pump({required bool dense, required double scale}) async {
      Widget button = const PaperButton(key: Key('button'), label: '保存设置');
      if (dense) {
        button = PaperDensityScope(
          density: const PaperDensity(),
          child: button,
        );
      }
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(scale)),
            child: Scaffold(
              body: Align(alignment: Alignment.topLeft, child: button),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await pump(dense: false, scale: 1);
    expect(tester.getSize(find.byKey(const Key('button'))).height, 48);
    await pump(dense: true, scale: 2);
    final surface = find.descendant(
      of: find.byKey(const Key('button')),
      matching: find.byType(AnimatedContainer),
    );
    expect(tester.getSize(surface).height, greaterThan(28));
    expect(tester.takeException(), isNull);
  });

  testWidgets('紧凑输入框保留标签并在放大文字时自然增长', (tester) async {
    Future<void> pump(double scale) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(scale)),
            child: const PaperDensityScope(
              density: PaperDensity(),
              child: Scaffold(
                body: Align(
                  alignment: Alignment.topLeft,
                  child: SizedBox(
                    width: 280,
                    child: PaperTextField(label: '邮箱'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await pump(1);
    expect(tester.getSize(find.byType(TextFormField)).height, 28);
    expect(find.text('邮箱'), findsOneWidget);
    await pump(2);
    expect(tester.getSize(find.byType(TextFormField)).height, greaterThan(28));
    expect(find.text('邮箱'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('紧凑日期与选择控件正常字号高度为28', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: PaperDensityScope(
          density: const PaperDensity(),
          child: Scaffold(
            body: Column(
              children: [
                PaperDateField(
                  date: DateTime(2026, 1, 1),
                  label: '日期',
                  onChanged: (_) {},
                ),
                PaperDropdownField<String>(
                  label: '类型',
                  value: 'a',
                  items: const [PaperDropdownItem(value: 'a', label: '甲')],
                  onChanged: (_) {},
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final date = find.descendant(
      of: find.byType(PaperDateField),
      matching: find.byType(TextFormField),
    );
    final select = find.descendant(
      of: find.byType(PaperDropdownField<String>),
      matching: find.byType(DropdownButtonFormField<String>),
    );
    expect(tester.getSize(date).height, 28);
    expect(tester.getSize(select).height, 28);
    expect(find.text('日期'), findsOneWidget);
    expect(find.text('类型'), findsOneWidget);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    expect(tester.getSize(date).height, greaterThan(28));
    expect(tester.getSize(select).height, greaterThan(28));
    expect(find.text('日期'), findsOneWidget);
    expect(find.text('类型'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('紧凑图标按钮在大字下保留完整文字并增大', (tester) async {
    Future<void> pump(double scale) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(scale)),
            child: PaperDensityScope(
              density: const PaperDensity(),
              child: Scaffold(
                body: Align(
                  alignment: Alignment.topLeft,
                  child: PaperIconButton(
                    glyph: PaperGlyph.refreshHint,
                    label: '刷新',
                    semanticLabel: '刷新数据',
                    onPressed: () {},
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await pump(1);
    final button = find.byType(PaperIconButton);
    final visual = find
        .descendant(of: button, matching: find.byType(Container))
        .first;
    expect(tester.getSize(visual), const Size(28, 28));
    expect(tester.getSize(button).height, greaterThanOrEqualTo(44));
    await pump(2);
    final label = find.text('刷新');
    final labelRect = tester.getRect(label);
    final visualRect = tester.getRect(visual);
    expect(visualRect.width, greaterThan(28));
    expect(visualRect.height, greaterThan(28));
    expect(visualRect.contains(labelRect.topLeft), isTrue);
    expect(
      visualRect.contains(labelRect.bottomRight - const Offset(0.01, 0.01)),
      isTrue,
    );
    expect(MediaQuery.textScalerOf(tester.element(label)).scale(1), 2);
    expect(tester.takeException(), isNull);
  });
}
