import 'customer_models.dart';

/// The generated API is wired here by the application composition root.
abstract interface class CustomerRepository {
  Future<CustomerPage<CustomerView>> listCustomers({
    required String keyword,
    required int page,
    required int size,
  });

  Future<CustomerDirectoryPage> listCustomerDirectory({
    required String keyword,
    required int page,
    required int size,
    String? customerType,
  });

  /// 同一登录会话内客户资料被成功修改的次数；详情返回据此判断是否刷新目录。
  int get directoryRevision;

  Future<CustomerView> loadCustomer(int id);
  Future<CustomerView> createCustomer(CustomerInput input);
  Future<CustomerView> updateCustomer(int id, CustomerInput input);

  Future<CustomerPage<CustomerLiaison>> listCustomerLiaisons(
    int customerId, {
    required int page,
    required int size,
  });

  /// 新增客户对接记录：作者由服务端按当前登录账号固定，客户端只传时间与正文。
  /// [liaisonAt] 为 UTC 瞬时（调用方先由业务墙钟换算），正文须已 trim。
  Future<void> createCustomerLiaison(
    int customerId, {
    required DateTime liaisonAt,
    required String content,
  });

  /// 通知/深链定位单条对接记录；不逐页扫描。
  Future<CustomerLiaison> loadCustomerLiaison(int customerId, int liaisonId);

  /// 带位置的单条定位：返回目标及当前用户可见分页中的页/下标。
  Future<CustomerLiaisonLocation> locateCustomerLiaison(
    int customerId,
    int liaisonId, {
    int positionSize = 20,
  });

  /// 创始人显式审核；[decision] 为 ACCEPT 或 REJECT。
  Future<CustomerLiaison> reviewCustomerLiaison(
    int customerId,
    int liaisonId, {
    required String decision,
    String? reviewComment,
  });

  /// 授权名单：只返回当前有效关系。
  Future<CustomerPage<CustomerUser>> listCustomerUsers(
    int customerId, {
    required int page,
    required int size,
  });

  /// 新增授权：走创建 POST，可携带收回时间（null 为长期有效）。
  /// 同组合已到期旧行由服务端同事务清旧建新，有效重复返回 409。
  Future<void> createCustomerUser(
    int customerId,
    int userId,
    CustomerUserAccess access, {
    DateTime? revokeAt,
  });

  /// 编辑有效现存行：只更新，不插入。revokeAt 三态：
  /// keepRevokeAt=true 缺键保持原值，否则按 revokeAt 值设置或显式 null 清空。
  /// 缺失或已到期返回 404，不恢复。
  Future<void> setCustomerUser(
    int customerId,
    int userId,
    CustomerUserAccess access, {
    required bool keepRevokeAt,
    DateTime? revokeAt,
  });

  /// 人工收回：按客户+人员组合物理删除现存关系（含已到期待清理行）。
  Future<void> removeCustomerUser(int customerId, int userId);

  Future<CustomerPage<CustomerView>> listTaskCandidates(
    int taskId, {
    required String keyword,
    required int page,
    required int size,
  });

  /// 创建任务前的候选；只按当前操作者本人有效 customer_user 授权取数。
  Future<CustomerPage<CustomerView>> listTaskCreateCandidates({
    required String keyword,
    required int page,
    required int size,
  });
  Future<CustomerPage<CustomerView>> listTaskCustomers(
    int taskId, {
    required int page,
    required int size,
  });
  Future<void> bindTaskCustomer(int taskId, int customerId);
  Future<void> unbindTaskCustomer(int taskId, int customerId);
}
