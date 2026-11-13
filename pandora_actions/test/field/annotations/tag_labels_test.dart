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
}
