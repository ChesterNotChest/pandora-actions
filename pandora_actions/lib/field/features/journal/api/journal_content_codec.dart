import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:pandora_actions/core/ui/task_status.dart';

import '../domain/journal_draft.dart';
import '../domain/journal_task_ref.dart';

/// 把页面上唯一“正文 + 手动引用任务”编码为后端唯一 `content` 字段的纯文本。
///
/// 新格式（v2）不再把正文强制分成“当天工作 / 后续计划”，也不写固定标题：
///
/// ```markdown
/// 用户输入的唯一正文
///
/// <!-- pandora-journal:v2 body=123 refs=BASE64URL_JSON hash=SHA256 -->
/// ```
///
/// 引用任务没有独立后端关系表，因此以尾部 HTML 注释中的元数据无损保存；它不会
/// 作为正文显示。`body` 是 UTF-16 长度，`hash` 是 UTF-8 正文的 SHA-256，二者
/// 同时校验，正文里出现类似标记、Markdown 标题、中文或 emoji 时仍可精确 roundtrip。
///
/// 兼容旧 v1（固定“当天工作 / 后续计划”两段标题 + `worked=/plan=` 尾部）：解码时
/// 两段用户原文按原文顺序合并为单一正文，plan 文本和引用都不会丢失。没有可识别
/// 尾部的普通旧原文整篇作为正文读取。
class JournalContentCodec {
  const JournalContentCodec._();

  static const String marker = '<!-- pandora-journal:v2';
  static const String legacyMarker = '<!-- pandora-journal:v1';
  static const String legacyFooterPrefix = '\n\n$legacyMarker ';
  static const String legacyWorkedHeading = '## 当天工作\n';
  static const String legacyBetweenSections = '\n\n## 后续计划\n';

  static String encode(JournalDraft draft) {
    if (draft.body.isEmpty && draft.references.isEmpty) return '';
    final String refs = _encodeReferences(draft.references);
    final String hash = sha256.convert(utf8.encode(draft.body)).toString();
    final String footer =
        '$marker body=${draft.body.length} refs=$refs hash=$hash -->';
    // 正文为空时只保存引用元数据；否则正文逐字在前，后面只追加不可见注释。
    return draft.body.isEmpty ? footer : '${draft.body}\n\n$footer';
  }

  /// 解码后端原文；旧 v1 的两段正文会无损合并到 [JournalDraft.body]。
  static JournalDraft decode(String content) {
    final JournalDraft? v2 = _tryDecodeV2(content);
    if (v2 != null) return v2;
    final JournalDraft? v1 = _tryDecodeV1(content);
    if (v1 != null) return v1;
    // 普通旧原文、或任何无法识别的尾部文本，都原样保留为正文。
    return JournalDraft(body: content);
  }

  static JournalDraft? _tryDecodeV2(String content) {
    final int markerIndex = content.lastIndexOf(marker);
    if (markerIndex < 0 || !content.endsWith(' -->')) return null;

    final int bodyEnd;
    if (markerIndex == 0) {
      bodyEnd = 0;
    } else if (markerIndex >= 2 &&
        content.substring(markerIndex - 2, markerIndex) == '\n\n') {
      bodyEnd = markerIndex - 2;
    } else {
      return null;
    }

    final int metadataStart = markerIndex + marker.length;
    if (metadataStart >= content.length || content[metadataStart] != ' ') {
      return null;
    }
    final String metadataAndSuffix = content.substring(metadataStart + 1);
    if (!metadataAndSuffix.endsWith(' -->')) return null;
    final String metadata = metadataAndSuffix.substring(
      0,
      metadataAndSuffix.length - ' -->'.length,
    );
    final RegExpMatch? match = RegExp(
      r'^body=(\d+) refs=([A-Za-z0-9_-]*) hash=([0-9a-f]{64})$',
    ).firstMatch(metadata);
    if (match == null) return null;

    final int? bodyLength = int.tryParse(match.group(1)!);
    if (bodyLength == null || bodyLength < 0 || bodyLength != bodyEnd) {
      return null;
    }
    final String body = content.substring(0, bodyEnd);
    if (bodyLength != body.length) return null;
    final String expectedHash = sha256.convert(utf8.encode(body)).toString();
    if (match.group(3) != expectedHash) return null;
    final List<JournalTaskRef>? references = _decodeReferences(match.group(2)!);
    // 元数据声明了引用但引用损坏：拒绝本次解码，保留整篇 raw；下次保存不能
    // 因为页面拿到空引用而在用户不知情时把原引用静默抹掉。
    if (references == null) return null;

    return JournalDraft(body: body, references: references);
  }

