import 'package:flutter/foundation.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import 'personnel_models.dart';
import 'personnel_repository.dart';

/// 单个人员详情的控制器 —— 读取、离职（`DISABLED`）与独立的重置密码动作。
///
/// 一次性凭据**不在本类留存**：重置成功时把凭据直接交给调用方当次交付，
/// 本类不保存、不缓存、也不再读出，避免列表或详情后续回显密码。
class PersonnelDetailController extends ChangeNotifier {
  PersonnelDetailController({required this.repository, required this.access});

  /// 注入的数据端口（只读字段）。
  final AdminPersonnelRepository repository;

  /// 页面级权限事实（只读字段；服务端授权不受其影响）。
  final PersonnelAccess access;

  String? _userId;
  Personnel? _personnel;
  PersonnelFailure? _failure;
  bool _loading = false;
  bool _mutating = false;
  bool _started = false;
  bool _disposed = false;
  int _epoch = 0;

  /// 当前读取的人员 id。
  String? get userId => _userId;

  /// 已读取的人员资料。
  Personnel? get personnel => _personnel;

  /// 是否正在读取。
  bool get isLoading => _loading;

  /// 是否正在执行离职 / 重置等写动作。
  bool get isMutating => _mutating;

  /// 最近一次失败。
  PersonnelFailure? get failure => _failure;

  /// 失败文字（统一文案，不枚举无权对象）。
  String? get errorMessage => _failure?.userMessage;

  /// 是否允许变更 / 停用他人记录。
  bool get canManageOthers => access.canManageOthers;

  bool get canDisable =>
      canManageOthers &&
      _personnel != null &&
      !_personnel!.isDisabled &&
      !_personnel!.isRoot;

  /// 是否允许重置他人密码（独立授权动作）。
  bool get canResetOthersPassword => access.canResetOthersPassword;

  /// 详情呈现阶段。
  AsyncPhase get phase {
    final PersonnelFailure? failure = _failure;
    if (_personnel != null) return AsyncPhase.ready;
    if (failure != null) {
      return failure.isDenied ? AsyncPhase.denied : AsyncPhase.failed;
    }
    if (!_started || _loading) return AsyncPhase.loading;
    return AsyncPhase.failed;
  }

  /// 读取指定人员；迟到的旧响应不回写。
  Future<void> load(String userId) async {
    _userId = userId;
    _started = true;
    _epoch += 1;
    final int epoch = _epoch;
    _loading = true;
    _failure = null;
    _notify();
    try {
      final Personnel loaded = await repository.loadPersonnel(userId);
      if (epoch != _epoch) return;
      _personnel = loaded;
    } on PersonnelFailure catch (failure) {
      if (epoch != _epoch) return;
      _failure = failure;
    } on Object catch (_) {
      if (epoch != _epoch) return;
      _failure = const PersonnelFailure(PersonnelFailureKind.internalError);
    } finally {
      if (epoch == _epoch) {
        _loading = false;
        _notify();
      }
    }
  }

  /// 重新读取当前人员。
  Future<void> retry() async {
    final String? id = _userId;
    if (id == null) return;
    await load(id);
  }

  /// 离职：标记 `DISABLED` 并保留记录。
  ///
  /// 返回是否成功；失败不改变本地资料，也不假装成功。
  Future<bool> disable() async {
    if (!canDisable) {
      _failure = const PersonnelFailure(PersonnelFailureKind.forbidden);
      _notify();
      return false;
    }
    final String? id = _userId;
    if (id == null || _mutating) return false;

    _mutating = true;
    _failure = null;
    _notify();
    try {
      final Personnel updated = await repository.disablePersonnel(id);
      _personnel = updated;
      return true;
    } on PersonnelFailure catch (failure) {
      _failure = failure;
      return false;
    } on Object catch (_) {
      _failure = const PersonnelFailure(PersonnelFailureKind.internalError);
      return false;
    } finally {
      _mutating = false;
      _notify();
    }
  }

  bool get canReinstate =>
      canManageOthers &&
      _personnel != null &&
      _personnel!.isDisabled &&
      !_personnel!.isRoot;

  Future<bool> reinstate() async {
    if (!canReinstate) {
      _failure = const PersonnelFailure(PersonnelFailureKind.forbidden);
      _notify();
      return false;
    }
    if (_mutating) return false;
    final lifecycle = repository;
    if (lifecycle is! PersonnelReinstatementRepository) {
      _failure = const PersonnelFailure(
        PersonnelFailureKind.backendUnavailable,
      );
      _notify();
      return false;
    }
    _mutating = true;
    _failure = null;
    final epoch = _epoch;
    final id = _userId!;
    _notify();
    try {
      final result = await (lifecycle as PersonnelReinstatementRepository)
          .reinstatePersonnel(id);
      if (epoch != _epoch || _disposed) return false;
      _personnel = result;
      return true;
    } on PersonnelFailure catch (failure) {
      if (epoch == _epoch) _failure = failure;
      return false;
    } on Object {
      if (epoch == _epoch) {
        _failure = const PersonnelFailure(PersonnelFailureKind.internalError);
      }
      return false;
    } finally {
      _mutating = false;
      _notify();
    }
  }

  /// 重置他人密码：独立授权动作。
  ///
  /// 成功时返回系统生成的新密码供**当次**交付；本类不留存引用，调用方展示后
  /// 立即丢弃，列表与详情此后不显示该密码。失败返回 `null`。
  Future<OneTimeCredential?> resetPassword() async {
    if (!access.canResetOthersPassword) {
      _failure = const PersonnelFailure(PersonnelFailureKind.forbidden);
      _notify();
      return null;
    }
    final String? id = _userId;
    if (id == null || _mutating) return null;

    _mutating = true;
    _failure = null;
    _notify();
    try {
      return await repository.resetPersonnelPassword(id);
    } on PersonnelFailure catch (failure) {
      _failure = failure;
      return null;
    } on Object catch (_) {
      _failure = const PersonnelFailure(PersonnelFailureKind.internalError);
      return null;
    } finally {
      _mutating = false;
      _notify();
    }
  }

  /// 用编辑结果同步详情，避免再次请求。
  void replace(Personnel updated) {
    _personnel = updated;
    _failure = null;
    _notify();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }
}
