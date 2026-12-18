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

  static CustomerDirectoryPage directory(Object? payload) {
    final data = _object(payload);
    final rawSections = data['sections'];
    final result = page(data['result'], customer);
    if (rawSections is! List) {
      throw const FormatException('Invalid customer directory sections');
    }
    final sections = <CustomerDirectorySection>[];
    final keys = <String>{};
    var sum = 0;
    for (final raw in rawSections) {
      final section = _object(raw);
      final key = _string(section, 'key');
      if (!RegExp(r'^([A-Z]|#)$').hasMatch(key) || !keys.add(key)) {
        throw const FormatException('Invalid customer directory key');
      }
      final count = _int(section, 'count');
      final firstOffset = _int(section, 'firstOffset');
      if (count < 1 || firstOffset < 0) {
        throw const FormatException('Invalid customer directory section');
      }
      sum += count;
      sections.add(
        CustomerDirectorySection(
          key: key,
          count: count,
          firstOffset: firstOffset,
        ),
      );
    }
    if (sum != result.total) {
      throw const FormatException('Customer directory total mismatch');
    }
    return CustomerDirectoryPage(
      sections: List.unmodifiable(sections),
      result: result,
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
      membershipExpiresOn: data.containsKey('membershipExpiresOn')
          ? CustomerProjection(_optionalDate(data, 'membershipExpiresOn'))
          : null,
      benefitsReturnedAmount: data.containsKey('benefitsReturnedAmount')
          ? CustomerProjection(_optionalString(data, 'benefitsReturnedAmount'))
          : null,
      activityParticipationCount: data.containsKey('activityParticipationCount')
          ? CustomerProjection(_int(data, 'activityParticipationCount'))
          : null,
      noWinCount: data.containsKey('noWinCount')
          ? CustomerProjection(_int(data, 'noWinCount'))
          : null,
    );
  }

  static CustomerLiaison liaison(Object? payload) {
    final data = _object(payload);
    return (
      id: _int(data, 'id'),
      customerId: _int(data, 'customerId'),
      authorUserId: _int(data, 'authorUserId'),
      authorName: _string(data, 'authorName'),
      liaisonAt: _instant(data, 'liaisonAt'),
      content: _string(data, 'content'),
      status:
          CustomerLiaisonStatus.tryParse(_optionalString(data, 'status')) ??
          (throw const FormatException('Invalid customer liaison status')),
      reviewerUserId: _optionalInt(data, 'reviewerUserId'),
      reviewedAt: _optionalInstant(data, 'reviewedAt'),
      reviewComment: _optionalString(data, 'reviewComment'),
    );
  }

  static CustomerLiaisonLocation locatedLiaison(Object? payload) {
    final data = _object(payload);
    final positionPage = data.containsKey('positionPage')
        ? _int(data, 'positionPage')
        : null;
    final positionIndex = data.containsKey('positionIndex')
        ? _int(data, 'positionIndex')
        : null;
    if ((positionPage == null) != (positionIndex == null) ||
        (positionPage != null && (positionPage < 0 || positionIndex! < 0))) {
      throw const FormatException('Invalid customer liaison position');
    }
    return CustomerLiaisonLocation(
      liaison: liaison(payload),
      positionPage: positionPage,
      positionIndex: positionIndex,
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
        canViewActivityParticipationCount: _flag(
          data,
          'canViewActivityParticipationCount',
        ),
        canViewNoWinCount: _flag(data, 'canViewNoWinCount'),
      ),
      createdAt: _instant(data, 'createdAt'),
      revokeAt: _optionalInstant(data, 'revokeAt'),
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

  static int? _optionalInt(Map<String, Object?> data, String field) {
    final value = data[field];
    if (value == null || value is int) return value as int?;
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

  static DateTime? _optionalDate(Map<String, Object?> data, String field) {
    final value = _optionalString(data, field);
    if (value == null) return null;
    final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(value.trim());
    if (match == null) throw FormatException('Expected a date: $field');
    final year = int.parse(match.group(1)!);
    final month = int.parse(match.group(2)!);
    final day = int.parse(match.group(3)!);
    final date = DateTime.utc(year, month, day);
    if (date.year != year || date.month != month || date.day != day) {
      throw FormatException('Expected a date: $field');
    }
    return date;
  }

  static DateTime _instant(Map<String, Object?> data, String field) {
    final value = _string(data, field);
    final instant = DateTime.tryParse(value);
    if (instant == null) {
      throw FormatException('Expected an instant: $field');
    }
    return instant;
  }

  static DateTime? _optionalInstant(Map<String, Object?> data, String field) =>
      data[field] == null ? null : _instant(data, field);
}
