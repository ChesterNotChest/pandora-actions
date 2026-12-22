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
  int _directoryRevision = 0;

  @override
  int get directoryRevision => _directoryRevision;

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
  Future<CustomerDirectoryPage> listCustomerDirectory({
    required String keyword,
    required int page,
    required int size,
    String? customerType,
  }) => _decode(
    (client, auth) => client.apiCustomersDirectoryGet(
      authorization: auth,
      keyword: keyword,
      page: page,
      size: size,
      customerType: switch (customerType) {
        'PERSONAL' => enums.ApiCustomersDirectoryGetCustomerType.personal,
        'ENTERPRISE' => enums.ApiCustomersDirectoryGetCustomerType.enterprise,
        _ => null,
      },
    ),
    CustomerProjectionCodec.directory,
  );

  @override
  Future<CustomerPage<CustomerLiaison>> listCustomerLiaisons(
    int id, {
    required int page,
    required int size,
  }) => _decode(
    (client, auth) => client.apiCustomersIdLiaisonsGet(
      authorization: auth,
      id: id,
      page: page,
      size: size,
    ),
    (data) =>
        CustomerProjectionCodec.page(data, CustomerProjectionCodec.liaison),
  );

  @override
  Future<void> createCustomerLiaison(
    int id, {
    required DateTime liaisonAt,
    required String content,
  }) async {
    await _api.invoke(
      (client, auth) => client.apiCustomersIdLiaisonsPost(
        authorization: auth,
        id: id,
        body: api.CustomerLiaisonCreateRequest(
          liaisonAt: liaisonAt,
          content: content,
        ),
      ),
    );
  }

  @override
  Future<CustomerLiaison> loadCustomerLiaison(int customerId, int liaisonId) =>
      _decode(
        (client, auth) => client.apiCustomersIdLiaisonsLiaisonIdGet(
          authorization: auth,
          id: customerId,
          liaisonId: liaisonId,
        ),
        CustomerProjectionCodec.liaison,
      );

  @override
  Future<CustomerLiaisonLocation> locateCustomerLiaison(
    int customerId,
    int liaisonId, {
    int positionSize = 20,
  }) => _decode(
    (client, auth) => client.apiCustomersIdLiaisonsLiaisonIdGet(
      authorization: auth,
      id: customerId,
      liaisonId: liaisonId,
      positionSize: '$positionSize',
    ),
    CustomerProjectionCodec.locatedLiaison,
  );

  @override
  Future<CustomerLiaison> reviewCustomerLiaison(
    int customerId,
    int liaisonId, {
    required String decision,
    String? reviewComment,
  }) => _decode(
    (client, auth) => client.apiCustomersIdLiaisonsLiaisonIdReviewPost(
      authorization: auth,
      id: customerId,
      liaisonId: liaisonId,
      body: api.CustomerLiaisonReviewRequest(
        decision: decision == 'ACCEPT'
            ? enums.CustomerLiaisonReviewRequestDecision.accept
            : enums.CustomerLiaisonReviewRequestDecision.reject,
        reviewComment: reviewComment,
      ),
    ),
    CustomerProjectionCodec.liaison,
  );

  @override
  Future<CustomerPage<CustomerUser>> listCustomerUsers(
    int id, {
    required int page,
    required int size,
  }) => _decode(
    (client, auth) => client.apiCustomersIdUsersGet(
      authorization: auth,
      id: id,
      page: page,
      size: size,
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
          CustomerType.personal =>
            enums.CustomerCreateRequestCustomerType.personal,
        },
        contactName: _optional(input.contactName),
        contactPhone: _optional(input.contactPhone),
        address: _optional(input.address),
        notes: _optional(input.notes),
        membershipExpiresOn: input.membershipExpiresOn,
        benefitsReturnedAmount: _optional(input.benefitsReturnedAmount),
        activityParticipationCount: input.activityParticipationCount,
        noWinCount: input.noWinCount,
      ),
    ),
    CustomerProjectionCodec.customer,
  );

  @override
  Future<CustomerView> updateCustomer(int id, CustomerInput input) async {
    final customer = await _decode(
      (client, auth) => client.apiCustomersIdPatch(
        authorization: auth,
        id: id,
        body: CustomerUpdatePatch(
          name: input.name,
          customerType: switch (input.customerType) {
            CustomerType.enterprise =>
              enums.CustomerUpdateRequestCustomerType.enterprise,
            CustomerType.personal =>
              enums.CustomerUpdateRequestCustomerType.personal,
          },
          contactName: _optional(input.contactName),
          contactPhone: _optional(input.contactPhone),
          address: _optional(input.address),
          notes: _optional(input.notes),
          membershipExpiresOn: input.membershipExpiresOn,
          benefitsReturnedAmount: _optional(input.benefitsReturnedAmount),
          activityParticipationCount: input.activityParticipationCount,
          noWinCount: input.noWinCount,
          clearContactName:
              input.contactName != null && _optional(input.contactName) == null,
          clearContactPhone:
              input.contactPhone != null &&
              _optional(input.contactPhone) == null,
          clearAddress:
              input.address != null && _optional(input.address) == null,
          clearNotes: input.notes != null && _optional(input.notes) == null,
          clearMembershipExpiresOn: input.membershipExpiresOn == null,
          clearBenefitsReturnedAmount:
              input.benefitsReturnedAmount == null ||
              _optional(input.benefitsReturnedAmount) == null,
        ),
      ),
      CustomerProjectionCodec.customer,
    );
    _directoryRevision++;
    return customer;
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
          canViewActivityParticipationCount:
              access.canViewActivityParticipationCount,
          canViewNoWinCount: access.canViewNoWinCount,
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
          canViewActivityParticipationCount:
              access.canViewActivityParticipationCount,
          canViewNoWinCount: access.canViewNoWinCount,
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
