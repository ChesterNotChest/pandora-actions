import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/annotations/tag_colors.dart';

void main() {
  test('空标签集生成有效且非固定的颜色', () {
    final colors = [
      for (var i = 0; i < 12; i++) TagColors.suggest([], random: Random(i)),
    ];
    expect(colors.every((c) => TagColors.parse(c) != null), isTrue);
    expect(colors.toSet().length, greaterThan(1));
  });
  test('精确已有颜色被排除，邻近色让位于更易区分的颜色', () {
    expect(
      TagColors.mostDistinct(['#112233'], ['#112233', '#112234', '#FF0000']),
      '#FF0000',
    );
    expect(TagColors.distance('#112233', '#112234'), lessThan(1));
  });
  test('颜色密集时最大化与现有颜色的最小距离', () {
    expect(
      TagColors.mostDistinct(
        ['#000000', '#FFFFFF'],
        ['#010101', '#777777', '#FEFEFE'],
      ),
      '#777777',
    );
  });
  test('候选全部被占用时不返回相同 HEX，忽略非法历史颜色', () {
    final chosen = TagColors.mostDistinct(['#abcdef', 'invalid'], ['#ABCDEF']);
    expect(TagColors.parse(chosen), isNotNull);
    expect(chosen, isNot('#ABCDEF'));
  });
  test('随机建议对小规模既有色保持明显距离且可重复测试', () {
    const existing = ['#D98B83', '#E5A76F', '#65A69B', '#7299C4'];
    final chosen = TagColors.suggest(existing, random: Random(42));
    expect(chosen, TagColors.suggest(existing, random: Random(42)));
    expect(existing.every((c) => TagColors.distance(c, chosen) > 20), isTrue);
  });
}
