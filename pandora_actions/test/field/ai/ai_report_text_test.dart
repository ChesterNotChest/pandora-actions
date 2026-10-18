import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/ai/ai_report_text.dart';

/// 报告字段原文的切分与摘要规则 —— `frontend--field-ai` Requirement
/// 「全文采用统一且可完整阅读的层级」与「预览与排版不编造分析内容」。
void main() {
  group('条目切分', () {
    test('每个 "- " 行是一个条目，序号与顺序保持内容原顺序', () {
      final AiReportBlocks blocks = parseAiReportText('- 甲\n- 乙\n- 丙');

      expect(
        blocks.items.map((AiBulletItem item) => item.ordinal).toList(),
        <int>[1, 2, 3],
      );
      expect(
        blocks.items.map((AiBulletItem item) => item.text).toList(),
        <String>['甲', '乙', '丙'],
      );
      expect(blocks.hasItems, isTrue);
    });

    test('条目文本就是 "- " 之后的完整内容，未被改写', () {
      const String line = '- 完成率分子为已关闭任务，分母为进行中与已关闭';
      final AiReportBlocks blocks = parseAiReportText(line);

      expect(blocks.items.single.text, '完成率分子为已关闭任务，分母为进行中与已关闭');
      expect(blocks.raw, line);
    });

    test('非 "- " 开头的内容按原顺序保留为段落，不伪造条目结构', () {
      final AiReportBlocks blocks = parseAiReportText('第一段落\n第二行\n\n第二段落');

      expect(blocks.hasItems, isFalse);
      expect(blocks.blocks, <AiTextBlock>[
        const AiParagraph('第一段落\n第二行'),
        const AiParagraph('第二段落'),
      ]);
      expect(blocks.raw, '第一段落\n第二行\n\n第二段落');
    });

    test('条目与段落混合时保持内容原顺序', () {
      final AiReportBlocks blocks = parseAiReportText('引言\n- 要点一\n- 要点二\n小结');

      expect(blocks.blocks.length, 4);
      expect(blocks.blocks[0], const AiParagraph('引言'));
      expect((blocks.blocks[1] as AiBulletItem).text, '要点一');
      expect((blocks.blocks[2] as AiBulletItem).ordinal, 2);
      expect(blocks.blocks[3], const AiParagraph('小结'));
    });

    test('CRLF 与单独的 CR 都归一化为换行，条目仍被识别', () {
      final AiReportBlocks blocks = parseAiReportText('- 甲\r\n- 乙\r- 丙');

      expect(
        blocks.items.map((AiBulletItem item) => item.text).toList(),
        <String>['甲', '乙', '丙'],
      );
    });
  });

  group('摘要', () {
    test('摘要为首个要点的完整文本，不截断、不加省略号', () {
      final String long = '甲' * 80;
      final AiReportBlocks blocks = parseAiReportText('- $long\n- 乙');

      expect(blocks.summary, long);
      expect(blocks.summary!.length, 80);
      expect(blocks.summary, isNot(contains('…')));
      expect(blocks.summary, isNot(contains('...')));
    });

    test('只有一条要点时摘要即该条完整文本，展开后可读其余要点', () {
      final AiReportBlocks blocks = parseAiReportText('- 唯一要点');

      expect(blocks.summary, '唯一要点');
      expect(blocks.items.length, 1);
    });

    test('首段是段落、随后才是要点时，摘要取原文首个要点', () {
      final AiReportBlocks blocks = parseAiReportText('引言\n- 真正的首个要点');

      expect(blocks.summary, '真正的首个要点');
    });

    test('没有要点时摘要取首个段落的完整文本（不截断）', () {
      const String paragraph = '这是一段没有条目结构的普通文本，长度超过一行也不会被裁切。';
      final AiReportBlocks blocks = parseAiReportText(paragraph);

      expect(blocks.summary, paragraph);
      expect(blocks.items, isEmpty);
    });

    test('空值与纯空白如实返回空结果，不生成默认内容', () {
      expect(parseAiReportText(null).summary, isNull);
      expect(parseAiReportText(null).blocks, isEmpty);
      expect(parseAiReportText('').summary, isNull);
      expect(parseAiReportText('   ').isEmpty, isTrue);
      expect(parseAiReportText('\n\n').isEmpty, isTrue);
    });
  });
}