  static JournalDraft? _tryDecodeV1(String content) {
    final int footerStart = content.lastIndexOf(legacyFooterPrefix);
    if (footerStart < 0 || !content.endsWith(' -->')) return null;
    final String footer = content.substring(
      footerStart + legacyFooterPrefix.length,
    );
    final String metadata = footer.substring(0, footer.length - ' -->'.length);
    final RegExpMatch? match = RegExp(
      r'^worked=(\d+) plan=(\d+) refs=([A-Za-z0-9_-]*)$',
    ).firstMatch(metadata);
    if (match == null) return null;

    final int? workedLength = int.tryParse(match.group(1)!);
    final int? planLength = int.tryParse(match.group(2)!);
    if (workedLength == null || planLength == null) return null;
    if (workedLength < 0 || planLength < 0) return null;
    final String legacyBody = content.substring(0, footerStart);
    if (!legacyBody.startsWith(legacyWorkedHeading)) return null;
    int cursor = legacyWorkedHeading.length;
    if (workedLength > legacyBody.length - cursor) return null;
    final String worked = legacyBody.substring(cursor, cursor + workedLength);
    cursor += workedLength;
    if (legacyBody.length - cursor < legacyBetweenSections.length ||
        legacyBody.substring(cursor, cursor + legacyBetweenSections.length) !=
            legacyBetweenSections) {
      return null;
    }
    cursor += legacyBetweenSections.length;
    if (planLength > legacyBody.length - cursor) return null;
    final String plan = legacyBody.substring(cursor, cursor + planLength);
    cursor += planLength;
    final String tail = legacyBody.substring(cursor);

    final List<JournalTaskRef>? references = _decodeReferences(match.group(3)!);
    if (references == null) return null;

    // planLength 之后只允许旧编码自己生成的引用段，不能把用户尾部正文
    // 当成“旧格式噪音”静默裁掉。尾部完全匹配才移除，否则整篇降级 raw。
    if (tail.isNotEmpty) {
      if (references.isEmpty || tail != _legacyReferenceBlock(references)) {
        return null;
      }
    }

    return JournalDraft(
      // 旧编码的两段原文按原顺序合并；不把固定小标题带进新正文。
      body: _mergeLegacySections(worked, plan),
      references: references,
    );
  }

  static String _legacyReferenceBlock(List<JournalTaskRef> references) {
    return '\n\n## 引用任务\n'
        '${references.map((JournalTaskRef ref) => '- ${_legacyDisplayTitle(ref.title)}（任务 #${ref.taskId}）').join('\n')}';
  }

  static String _legacyDisplayTitle(String raw) {
    final String oneLine = raw
        .replaceAll('\r', ' ')
        .replaceAll('\n', ' ')
        .trim();
    return oneLine.isEmpty ? '未命名任务' : oneLine;
  }

  static String _mergeLegacySections(String worked, String plan) {
    if (worked.isEmpty) return plan;
    if (plan.isEmpty) return worked;
    return '$worked\n\n$plan';
  }

  static String _encodeReferences(List<JournalTaskRef> references) {
    if (references.isEmpty) return '';
    return base64Url
        .encode(
          utf8.encode(
            jsonEncode(<Map<String, Object?>>[
              for (final JournalTaskRef ref in references)
                <String, Object?>{
                  'taskId': ref.taskId,
                  'title': ref.title,
                  if (ref.status != null) 'status': ref.status!.name,
                  if (ref.unknownStatusLabel != null)
                    'unknownStatusLabel': ref.unknownStatusLabel,
                  if (ref.startDate != null)
                    'startDate': ref.startDate!.toIso8601String(),
                  if (ref.endDate != null)
                    'endDate': ref.endDate!.toIso8601String(),
                },
            ]),
          ),
        )
        .replaceAll('=', '');
  }

  /// 解码引用元数据；空字段表示没有引用，损坏时返回 null 以要求调用方保留 raw。
  static List<JournalTaskRef>? _decodeReferences(String raw) {
    if (raw.isEmpty) return const <JournalTaskRef>[];
    try {
      final String normalized = raw.padRight(
        raw.length + (4 - raw.length % 4) % 4,
        '=',
      );
      final Object? decoded = jsonDecode(
        utf8.decode(base64Url.decode(normalized)),
      );
      if (decoded is! List) return null;
      final List<JournalTaskRef> references = <JournalTaskRef>[];
      for (final Object? item in decoded) {
        if (item is! Map) return null;
        final Object? id = item['taskId'];
        final Object? title = item['title'];
        if (id is! String || id.isEmpty || title is! String) {
          return null;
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
            startDate: _parseDate(item['startDate']),
            endDate: _parseDate(item['endDate']),
          ),
        );
      }
      return List<JournalTaskRef>.unmodifiable(references);
    } on Object {
      return null;
    }
  }

  static DateTime? _parseDate(Object? raw) {
    if (raw is! String) return null;
    return DateTime.tryParse(raw);
  }
}
