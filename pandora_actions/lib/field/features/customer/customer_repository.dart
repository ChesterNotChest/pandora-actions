import 'customer_models.dart';

/// The generated API is wired here by the application composition root.
abstract interface class CustomerRepository {
  Future<CustomerPage<CustomerView>> listCustomers({
    required String keyword,
    required int page,
    required int size,
  });

  Future<CustomerView> loadCustomer(int id);
  Future<CustomerView> createCustomer(CustomerInput input);
  Future<CustomerView> updateCustomer(int id, CustomerInput input);

  Future<CustomerPage<MembershipDefinition>> listMemberships({
    required int page,
    required int size,
  });
  Future<void> saveMembership({
    int? id,
    required String name,
    required String benefitsContent,
  });

  Future<CustomerPage<CustomerBenefit>> listCustomerBenefits(
    int customerId, {
    required int page,
    required int size,
  });
  Future<void> addCustomerMembership(int customerId, int membershipId);
  Future<void> removeCustomerMembership(int customerId, int membershipId);

  /// 授权名单；includeInactive=true 时返回有效、人工撤销与已到期待清理三类。
  Future<CustomerPage<CustomerUser>> listCustomerUsers(
    int customerId, {
    required int page,
    required int size,
    bool includeInactive = false,
  });

  /// 新增授权：尚无关系的员工走创建 POST，可携带收回时间（null 为长期有效）。
  Future<void> createCustomerUser(
    int customerId,
    int userId,
    CustomerUserAccess access, {
    DateTime? revokeAt,
  });

  /// 编辑已有行：只更新，不重复创建。revokeAt 三态：
  /// keepRevokeAt=true 缺键保持原值，否则按 revokeAt 值设置或显式 null 清空。
  Future<void> setCustomerUser(
    int customerId,
    int userId,
    CustomerUserAccess access, {
    required bool keepRevokeAt,
    DateTime? revokeAt,
  });

  /// 显式重授仍存在的行：清除人工撤销并按本次内容与收回时间生效。
  Future<void> regrantCustomerUser(
    int customerId,
    int userId,
    CustomerUserAccess access, {
    required bool keepRevokeAt,
    DateTime? revokeAt,
  });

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
