import 'package:flutter/foundation.dart';

/// 报告字段原文中的一个阅读块。
///
/// 只做「按原文切分」，不新增语义小节、不改写文字、不生成摘要内容。
sealed class AiTextBlock {
  const AiTextBlock();

  /// 该块的原始文本（不截断）。
  String get text;
}

/// 一个以 `- ` 开头的要点行。
@immutable
class AiBulletItem extends AiTextBlock {
  const AiBulletItem({required this.ordinal, required this.text});

  /// 在原文要点中的序号（从 1 起）。只表示原顺序，不改动文本内容。
  final int ordinal;

  /// `- ` 之后的完整文本 —— 未截断、未改写。
  @override
  final String text;

  @override
  bool operator ==(Object other) =>
      other is AiBulletItem && other.ordinal == ordinal && other.text == text;

  @override
  int get hashCode => Object.hash(ordinal, text);

  @override
  String toString() => 'AiBulletItem($ordinal, $text)';
}

/// 一段普通段落（含原文中的换行）。
@immutable
class AiParagraph extends AiTextBlock {
  const AiParagraph(this.text);

  @override
  final String text;

  @override
  bool operator ==(Object other) => other is AiParagraph && other.text == text;

  @override
  int get hashCode => text.hashCode;

  @override
  String toString() => 'AiParagraph($text)';
}

/// 报告字段原文的解析结果。
///
/// [raw] 始终是后端返回的**原文**，页面呈现全文时直接用它，不重组、不润色。
@immutable
class AiReportBlocks {
  const AiReportBlocks({
    required this.raw,
    required this.blocks,
    required this.summary,
  });

  /// 原文（换行统一为 `\n`）。
  final String raw;

  /// 按原顺序切分出的块。
  final List<AiTextBlock> blocks;

  /// 摘要：原文**首个要点**的完整文本（去掉 `- ` 标记本身）。
  ///
  /// 没有要点时取首个段落全文；原文为空或仅空白时为 `null`。
  /// 这里绝不截断、绝不以省略号裁切、绝不另行生成摘要。
  final String? summary;

  bool get isEmpty => blocks.isEmpty;

  /// 是否存在可识别的条目结构（`- ` 开头的行）。
  bool get hasItems => blocks.any((AiTextBlock block) => block is AiBulletItem);

  /// 全部要点，保持原顺序。
  List<AiBulletItem> get items =>
      blocks.whereType<AiBulletItem>().toList(growable: false);

  static const AiReportBlocks empty = AiReportBlocks(
    raw: '',
    blocks: <AiTextBlock>[],
    summary: null,
  );
}

/// 把报告字段原文切分为条目与段落，并取出摘要。
///
/// 规则（`frontend--field-ai` Requirement「全文采用统一且可完整阅读的层级」/
/// 「预览与排版不编造分析内容」）：
///
/// * 每个以 `- ` 开头的行是一个条目，序号与顺序保持内容原顺序；
/// * 其余非空行按原顺序保留为段落，不生成新的语义小节；
/// * 摘要取首个条目的完整文本（无条目时取首个段落全文），不截断、不省略。
AiReportBlocks parseAiReportText(String? raw) {
  if (raw == null) return AiReportBlocks.empty;

  final String normalized = raw.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  if (normalized.trim().isEmpty) return AiReportBlocks.empty;

  final List<AiTextBlock> blocks = <AiTextBlock>[];
  final List<String> paragraphLines = <String>[];
  int ordinal = 0;

  void flushParagraph() {
    if (paragraphLines.isEmpty) return;
    blocks.add(AiParagraph(paragraphLines.join('\n')));
    paragraphLines.clear();
  }

  for (final String line in normalized.split('\n')) {
    if (line.startsWith('- ')) {
      flushParagraph();
      ordinal++;
      blocks.add(AiBulletItem(ordinal: ordinal, text: line.substring(2)));
    } else if (line.trim().isEmpty) {
      flushParagraph();
    } else {
      paragraphLines.add(line);
    }
  }
  flushParagraph();

  String? summary;
  if (blocks.isNotEmpty) {
    final Iterable<AiBulletItem> items = blocks.whereType<AiBulletItem>();
    if (items.isNotEmpty) {
      summary = items.first.text;
    } else {
      summary = blocks.first.text;
    }
  }

  return AiReportBlocks(
    raw: normalized,
    blocks: List<AiTextBlock>.unmodifiable(blocks),
    summary: summary,
  );
}
