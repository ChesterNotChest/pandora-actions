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

  Future<CustomerPage<ManagedCustomerMembership>> listCustomerMemberships(
    int customerId, {
    required int page,
    required int size,
  });
  Future<CustomerPage<CustomerBenefit>> listCustomerBenefits(
    int customerId, {
    required int page,
    required int size,
  });
  Future<CustomerPage<CustomerContract>> listCustomerContracts(
    int customerId, {
    required int page,
    required int size,
  });
  Future<void> saveCustomerMembership(
    int customerId,
    CustomerMembershipInput input, {
    int? relationId,
  });

  Future<CustomerPage<CustomerUser>> listCustomerUsers(
    int customerId, {
    required int page,
    required int size,
  });
  Future<void> setCustomerUser(
    int customerId,
    int userId,
    CustomerUserAccess access,
  );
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
