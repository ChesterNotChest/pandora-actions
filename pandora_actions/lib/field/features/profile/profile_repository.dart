import 'package:flutter/foundation.dart';

import 'profile_models.dart';

/// 「我的」页的应用层数据端口。
///
/// 由页面 owner 定义，**不是** HTTP 契约：不序列化、不写端点、不猜字段名。
/// 真实实现必须由 `standard--backend-api-contract` 派生的两端共用客户端驱动；
/// 生产路径由独立 API 适配器实现；未注入时使用 [UnavailableProfileRepository]。
///
/// 失败约定：
/// * 业务失败抛 [ProfileFailure]（字段级错误放在 `fieldErrors`，键为应用层字段名）；
/// * 没有可用契约/未接入时抛 [BackendUnavailable]；
/// * **不返回空结果或本地数据冒充成功**。
abstract interface class ProfileRepository {
  /// 读取当前会话用户的本人资料。
  Future<ProfileUser> readOwnProfile();

  /// 写入本人可改字段（姓名、年龄、电话号码、MBTI）。
  ///
  /// 返回服务端确认后的资料；不做本地伪成功。用户 id 与职位名不在草稿内。
  /// 电话号码与 MBTI 留空表示清除；年龄留空表示保留原年龄，不能清空。
  Future<ProfileUser> updateOwnProfile(ProfileDraft draft);

  /// 上传本人头像；成功返回服务端归一化后的图片字节。
  ///
  /// 没有目标用户参数，也没有审核/待审状态：本人上传成功即生效。失败必须
  /// 抛错且不改变旧头像，由调用方保留原图并提示重试。
  Future<Uint8List> uploadOwnAvatar(Uint8List bytes);

  /// 修改本人密码：必须携带当前密码核验。
  ///
  /// 参数里没有目标账号 —— 本页不提供指定他人账号或代他人改密的入口。
  Future<void> changeOwnPassword(ProfilePasswordChange change);

  /// 读取指定东八区自然月的活跃度与工作量读数。
  ///
  /// 必须返回**所请求月份**的读数：返回其它月份会被页面按过期结果丢弃。
  Future<ProfileMonthlyStats> readMonthlyStats(ProfileMonth month);
}

/// 本人改密的请求形状（应用层，不是 HTTP DTO）。
///
/// 只含当前密码核验与新密码；不含账号参数。
@immutable
class ProfilePasswordChange {
  const ProfilePasswordChange({
    required this.currentPassword,
    required this.newPassword,
  });

  final String currentPassword;
  final String newPassword;

  /// 绝不回显密码内容（日志、调试输出、错误信息都只看到掩码）。
  @override
  String toString() => 'ProfilePasswordChange(***)';
}

/// 数据源尚未接入时的默认实现：每个动作都**显式失败**。
///
/// 这是「当前没有可用业务数据源」的真实呈现，不是测试替身，也不是生产回退：
/// 页面据此显示「暂不可用 + 重试」，绝不显示空数据当成功。
/// [detail] 是**诊断信息**（供日志与联调排查），不会出现在界面文案里。
class UnavailableProfileRepository implements ProfileRepository {
  const UnavailableProfileRepository({
    this.detail = '业务数据端口未配置（未注入真实 API 适配器）',
  });

  final String detail;

  @override
  Future<ProfileUser> readOwnProfile() async {
    throw BackendUnavailable('读取本人资料', detail: detail);
  }

  @override
  Future<ProfileUser> updateOwnProfile(ProfileDraft draft) async {
    throw BackendUnavailable('保存本人资料', detail: detail);
  }

  @override
  Future<Uint8List> uploadOwnAvatar(Uint8List bytes) async {
    throw BackendUnavailable('更换头像', detail: detail);
  }

  @override
  Future<void> changeOwnPassword(ProfilePasswordChange change) async {
    throw BackendUnavailable('修改本人密码', detail: detail);
  }

  @override
  Future<ProfileMonthlyStats> readMonthlyStats(ProfileMonth month) async {
    throw BackendUnavailable('读取当月活跃度与工作量', detail: detail);
  }
}

/// 会话与退出端口。
///
/// 由外壳提供实现：`frontend--field-navigation` 已在会话控制器上提供独立适配器
/// （服务端撤销 + 清本端登录信息），并经 `FieldPageDependencies.profileSession` 下发；
/// 本端口只在独立测试/未接线场景下回落到显式失败实现，页面构造签名不变。
abstract interface class ProfileSessionPort {
  /// 让**服务端**撤销当前会话凭据。
  ///
  /// 正常返回即表示服务端已确认该凭据不再可用于访问需认证资源；未确认时必须抛错，
  /// 使页面能如实报告「退出未完成」，而不是只清本机状态就宣称已退出。
  ///
  /// 「该凭据本来就已失效」属于目标达成，由实现按成功返回
  /// （依据 `backend--user`「重复退出不恢复」）。
  Future<void> revokeCurrentSession();

  /// 清除本机登录凭据、当前用户状态与个人数据缓存。
  Future<void> clearLocalSession();

  /// 改密成功后服务端已撤销全部会话时，清除本机会话并回到登录态。
  ///
  /// 该动作**不**再调用服务端 logout；普通 logout 的
  /// [clearLocalSession] 仍要求先确认服务端撤销。实现应通过共享会话控制器
  /// 让会话失效，使路由守卫回到登录页；若本机状态仍未清空则抛错。
  Future<void> clearLocalSessionAfterPasswordChange();
}

/// 未接入会话实现时的默认实现：撤销与清理都显式失败。
class UnavailableProfileSession implements ProfileSessionPort {
  const UnavailableProfileSession({
    this.detail = '会话端口未接入（由外壳的 FieldPageDependencies.profileSession 提供）',
  });

  final String detail;

  @override
  Future<void> revokeCurrentSession() async {
    throw BackendUnavailable('退出登录', detail: detail);
  }

  @override
  Future<void> clearLocalSession() async {
    throw BackendUnavailable('完成退出', detail: detail);
  }

  @override
  Future<void> clearLocalSessionAfterPasswordChange() async {
    throw BackendUnavailable('改密后重新登录', detail: detail);
  }
}
