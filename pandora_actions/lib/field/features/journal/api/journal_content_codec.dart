import 'dart:convert';

import 'package:pandora_actions/core/ui/task_status.dart';

import '../domain/journal_draft.dart';
import '../domain/journal_task_ref.dart';

/// 把页面上的“当天工作 + 后续计划 + 手动引用任务”编码为后端唯一
/// `content` 字段的可逆 Markdown 纯文本。
///
/// 现有后端没有日志任务关系表，也不允许为日志新增字段；“原文中手动引用
/// 任务”是产品规格明确保留的能力。因此引用以**用户正文的一部分**保存，
/// 元数据放在末尾，管理员/其他读者先看到正常正文：
///
/// ```markdown
/// ## 当天工作
/// 完成了接口联调
///
/// ## 后续计划
/// 明天补测试
///
/// ## 引用任务
/// - 整理需求（任务 #12）
///
/// <!-- pandora-journal:v1 worked=8 plan=5 refs=BASE64URL_JSON -->
/// ```
///
/// 尾部元数据携带两段原文的 UTF-16 长度和引用数组。解码只按长度切片，
/// 因此正文里出现任何 Markdown 标题、分隔线、甚至同样的标记字样都不会
/// 破坏 roundtrip。没有该尾部的既有普通原文按“整篇 = 当天工作”兼容读取。
class JournalContentCodec {
  const JournalContentCodec._();

  static const String marker = '<!-- pandora-journal:v1';
  static const String workedHeading = '## 当天工作\n';
  static const String betweenSections = '\n\n## 后续计划\n';
  static const String referencesHeading = '\n\n## 引用任务\n';
  static const String footerPrefix = '\n\n$marker ';

  static String encode(JournalDraft draft) {
    final String refs = draft.references.isEmpty
        ? ''
        : base64Url
              .encode(
                utf8.encode(
                  jsonEncode(<Map<String, Object?>>[
                    for (final JournalTaskRef ref in draft.references)
                      <String, Object?>{
                        'taskId': ref.taskId,
                        'title': ref.title,
                        if (ref.status != null) 'status': ref.status!.name,
                        if (ref.unknownStatusLabel != null)
                          'unknownStatusLabel': ref.unknownStatusLabel,
                      },
                  ]),
                ),
              )
              .replaceAll('=', '');
    final StringBuffer buffer = StringBuffer()
      ..write(workedHeading)
      ..write(draft.workedText)
      ..write(betweenSections)
      ..write(draft.planText);
    if (draft.references.isNotEmpty) {
      buffer.write(referencesHeading);
      buffer.write(
        draft.references
            .map(
              (JournalTaskRef ref) =>
                  '- ${_displayTitle(ref.title)}（任务 #${ref.taskId}）',
            )
            .join('\n'),
      );
    }
    buffer.write(footerPrefix);
    buffer.write(
      'worked=${draft.workedText.length} '
      'plan=${draft.planText.length} refs=$refs -->',
    );
    return buffer.toString();
  }

  /// 解码后端原文。无法识别为本 codec 的普通原文原样作为当天工作返回。
  static JournalDraft decode(String content) {
    final int footerStart = content.lastIndexOf(footerPrefix);
    if (footerStart < 0) {
      return JournalDraft(workedText: content);
    }
    final String footer = content.substring(footerStart + footerPrefix.length);
    if (!footer.endsWith(' -->')) return JournalDraft(workedText: content);
    final String metadata = footer.substring(0, footer.length - ' -->'.length);
    final RegExpMatch? match = RegExp(
      r'^worked=(\d+) plan=(\d+) refs=([A-Za-z0-9_-]*)$',
    ).firstMatch(metadata);
    if (match == null) return JournalDraft(workedText: content);
    final int workedLength = int.parse(match.group(1)!);
    final int planLength = int.parse(match.group(2)!);
    final String refsRaw = match.group(3)!;

    final String body = content.substring(0, footerStart);
    if (!body.startsWith(workedHeading)) {
      return JournalDraft(workedText: content);
    }
    int cursor = workedHeading.length;
    if (body.length < cursor + workedLength) {
      return JournalDraft(workedText: content);
    }
    final String worked = body.substring(cursor, cursor + workedLength);
    cursor += workedLength;
    if (body.length < cursor + betweenSections.length ||
        body.substring(cursor, cursor + betweenSections.length) !=
            betweenSections) {
      return JournalDraft(workedText: content);
    }
    cursor += betweenSections.length;
    if (body.length < cursor + planLength) {
      return JournalDraft(workedText: content);
    }
    final String plan = body.substring(cursor, cursor + planLength);
    final List<JournalTaskRef> references = _decodeReferences(refsRaw);
    return JournalDraft(
      workedText: worked,
      planText: plan,
      references: references,
    );
  }

  static List<JournalTaskRef> _decodeReferences(String raw) {
    if (raw.isEmpty) return const <JournalTaskRef>[];
    try {
      final String normalized = raw.padRight(
        raw.length + (4 - raw.length % 4) % 4,
        '=',
      );
      final Object? decoded = jsonDecode(
        utf8.decode(base64Url.decode(normalized)),
      );
      if (decoded is! List) return const <JournalTaskRef>[];
      final List<JournalTaskRef> references = <JournalTaskRef>[];
      for (final Object? item in decoded) {
        if (item is! Map) return const <JournalTaskRef>[];
        final Object? id = item['taskId'];
        final Object? title = item['title'];
        if (id is! String || id.isEmpty || title is! String) {
          return const <JournalTaskRef>[];
        }
        final Object? status = item['status'];
        references.add(
          JournalTaskRef(
            taskId: id,
            title: title,
            status: status is String ? TaskStatus.tryParse(status) : null,
            unknownStatusLabel: item['unknownStatusLabel'] is String
                ? item['unknownStatusLabel'] as String
                : null,
          ),
        );
      }
      return List<JournalTaskRef>.unmodifiable(references);
    } on Object {
      // 引用元数据损坏时仍恢复两段正文；引用按空列表显示，页面不会把
      // “解析失败”说成服务端确认没有引用。
      return const <JournalTaskRef>[];
    }
  }

  static String _displayTitle(String raw) {
    final String oneLine = raw
        .replaceAll('\r', ' ')
        .replaceAll('\n', ' ')
        .trim();
    return oneLine.isEmpty ? '未命名任务' : oneLine;
  }
}
