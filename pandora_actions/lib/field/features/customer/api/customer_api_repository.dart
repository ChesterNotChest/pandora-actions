import 'dart:convert';

import 'package:chopper/chopper.dart';
import 'package:pandora_actions/core/api/customer_update_patch.dart';
import 'package:pandora_actions/core/api/customer_user_write_patch.dart';
import 'package:pandora_actions/core/api/generated/openapi.enums.swagger.dart'
    as enums;
import 'package:pandora_actions/core/api/generated/openapi.swagger.dart' as api;
import 'package:pandora_actions/core/errors/app_failure.dart';

import '../../../api/field_api.dart';
import '../customer_models.dart';
import '../customer_repository.dart';
import 'customer_projection_codec.dart';

final class CustomerApiRepository implements CustomerRepository {
  CustomerApiRepository(this._api);

  final FieldApi _api;

  Future<T> _decode<T>(
    Future<Response<dynamic>> Function(api.Openapi, String?) request,
    T Function(Object?) decode,
  ) async {
    try {
      final data = await _api.invoke((client, auth) async {
        final response = await request(client, auth);
        if (!response.isSuccessful) return response;
        // Generated DTOs fill omitted groups with null. Decode the original
        // envelope so an omitted group can never become a visible empty one.
        try {
          return response.copyWith<dynamic>(
            body: jsonDecode(utf8.decode(response.bodyBytes)),
          );
        } on FormatException catch (error) {
          throw AppFailure.malformedResponse(cause: error);
        }
      });
      return decode(data);
    } on FormatException catch (error) {
      throw AppFailure.malformedResponse(cause: error);
    }
  }

  @override
  Future<CustomerPage<CustomerView>> listCustomers({
    required String keyword,
    required int page,
    required int size,
  }) => _decode(
    (client, auth) => client.apiCustomersGet(
      authorization: auth,
      keyword: keyword,
      page: page,
      size: size,
    ),
    (data) =>
        CustomerProjectionCodec.page(data, CustomerProjectionCodec.customer),
  );

  @override
  Future<CustomerPage<MembershipDefinition>> listMemberships({
    required int page,
    required int size,
  }) => _decode(
    (client, auth) =>
        client.apiMembershipsGet(authorization: auth, page: page, size: size),
    (data) =>
        CustomerProjectionCodec.page(data, CustomerProjectionCodec.membership),
  );

  @override
  Future<CustomerPage<CustomerBenefit>> listCustomerBenefits(
    int id, {
    required int page,
    required int size,
  }) => _decode(
    (client, auth) => client.apiCustomersIdMembershipsGet(
      authorization: auth,
      id: id,
      page: page,
      size: size,
    ),
    (data) =>
        CustomerProjectionCodec.page(data, CustomerProjectionCodec.benefit),
  );

  @override
  Future<void> addCustomerMembership(int id, int membershipId) async {
    await _api.invoke(
      (client, auth) => client.apiCustomersIdMembershipsMembershipIdPut(
        authorization: auth,
        id: id,
        membershipId: membershipId,
      ),
    );
  }

  @override
  Future<void> removeCustomerMembership(int id, int membershipId) async {
    await _api.invoke(
      (client, auth) => client.apiCustomersIdMembershipsMembershipIdDelete(
        authorization: auth,
        id: id,
        membershipId: membershipId,
      ),
    );
  }

  @override
  Future<CustomerPage<CustomerUser>> listCustomerUsers(
    int id, {
    required int page,
    required int size,
    bool includeInactive = false,
  }) => _decode(
    (client, auth) => client.apiCustomersIdUsersGet(
      authorization: auth,
      id: id,
      page: page,
      size: size,
      includeInactive: includeInactive,
    ),
    (data) => CustomerProjectionCodec.page(data, CustomerProjectionCodec.user),
  );

  @override
  Future<CustomerPage<CustomerView>> listTaskCandidates(
    int taskId, {
    required String keyword,
    required int page,
    required int size,
  }) => _decode(
    (client, auth) => client.apiCustomersTaskCandidatesGet(
      authorization: auth,
      taskId: taskId,
      keyword: keyword,
      page: page,
      size: size,
    ),
    (data) =>
        CustomerProjectionCodec.page(data, CustomerProjectionCodec.customer),
  );

  @override
  Future<CustomerPage<CustomerView>> listTaskCreateCandidates({
    required String keyword,
    required int page,
    required int size,
  }) => _decode(
    (client, auth) => client.apiCustomersTaskCreateCandidatesGet(
      authorization: auth,
      keyword: keyword,
      page: page,
      size: size,
    ),
    (data) =>
        CustomerProjectionCodec.page(data, CustomerProjectionCodec.customer),
  );

  @override
  Future<CustomerPage<CustomerView>> listTaskCustomers(
    int taskId, {
    required int page,
    required int size,
  }) => _decode(
    (client, auth) => client.apiTasksTaskIdCustomersGet(
      authorization: auth,
      taskId: taskId,
      page: page,
      size: size,
    ),
    (data) =>
        CustomerProjectionCodec.page(data, CustomerProjectionCodec.customer),
  );

  @override
  Future<CustomerView> loadCustomer(int id) => _decode(
    (client, auth) => client.apiCustomersIdGet(authorization: auth, id: id),
    CustomerProjectionCodec.customer,
  );

