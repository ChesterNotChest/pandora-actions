import 'package:flutter/foundation.dart';

import 'journal_draft.dart';

/// 当天日志草稿的**本机保存点**。
///
/// 为什么需要它：未保存草稿不能只活在页面 State 里。外壳/路由在进入历史列表、
/// 只读全文或切换栏时可能销毁并重建日志页（当前实现把「当前页面」放在多个宿主
/// 中），页面一旦被销毁，State 里的输入就没了。而 SPEC 明确要求
/// 「从历史列表返回保留草稿」「从首页阅读日志并返回不覆盖编辑区已有未保存内容」。
/// 因此草稿在每次修改时写入本保存点，页面重建后按业务日恢复，保存成功后清空。
///
/// 语义约束：
/// * **按账号隔离**（[scopeKey] 取当前用户标识），换账号读不到上一个账号的草稿；
/// * **按东八区业务日隔离**，昨天的未保存内容不会出现在今天；
/// * 只保存本机未提交的原文与引用，**不**保存任何「已保存/已生成报告」的结论 ——
///   服务端事实仍以每次读取为准。
abstract interface class JournalDraftStore {
  /// 读取某账号某业务日的未保存草稿；没有则返回 null。
  JournalDraft? read(String scopeKey, DateTime businessDate);

  /// 写入（草稿为空时等于清除，不留空壳条目）。
  void write(String scopeKey, DateTime businessDate, JournalDraft draft);

  /// 清除（保存成功后调用）。
  void clear(String scopeKey, DateTime businessDate);
}

/// 进程内实现：只存内存，不做任何持久化与序列化。
///
/// 生产默认用 [shared]（同一进程内跨页面实例共享）；测试注入自己的实例，
/// 避免用例之间互相影响。
class InMemoryJournalDraftStore implements JournalDraftStore {
  InMemoryJournalDraftStore();

  /// 生产默认实例。
  static final InMemoryJournalDraftStore shared = InMemoryJournalDraftStore();

  final Map<String, JournalDraft> _entries = <String, JournalDraft>{};

  /// 当前保存的草稿条数（测试与诊断用）。
  int get entryCount => _entries.length;

  /// 全部清空（例如退出登录时）。
  void clearAll() => _entries.clear();

  @override
  JournalDraft? read(String scopeKey, DateTime businessDate) =>
      _entries[_key(scopeKey, businessDate)];

  @override
  void write(String scopeKey, DateTime businessDate, JournalDraft draft) {
    final String key = _key(scopeKey, businessDate);
    if (draft.isEmpty) {
      _entries.remove(key);
      return;
    }
    _entries[key] = draft;
  }

  @override
  void clear(String scopeKey, DateTime businessDate) {
    _entries.remove(_key(scopeKey, businessDate));
  }

  String _key(String scopeKey, DateTime businessDate) =>
      '$scopeKey|${businessDate.year}-${businessDate.month}-${businessDate.day}';

  @override
  String toString() => 'InMemoryJournalDraftStore(${_entries.length} 条)';
}

/// 不使用本机保存点的实现（草稿只活在当前页面实例里）。
@immutable
class NoopJournalDraftStore implements JournalDraftStore {
  const NoopJournalDraftStore();

  @override
  JournalDraft? read(String scopeKey, DateTime businessDate) => null;

  @override
  void write(String scopeKey, DateTime businessDate, JournalDraft draft) {}

  @override
  void clear(String scopeKey, DateTime businessDate) {}
}
