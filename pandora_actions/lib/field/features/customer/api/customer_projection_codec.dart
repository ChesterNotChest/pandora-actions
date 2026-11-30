import '../customer_models.dart';

/// Decode the authorization-filtered payload returned by the generated API.
/// Keep original JSON key presence until the groups are decoded.
abstract final class CustomerProjectionCodec {
  static CustomerPage<T> page<T>(Object? payload, T Function(Object?) decode) {
    final data = _object(payload);
    final rawItems = data['items'];
    final page = _int(data, 'page');
    final size = _int(data, 'size');
    final total = _int(data, 'total');
    if (rawItems is! List || page < 0 || size < 1 || total < 0) {
      throw const FormatException('Invalid customer pagination');
    }
    return CustomerPage(
      items: List.unmodifiable(rawItems.map(decode)),
      page: page,
      size: size,
      total: total,
    );
  }

  static CustomerView customer(Object? payload) {
    final data = _object(payload);
    return CustomerView(
      id: _int(data, 'id'),
      name: _string(data, 'name'),
      type: switch (data['customerType']) {
        'ENTERPRISE' => CustomerType.enterprise,
        'ORDINARY' => CustomerType.ordinary,
        _ => throw const FormatException('Unknown customer type'),
      },
      contact: data.containsKey('contact')
          ? CustomerProjection(_contact(data['contact']))
          : null,
      address: _optionalTextProjection(data, 'address'),
      notes: _optionalTextProjection(data, 'notes'),
      membershipBenefits: data.containsKey('membershipBenefits')
          ? page(data['membershipBenefits'], benefit)
          : null,
      membershipContracts: data.containsKey('membershipContracts')
          ? page(data['membershipContracts'], contract)
          : null,
    );
  }

  static CustomerBenefit benefit(Object? payload) {
    final data = _object(payload);
    return (
      relationId: _int(data, 'relationId'),
      name: _string(data, 'name'),
      benefitsContent: _string(data, 'benefitsContent'),
      startsOn: _date(data, 'startsOn'),
      endsOn: _date(data, 'endsOn'),
    );
  }

  static CustomerContract contract(Object? payload) {
    final data = _object(payload);
    return (
      relationId: _int(data, 'relationId'),
      contractNo: _string(data, 'contractNo'),
      signedOn: _date(data, 'signedOn'),
    );
  }

  static MembershipDefinition membership(Object? payload) {
    final data = _object(payload);
    return (
      id: _int(data, 'id'),
      name: _string(data, 'name'),
      benefitsContent: _string(data, 'benefitsContent'),
    );
  }

  static ManagedCustomerMembership management(Object? payload) {
    final data = _object(payload);
    return (
      relationId: _int(data, 'relationId'),
      values: (
        membershipId: _int(data, 'membershipId'),
        contractNo: _string(data, 'contractNo'),
        signedOn: _date(data, 'signedOn'),
        startsOn: _date(data, 'startsOn'),
        endsOn: _date(data, 'endsOn'),
      ),
    );
  }

  static CustomerUser user(Object? payload) {
    final data = _object(payload);
    return (
      userId: _int(data, 'userId'),
      name: _optionalString(data, 'name'),
      access: CustomerUserAccess(
        canViewContact: _flag(data, 'canViewContact'),
        canViewAddress: _flag(data, 'canViewAddress'),
        canViewNotes: _flag(data, 'canViewNotes'),
        canViewMembership: _flag(data, 'canViewMembership'),
        canViewContract: _flag(data, 'canViewContract'),
      ),
    );
  }

  static bool _flag(Map<String, Object?> data, String field) {
    final value = data[field];
    if (value is bool) return value;
    throw FormatException('Invalid customer flag: $field');
  }

  static CustomerContact? _contact(Object? value) {
    if (value == null) return null;
    final contact = _object(value);
    return (
      contactName: _optionalString(contact, 'contactName'),
      contactPhone: _optionalString(contact, 'contactPhone'),
    );
  }

  static CustomerProjection<String?>? _optionalTextProjection(
    Map<String, Object?> data,
    String field,
  ) => data.containsKey(field)
      ? CustomerProjection(_optionalString(data, field))
      : null;

  static Map<String, Object?> _object(Object? value) {
    if (value is Map<String, Object?>) return value;
    throw const FormatException('Invalid customer payload');
  }

  static int _int(Map<String, Object?> data, String field) {
    final value = data[field];
    if (value is int) return value;
    throw FormatException('Invalid customer field: $field');
  }

  static String _string(Map<String, Object?> data, String field) =>
      _optionalString(data, field) ??
      (throw FormatException('Missing customer field: $field'));

  static String? _optionalString(Map<String, Object?> data, String field) {
    final value = data[field];
    if (value == null || value is String) return value as String?;
    throw FormatException('Invalid customer field: $field');
  }

  static DateTime _date(Map<String, Object?> data, String field) {
    final value = _string(data, field);
    final date = DateTime.tryParse(value);
    if (date == null || date.toIso8601String().split('T').first != value) {
      throw FormatException('Expected a calendar date: $field');
    }
    return date;
  }
}
