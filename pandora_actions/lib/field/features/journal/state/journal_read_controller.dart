import 'package:flutter/foundation.dart';
import 'package:pandora_actions/core/time/business_time.dart';

import '../domain/journal_day.dart';
import '../domain/journal_entry.dart';
import '../domain/journal_failure.dart';
import '../domain/journal_repository.dart';

/// 全文的呈现阶段。
enum JournalReadPhase {
  /// 正在读取。
  loading,

  /// 已读到全文（历史与当天都在此状态；修改入口由页面按窗口另行控制）。
  ready,

  /// 目标日志不存在。
  notFound,

  /// 读取失败，可重试。
  failed,

  /// 没有查看权限。
  denied,
}

/// 日志全文控制器。
///
/// 全文同时服务历史列表与首页日志摘要（`frontend--field-home` 复用本视图）。
/// 本控制器只负责读取；本人今天日志的修改由页面在读取结果之上经
/// `JournalRewriteRepository` 提交，不把写状态混入读取阶段。
class JournalReadController extends ChangeNotifier {
  JournalReadController({
    required this.repository,
    required this.journalId,
    this.clock = const SystemJournalClock(),
    BusinessTime? businessTime,
  }) : businessTime = businessTime ?? BusinessTime.fromEnvironment();

  /// 日志读写端口（与日志页、历史列表共享同一实例）。
  final JournalRepository repository;

  /// 业务日时钟（UTC 瞬时来源）。
  final JournalClock clock;

  /// 业务时区编解码（默认读取 `PANDORA_TIME_ZONE`）。
  final BusinessTime businessTime;

  /// 目标日志标识。
  final String journalId;

  JournalReadPhase _phase = JournalReadPhase.loading;
  JournalEntry? _entry;
  String? _failureMessage;
  bool _disposed = false;
  int _epoch = 0;

  JournalReadPhase get phase => _phase;

  /// 读到的日志全文。
  JournalEntry? get entry => _entry;

  String? get failureMessage => _failureMessage;

  /// 是否属于当前东八区业务日（只影响文案，不改变本控制器的读取职责）。
  bool get isBusinessToday {
    final JournalEntry? entry = _entry;
    if (entry == null) return false;
    return entry.isSameBusinessDate(
      JournalBusinessDay.businessDateOf(clock.now(), time: businessTime),
    );
  }

  /// 读取全文；[force] 为 true 时忽略已读结果重新读取。
  Future<void> load({bool force = false}) async {
    if (!force && _phase == JournalReadPhase.ready && _entry != null) return;
    final int epoch = ++_epoch;
    _phase = JournalReadPhase.loading;
    _failureMessage = null;
    _safeNotify();
    try {
      final JournalEntry entry = await repository.loadJournal(journalId);
      if (_disposed || epoch != _epoch) return;
      _entry = entry;
      _phase = JournalReadPhase.ready;
      _failureMessage = null;
      _safeNotify();
    } on JournalFailure catch (failure) {
      if (_disposed || epoch != _epoch) return;
      _applyFailure(failure);
      _safeNotify();
    } catch (error) {
      if (_disposed || epoch != _epoch) return;
      _applyFailure(
        JournalFailure(
          JournalFailureKind.unexpected,
          journalErrorMessage(error),
        ),
      );
      _safeNotify();
    }
  }

  /// 下拉刷新：重新读取同一条日志（只读，不写任何内容）。
  Future<void> refresh() async {
    final int epoch = ++_epoch;
    if (_entry == null) {
      _phase = JournalReadPhase.loading;
      _failureMessage = null;
    }
    _safeNotify();
    try {
      final JournalEntry entry = await repository.loadJournal(journalId);
      if (_disposed || epoch != _epoch) return;
      _entry = entry;
      _phase = JournalReadPhase.ready;
      _failureMessage = null;
      _safeNotify();
    } on JournalFailure catch (failure) {
      if (_disposed || epoch != _epoch) return;
      if (_entry == null ||
          (repository is NotificationBoundJournalRepository &&
              (failure.isPermissionDenied ||
                  failure.kind == JournalFailureKind.notFound))) {
        _entry = null;
        _applyFailure(failure);
      } else {
        _failureMessage = '刷新失败，已保留当前内容：${failure.message}';
      }
      _safeNotify();
    } catch (error) {
      if (_disposed || epoch != _epoch) return;
      if (_entry == null) {
        _applyFailure(
          JournalFailure(
            JournalFailureKind.unexpected,
            journalErrorMessage(error),
          ),
        );
      } else {
        _failureMessage = '刷新失败，已保留当前内容：${journalErrorMessage(error)}';
      }
      _safeNotify();
    }
  }

  /// 页面离开可见范围/销毁：作废在途读取，不留常驻加载态。
  void cancelPending([String reason = 'hidden']) {
    _epoch++;
    if (_phase != JournalReadPhase.loading) return;
    _phase = JournalReadPhase.failed;
    _failureMessage = reason == 'disposed'
        ? '页面已关闭，本次读取已作废。'
        : '页面已切走，本次读取已作废；回到本页后可重新读取。';
    _safeNotify();
  }

  @override
  void dispose() {
    _disposed = true;
    _epoch++;
    super.dispose();
  }

  void _applyFailure(JournalFailure failure) {
    if (repository is NotificationBoundJournalRepository &&
        (failure.isPermissionDenied ||
            failure.kind == JournalFailureKind.notFound)) {
      _entry = null;
    }
    _failureMessage = failure.message;
    switch (failure.kind) {
      case JournalFailureKind.permissionDenied:
        _phase = JournalReadPhase.denied;
        break;
      case JournalFailureKind.notFound:
        _phase = JournalReadPhase.notFound;
        break;
      default:
        _phase = JournalReadPhase.failed;
        break;
    }
  }

  void _safeNotify() {
    if (_disposed) return;
    notifyListeners();
  }
}
