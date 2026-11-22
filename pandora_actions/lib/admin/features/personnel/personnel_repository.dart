import 'personnel_models.dart';

/// 人员管理的**应用层 repository 端口**。
///
/// 这不是 API 客户端，也不含序列化：端点与请求/响应形状由服务端派生契约生成。
/// 生产入口注入实现本接口的真实适配器，不由页面
/// 猜测端点补齐。
///
/// 契约要点：
/// - 写方法**没有任何密码参数**：资料编辑在类型层面就无法改写他人密码，
///   初始密码由服务端生成、重置是独立动作；
/// - [disablePersonnel] 表达「离职」：`DISABLED` 标记 + 记录保留，不是物理删除；
/// - [listPersonnel] 的末页由 `hasMore` 显式给出，不以条数猜；
/// - 失败一律抛 [PersonnelFailure]（统一文案、不枚举无权对象），
///   不用空列表或默认值冒充成功。
abstract interface class AdminPersonnelRepository {
  /// 分页读取人员列表。
  ///
  /// [PersonnelQuery] 的关键词与状态 SHALL 交给服务端统一过滤与分页；
  /// 实现不得在客户端按字段过滤或按状态分组拼接。
  Future<PersonnelSlice> listPersonnel({
    required PersonnelQuery query,
    required int offset,
    required int limit,
  });

  /// 读取单个人员资料。
  Future<Personnel> loadPersonnel(String userId);

  /// 新增人员：初始密码由系统生成并在本次结果中一次性交付。
  Future<PersonnelCreation> createPersonnel(PersonnelDraft draft);

  /// 变更人员资料：不包含密码，也不改写密码。
  Future<Personnel> updatePersonnel({
    required String userId,
    required PersonnelDraft draft,
  });

  /// 离职：标记 `DISABLED` 并保留记录。
  Future<Personnel> disablePersonnel(String userId);

  /// 重置他人密码：独立授权动作，系统生成新密码并一次性交付。
  Future<OneTimeCredential> resetPersonnelPassword(String userId);
}

/// 未连接真实后端的默认实现 —— **显式失败**。
///
/// 业务契约缺失时页面必须如实报告不可用：不返回空列表、不返回演示数据、
/// 不伪造成功。测试替身只存在于 `test/`，不会成为生产回退路径。
class UnavailableAdminPersonnelRepository implements AdminPersonnelRepository {
  const UnavailableAdminPersonnelRepository();

  /// 所有方法共用的显式失败。
  static const PersonnelFailure failure = PersonnelFailure(
    PersonnelFailureKind.backendUnavailable,
  );

  @override
  Future<PersonnelSlice> listPersonnel({
    required PersonnelQuery query,
    required int offset,
    required int limit,
  }) async => throw failure;

  @override
  Future<Personnel> loadPersonnel(String userId) async => throw failure;

  @override
  Future<PersonnelCreation> createPersonnel(PersonnelDraft draft) async =>
      throw failure;

  @override
  Future<Personnel> updatePersonnel({
    required String userId,
    required PersonnelDraft draft,
  }) async => throw failure;

  @override
  Future<Personnel> disablePersonnel(String userId) async => throw failure;

  @override
  Future<OneTimeCredential> resetPersonnelPassword(String userId) async =>
      throw failure;
}

/// Independent lifecycle command; password reset is never part of reinstatement.
abstract interface class PersonnelReinstatementRepository {
  Future<Personnel> reinstatePersonnel(String userId);
}

/// A complete read-only directory for the independent root-identity section.
abstract interface class PersonnelRootDirectoryRepository {
  Future<List<Personnel>> loadRootPersonnel();
}
