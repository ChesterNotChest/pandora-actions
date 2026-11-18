import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/profile/profile_models.dart';
import 'package:pandora_actions/field/features/profile/profile_repository.dart';

// 显式**测试替身**：只在测试中注入，绝不作为生产回退路径。
// 生产未注入端口时使用 Unavailable* 实现并显式失败（见 profile_repository.dart）。

/// 可控的本人资料 / 统计读取替身。
///
/// 支持：调用计数、注入失败、注入结果、用 [Completer] 卡住调用（验证加载中、
/// 过期响应、重复提交与作废响应）。
class FakeProfileRepository implements ProfileRepository {
  FakeProfileRepository({
    ProfileUser? user,
    ProfileMonthlyStats? stats,
    this.profileError,
    this.statsError,
    this.updateError,
    this.passwordError,
    this.uploadAvatarError,
  }) : _user = user ?? userZhang(),
       _monthlyStats = stats;

  ProfileUser _user;
  ProfileMonthlyStats? _monthlyStats;

  Object? profileError;
  Object? statsError;
  Object? updateError;
  Object? passwordError;
  Object? uploadAvatarError;

  int readProfileCalls = 0;
  int readStatsCalls = 0;
  int updateCalls = 0;
  int passwordCalls = 0;
  int uploadAvatarCalls = 0;
  Uint8List? lastAvatarBytes;
  void Function(Uint8List bytes)? onAvatarUploaded;

  ProfileMonth? lastStatsMonth;
  ProfileDraft? lastDraft;
  ProfilePasswordChange? lastPasswordChange;

  /// 卡住调用；[gateFirstProfileCallOnly] 为 true 时只卡第一次（验证过期响应）。
  Completer<void>? profileGate;
  Completer<void>? statsGate;
  Completer<void>? updateGate;
  Completer<void>? passwordGate;
  Completer<void>? uploadAvatarGate;
  bool gateFirstProfileCallOnly = false;

  void setUser(ProfileUser user) => _user = user;

  /// 当前替身持有的资料读数（用于断言提交后服务端侧字段）。
  ProfileUser get currentUser => _user;

  void setStats(ProfileMonthlyStats? stats) => _monthlyStats = stats;

  @override
  Future<ProfileUser> readOwnProfile() async {
    readProfileCalls++;
    final int call = readProfileCalls;
    final Completer<void>? gate = profileGate;
    if (gate != null && (!gateFirstProfileCallOnly || call == 1)) {
      await gate.future;
    }
    final Object? error = profileError;
    if (error != null) throw error;
    return _user;
  }

  @override
  Future<ProfileMonthlyStats> readMonthlyStats(ProfileMonth month) async {
    readStatsCalls++;
    lastStatsMonth = month;
    final Completer<void>? gate = statsGate;
    if (gate != null) await gate.future;
    final Object? error = statsError;
    if (error != null) throw error;
    return _monthlyStats ?? ProfileMonthlyStats.of(month: month);
  }

  @override
  Future<ProfileUser> updateOwnProfile(ProfileDraft draft) async {
    updateCalls++;
    lastDraft = draft;
    final Completer<void>? gate = updateGate;
    if (gate != null) await gate.future;
    final Object? error = updateError;
    if (error != null) throw error;
    // 按真实后端语义模拟：电话/邮箱/MBTI 留空清除；生日不在本人可写形状里，
    // 请求无法改变它。姓名与身份证号同理。
    _user = ProfileUser(
      id: _user.id,
      name: _user.name,
      idCard: _user.idCard,
      email: draft.email.trim().isEmpty ? null : draft.email.trim(),
      birthday: _user.birthday,
      positionName: _user.positionName,
      phone: draft.phone.trim().isEmpty ? null : draft.phone.trim(),
      mbti: draft.normalizedMbti,
      employmentDays: _user.employmentDays,
      employmentDuration: _user.employmentDuration,
    );
    return _user;
  }

  @override
  Future<Uint8List> uploadOwnAvatar(Uint8List bytes) async {
    uploadAvatarCalls++;
    lastAvatarBytes = bytes;
    final Completer<void>? gate = uploadAvatarGate;
    if (gate != null) await gate.future;
    final Object? error = uploadAvatarError;
    if (error != null) throw error;
    onAvatarUploaded?.call(bytes);
    return bytes;
  }

  @override
  Future<void> changeOwnPassword(ProfilePasswordChange change) async {
    passwordCalls++;
    lastPasswordChange = change;
    final Completer<void>? gate = passwordGate;
    if (gate != null) await gate.future;
    final Object? error = passwordError;
    if (error != null) throw error;
  }
}

/// 可控的会话/退出替身：记录调用顺序，便于断言「先撤销、后清理」。
class FakeProfileSession implements ProfileSessionPort {
  FakeProfileSession({
    this.revokeError,
    this.clearError,
    this.clearAfterPasswordError,
  });

  Object? revokeError;
  Object? clearError;
  Object? clearAfterPasswordError;

  int revokeCalls = 0;
  int clearCalls = 0;
  int clearAfterPasswordCalls = 0;
  final List<String> calls = <String>[];

  Completer<void>? revokeGate;
  Completer<void>? clearGate;
  Completer<void>? clearAfterPasswordGate;

  @override
  Future<void> revokeCurrentSession() async {
    revokeCalls++;
    calls.add('revoke');
    final Completer<void>? gate = revokeGate;
    if (gate != null) await gate.future;
    final Object? error = revokeError;
    if (error != null) throw error;
  }

  @override
  Future<void> clearLocalSession() async {
    clearCalls++;
    calls.add('clear');
    final Completer<void>? gate = clearGate;
    if (gate != null) await gate.future;
    final Object? error = clearError;
    if (error != null) throw error;
  }

  @override
  Future<void> clearLocalSessionAfterPasswordChange() async {
    clearAfterPasswordCalls++;
    calls.add('clearAfterPassword');
    final Completer<void>? gate = clearAfterPasswordGate;
    if (gate != null) await gate.future;
    final Object? error = clearAfterPasswordError;
    if (error != null) throw error;
  }
}

/// 样例用户：字段闭集 = id、姓名、身份证号、邮箱、生日、职位名、电话号码、MBTI
/// （无职称字段；年龄已删除，它是生日的派生值）。
ProfileUser userZhang({
  String id = 'u-1001',
  String name = '张三',
  String? idCard = '110101199001011237',
  String? email = 'zhangsan@example.com',
  DateTime? birthday,
  String? positionName = '团队长',
  String? phone = '13800000000',
  String? mbti = 'INTJ',
  int? employmentDays = 88,
  String? employmentDuration = '0年2月28天',
}) => ProfileUser(
  id: id,
  name: name,
  idCard: idCard,
  email: email,
  birthday: birthday ?? DateTime(1990, 1, 1),
  positionName: positionName,
  phone: phone,
  mbti: mbti,
  employmentDays: employmentDays,
  employmentDuration: employmentDuration,
);

/// 固定业务时刻：东八区 2026-02-15 12:00（UTC 2026-02-15 04:00）。
ProfileClock fixedClock() =>
    ProfileClock(fixedNow: DateTime.utc(2026, 2, 15, 4));

/// 等待替身里排队的异步动作完成（不依赖真实时间）。
Future<void> settleAsync() => pumpEventQueue();
