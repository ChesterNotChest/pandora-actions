import 'package:flutter/foundation.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import 'task_failures.dart';
import 'task_models.dart';
import 'task_repository.dart';

/// 任务详情控制器。
///
/// - 读取、审核、终止、逻辑删除都直接作用于时间序：每次读取递增世代号，
///   迟到的旧响应不回写；控制器销毁后到达的响应被丢弃，不留常驻加载态；
/// - 提交中互斥：同一动作不重复提交；
/// - 失败如实呈现（权限不足与不存在分别给出文字），不使用假成功。
class AdminTaskDetailController extends ChangeNotifier {
  AdminTaskDetailController({required this._repository, required this._taskId});

  final AdminTaskRepository _repository;
  final String _taskId;

  AsyncPhase _phase = AsyncPhase.loading;
  TaskView? _task;
  Object? _errorObject;
  String? _errorMessage;
  String? _notice;
  bool _isBusy = false;
  bool _disposed = false;
  int _epoch = 0;

  String get taskId => _taskId;

  AsyncPhase get phase => _phase;

  TaskView? get task => _task;

  /// 最近一次失败的对象（用于区分「后端未接入」「不存在」「无权限」）。
  Object? get errorObject => _errorObject;

  /// 最近一次失败的文字（读取失败时即区域失败原因）。
  String? get errorMessage => _errorMessage;

  /// 服务端补充说明，例如「没有可用的审核人，任务保持待审核」。
  String? get notice => _notice;

  bool get isBusy => _isBusy;

  /// 一般操作失败但已有内容：区域仍可读，错误以文字条呈现。
  bool get hasOperationError =>
      _phase == AsyncPhase.ready && _errorMessage != null;

  void clearMessages() {
    if (_errorObject == null && _notice == null) return;
    _errorObject = null;
    _errorMessage = null;
    _notice = null;
    notifyListeners();
  }

  Future<void> load() async {
    if (_disposed) return;
    final int epoch = ++_epoch;
    if (_task == null) _phase = AsyncPhase.loading;
    _errorObject = null;
    _errorMessage = null;
    _notice = null;
    notifyListeners();

    try {
      final TaskView task = await _repository.readTask(_taskId);
      if (_disposed || epoch != _epoch) return; // 过期响应：不回写
      _task = task;
      _phase = AsyncPhase.ready;
      notifyListeners();
    } catch (error) {
      if (_disposed || epoch != _epoch) return;
      _errorObject = error;
      _errorMessage = describeTaskError(error);
      _phase = _task == null ? AsyncPhase.failed : AsyncPhase.ready;
      notifyListeners();
    }
  }

  /// 创建者终止进行中的任务。
  Future<bool> terminate() => _mutate(() => _repository.terminateTask(_taskId));

  /// 有资格的上级接受或驳回待审核任务。
  Future<bool> review(TaskReviewDecision decision) =>
      _mutate(() => _repository.reviewTask(_taskId, decision));

  /// 逻辑删除任务。
  Future<bool> delete() async {
    if (_disposed || _isBusy) return false;
    _isBusy = true;
    _errorObject = null;
    _errorMessage = null;
    _notice = null;
    notifyListeners();
    try {
      await _repository.deleteTask(_taskId);
      if (_disposed) return false;
      final TaskView? current = _task;
      if (current != null) {
        _task = current.copyWith(logicallyDeleted: true);
        _phase = AsyncPhase.ready;
      }
      return true;
    } catch (error) {
      if (_disposed) return false;
      _errorObject = error;
      _errorMessage = describeTaskError(error);
      return false;
    } finally {
      if (!_disposed) {
        _isBusy = false;
        notifyListeners();
      }
    }
  }

  Future<bool> _mutate(Future<TaskMutationResult> Function() action) async {
    if (_disposed || _isBusy) return false;
    _isBusy = true;
    _errorObject = null;
    _errorMessage = null;
    _notice = null;
    notifyListeners();
    try {
      final TaskMutationResult result = await action();
      if (_disposed) return false;
      _task = result.task;
      _notice = result.notice;
      _phase = AsyncPhase.ready;
      return true;
    } catch (error) {
      if (_disposed) return false;
      _errorObject = error;
      _errorMessage = describeTaskError(error);
      return false;
    } finally {
      if (!_disposed) {
        _isBusy = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _epoch += 1;
    super.dispose();
  }
}
