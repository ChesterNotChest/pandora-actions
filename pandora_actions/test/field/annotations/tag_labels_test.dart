import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/field/features/annotations/annotation_repository.dart';
import 'package:pandora_actions/field/features/annotations/tag_labels.dart';

void main() {
  Widget host(Widget child) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.fieldLight(),
    home: Scaffold(body: Center(child: child)),
  );

  testWidgets('默认标签保持原字号、内边距和间距', (tester) async {
    await tester.pumpWidget(
      host(const TagLabels(tags: [TagLabel(1, '产品', '#73A985')])),
    );

    final wrap = tester.widget<Wrap>(find.byType(Wrap));
    expect(wrap.spacing, 8);
    expect(wrap.runSpacing, 6);
    final text = tester.widget<Text>(find.byType(Text));
    expect(text.style, isNull, reason: '默认标签继续继承页面文字样式，不全局缩小');
    final chip = tester.widget<Container>(find.byType(Container));
    expect(
      chip.padding,
      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    );
    expect(
      (chip.decoration! as BoxDecoration).borderRadius,
      AppRadius.chipBorder,
    );
    expect(tester.widget<Icon>(find.byType(Icon)).size, 10);
    expect(
      tester.getSize(find.byType(TagLabels)).height,
      greaterThan(24),
      reason: '非任务列表的既有标签占位不变',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('父级标签底色上按实际12%合成胶囊色取可读文字，圆点保留原色', (tester) async {
    const Color parentFill = Color(0xFF5D4037);
    const String tagHex = '#F0AD3F';
    await tester.pumpWidget(
      host(
        const ColoredBox(
          color: parentFill,
          child: TagLabels(
            tags: <TagLabel>[TagLabel(2, '验收', tagHex)],
            background: parentFill,
          ),
        ),
      ),
    );

    final Color rawPill = Color(
      0xFF000000 | int.parse(tagHex.substring(1), radix: 16),
    );
    final Color actualPill = Color.alphaBlend(
      rawPill.withValues(alpha: .12),
      parentFill,
    );
    final Text text = tester.widget<Text>(find.byType(Text));
    final Color? textColor = text.style?.color;
    expect(textColor, isNotNull);
    expect(
      _contrast(textColor!, actualPill),
      greaterThanOrEqualTo(4.5),
      reason: '文字应对实际 alphaBlend 后的胶囊底色可读',
    );
    expect(
      tester.widget<Icon>(find.byType(Icon)).color,
      rawPill,
      reason: '装饰圆点继续保留标签原色',
    );
    expect(
      (tester.widget<Container>(find.byType(Container)).decoration!
              as BoxDecoration)
          .color,
      rawPill.withValues(alpha: .12),
      reason: '标签原色与 12% 不透明度不因对比度适配而改变',
    );
  });
}

double _contrast(Color a, Color b) {
  final double x = a.computeLuminance();
  final double y = b.computeLuminance();
  return ((x > y ? x : y) + .05) / ((x < y ? x : y) + .05);
}