  static String? _optional(String? value) =>
      value == null || value.trim().isEmpty ? null : value.trim();

  @override
  Future<CustomerView> createCustomer(CustomerInput input) => _decode(
    (client, auth) => client.apiCustomersPost(
      authorization: auth,
      body: api.CustomerCreateRequest(
        name: input.name,
        customerType: switch (input.customerType) {
          CustomerType.enterprise =>
            enums.CustomerCreateRequestCustomerType.enterprise,
          CustomerType.ordinary =>
            enums.CustomerCreateRequestCustomerType.ordinary,
        },
        contactName: _optional(input.contactName),
        contactPhone: _optional(input.contactPhone),
        address: _optional(input.address),
        notes: _optional(input.notes),
      ),
    ),
    CustomerProjectionCodec.customer,
  );

  @override
  Future<CustomerView> updateCustomer(int id, CustomerInput input) => _decode(
    (client, auth) => client.apiCustomersIdPatch(
      authorization: auth,
      id: id,
      body: CustomerUpdatePatch(
        name: input.name,
        customerType: switch (input.customerType) {
          CustomerType.enterprise =>
            enums.CustomerUpdateRequestCustomerType.enterprise,
          CustomerType.ordinary =>
            enums.CustomerUpdateRequestCustomerType.ordinary,
        },
        contactName: _optional(input.contactName),
        contactPhone: _optional(input.contactPhone),
        address: _optional(input.address),
        notes: _optional(input.notes),
        clearContactName:
            input.contactName != null && _optional(input.contactName) == null,
        clearContactPhone:
            input.contactPhone != null && _optional(input.contactPhone) == null,
        clearAddress: input.address != null && _optional(input.address) == null,
        clearNotes: input.notes != null && _optional(input.notes) == null,
      ),
    ),
    CustomerProjectionCodec.customer,
  );

  @override
  Future<void> saveMembership({
    int? id,
    required String name,
    required String benefitsContent,
  }) async {
    final body = api.MembershipWriteRequest(
      name: name,
      benefitsContent: benefitsContent,
    );
    await _api.invoke(
      (client, auth) => id == null
          ? client.apiMembershipsPost(authorization: auth, body: body)
          : client.apiMembershipsIdPatch(
              authorization: auth,
              id: id,
              body: body,
            ),
    );
  }

  @override
  Future<void> createCustomerUser(
    int id,
    int userId,
    CustomerUserAccess access, {
    DateTime? revokeAt,
  }) async {
    await _api.invoke(
      (client, auth) => client.apiCustomersIdUsersPost(
        authorization: auth,
        id: id,
        body: api.CustomerUserCreateRequest(
          userId: userId,
          canViewContact: access.canViewContact,
          canViewAddress: access.canViewAddress,
          canViewNotes: access.canViewNotes,
          canViewMembership: access.canViewMembership,
          revokeAt: revokeAt,
        ),
      ),
    );
  }

  @override
  Future<void> setCustomerUser(
    int id,
    int userId,
    CustomerUserAccess access, {
    required bool keepRevokeAt,
    DateTime? revokeAt,
  }) async {
    await _api.invoke(
      (client, auth) => client.apiCustomersIdUsersUserIdPut(
        authorization: auth,
        id: id,
        userId: userId,
        body: CustomerUserWritePatch(
          canViewContact: access.canViewContact,
          canViewAddress: access.canViewAddress,
          canViewNotes: access.canViewNotes,
          canViewMembership: access.canViewMembership,
          keepRevokeAt: keepRevokeAt,
          revokeAt: revokeAt,
        ),
      ),
    );
  }

  @override
  Future<void> regrantCustomerUser(
    int id,
    int userId,
    CustomerUserAccess access, {
    required bool keepRevokeAt,
    DateTime? revokeAt,
  }) async {
    await _api.invoke(
      (client, auth) => client.apiCustomersIdUsersUserIdRegrantPost(
        authorization: auth,
        id: id,
        userId: userId,
        body: CustomerUserWritePatch(
          canViewContact: access.canViewContact,
          canViewAddress: access.canViewAddress,
          canViewNotes: access.canViewNotes,
          canViewMembership: access.canViewMembership,
          keepRevokeAt: keepRevokeAt,
          revokeAt: revokeAt,
        ),
      ),
    );
  }

  @override
  Future<void> removeCustomerUser(int id, int userId) async {
    await _api.invoke(
      (client, auth) => client.apiCustomersIdUsersUserIdDelete(
        authorization: auth,
        id: id,
        userId: userId,
      ),
    );
  }

  @override
  Future<void> bindTaskCustomer(int taskId, int customerId) async {
    await _api.invoke(
      (client, auth) => client.apiTasksTaskIdCustomersCustomerIdPut(
        authorization: auth,
        taskId: taskId,
        customerId: customerId,
      ),
    );
  }

  @override
  Future<void> unbindTaskCustomer(int taskId, int customerId) async {
    await _api.invoke(
      (client, auth) => client.apiTasksTaskIdCustomersCustomerIdDelete(
        authorization: auth,
        taskId: taskId,
        customerId: customerId,
      ),
    );
  }
}
