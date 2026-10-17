import 'package:flutter/foundation.dart';

import 'journal_task_ref.dart';

/// 日志的两个内容部分。
///
/// 规格「日志记录当天工作与未来计划」：一条日志 SHALL 记录当天的工作与未来的
/// 计划两部分（结构）。这里给两部分各一个稳定标识，用于**服务端**校验失败时的
/// 字段级错误文字与无障碍标签，不参与序列化；页面不把任一字段设为必填。
enum JournalField {
  /// 当天工作。
  worked('当天工作'),

  /// 后续计划。
  plan('后续计划');

  const JournalField(this.label);

  /// 用户可读的字段名。
  final String label;
}

/// 当天日志的编辑草稿（当天工作 + 后续计划 + 手动引用的任务）。
///
/// 草稿与「读取到的原文」分开保存：下拉刷新、切页返回都不得用读取结果覆盖未保存输入
/// （`frontend--design-language` 的刷新合同）。
///
/// 原文**按用户输入原样保存**：不 trim、不做归一化、不由 AI 改写。因此本类的
/// 「空/有内容」判断只看字符是否为空，不做 trim 后的判断 —— 空格也是用户输入，
/// 不能因为「看起来是空白」就把它当成没写、更不能把它丢掉（Q-97）。
@immutable
class JournalDraft {
  const JournalDraft({
    this.workedText = '',
    this.planText = '',
    this.references = const <JournalTaskRef>[],
  });

  /// 空草稿（当天尚未写日志时的初始状态，不是假数据）。
  static const JournalDraft empty = JournalDraft();

  /// 当天工作的原文。
  final String workedText;

  /// 后续计划的原文。
  final String planText;

  /// 手动引用的任务（引用不依赖 AI 拆解）。
  final List<JournalTaskRef> references;

  /// 是否完全没有内容：两段原文都为空且没有引用。
  ///
  /// 只用于本机草稿保存点决定「要不要留一条草稿」，**不是**保存的阻断条件：
  /// 主 SPEC 只规定一条日志具有「当天工作 / 后续计划」两部分**结构**，没有规定
  /// 每段非空，也没有规定整条不能为空；可空口径见 Q-97（待定）。
  /// 保存与否交给服务端判定，字段级拒绝由页面如实反馈并保留草稿。
  bool get isEmpty =>
      workedText.isEmpty && planText.isEmpty && references.isEmpty;

  /// 是否有正文（引用不算正文）。
  bool get hasText => workedText.isNotEmpty || planText.isNotEmpty;

  JournalDraft copyWith({
    String? workedText,
    String? planText,
    List<JournalTaskRef>? references,
  }) {
    return JournalDraft(
      workedText: workedText ?? this.workedText,
      planText: planText ?? this.planText,
      references: references ?? this.references,
    );
  }

  /// 内容是否与另一份草稿**逐字**相同。
  ///
  /// 不做 trim、不做归一化：多打一个空格也是一次真实的未保存修改，不能被当成
  /// 「已经保存过」而在刷新/返回时丢掉（Q-97：原文不 trim）。
  bool hasSameContent(JournalDraft other) {
    if (workedText != other.workedText) return false;
    if (planText != other.planText) return false;
    if (references.length != other.references.length) return false;
    for (int i = 0; i < references.length; i++) {
      if (references[i].taskId != other.references[i].taskId) return false;
    }
    return true;
  }

  @override
  String toString() =>
      'JournalDraft(worked: ${workedText.length} 字, plan: ${planText.length} 字, 引用 ${references.length} 条)';
}
