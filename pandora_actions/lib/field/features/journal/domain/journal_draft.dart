import 'package:flutter/foundation.dart';

import 'journal_task_ref.dart';

/// 当天日志唯一正文的字段标识。
///
/// 日志只有一份“正文”（后端唯一 `content`）；这里保留一个字段枚举，仅用于
/// 服务端校验失败时的文字定位与无障碍标签，不参与序列化。
enum JournalField {
  body('正文'),
  initialTags('初始标签');

  const JournalField(this.label);

  /// 用户可读的字段名。
  final String label;
}

/// 当天日志的编辑草稿（单一正文 + 手动引用的任务）。
///
/// 草稿与“读取到的原文”分开保存：下拉刷新、切页返回都不得用读取结果覆盖未保存输入
/// （`frontend--design-language` 的刷新合同）。
///
/// 正文**按用户输入原样保存**：不 trim、不做归一化、不由 AI 改写。因此本类的
/// “空/有内容”判断只看字符是否为空，不做 trim 后的判断 —— 空格也是用户输入，
/// 不能因为“看起来是空白”就把它当成没写、更不能把它丢掉（Q-97）。
@immutable
class JournalDraft {
  const JournalDraft({
    this.body = '',
    this.references = const <JournalTaskRef>[],
  });

  /// 空草稿（当天尚未写日志时的初始状态，不是假数据）。
  static const JournalDraft empty = JournalDraft();

  /// 唯一正文原文。
  final String body;

  /// 手动引用的任务（引用不依赖 AI 拆解）。
  final List<JournalTaskRef> references;

  /// 是否完全没有内容：正文为空且没有引用。
  ///
  /// 只用于本机草稿保存点决定“要不要留一条草稿”，**不是**保存的阻断条件：
  /// 保存与否交给服务端判定，字段级拒绝由页面如实反馈并保留草稿。
  bool get isEmpty => body.isEmpty && references.isEmpty;

  /// 是否有正文（引用不算正文）。
  bool get hasText => body.isNotEmpty;

  JournalDraft copyWith({String? body, List<JournalTaskRef>? references}) {
    return JournalDraft(
      body: body ?? this.body,
      references: references ?? this.references,
    );
  }

  /// 内容是否与另一份草稿**逐字**相同。
  ///
  /// 不做 trim、不做归一化：多打一个空格也是一次真实的未保存修改，不能被当成
  /// “已经保存过”而在刷新/返回时丢掉。
  bool hasSameContent(JournalDraft other) {
    if (body != other.body) return false;
    if (references.length != other.references.length) return false;
    for (int i = 0; i < references.length; i++) {
      if (references[i].taskId != other.references[i].taskId) return false;
      if (references[i].title != other.references[i].title) return false;
      if (references[i].status != other.references[i].status) return false;
      if (references[i].unknownStatusLabel !=
          other.references[i].unknownStatusLabel) {
        return false;
      }
      if (references[i].startDate != other.references[i].startDate) {
        return false;
      }
      if (references[i].endDate != other.references[i].endDate) return false;
    }
    return true;
  }

  @override
  String toString() =>
      'JournalDraft(body: ${body.length} 字, 引用 ${references.length} 条)';
}
