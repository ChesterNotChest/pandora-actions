/// A present projection may itself contain empty or nullable values.
final class CustomerProjection<T> {
  const CustomerProjection(this.value);

  final T value;
}

final class CustomerPage<T> {
  const CustomerPage({
    required this.items,
    required this.page,
    required this.size,
    required this.total,
  });

  final List<T> items;
  final int page;
  final int size;
  final int total;

  bool get hasMore => (page + 1) * size < total;
}

enum CustomerType { enterprise, ordinary }

typedef CustomerContact = ({String? contactName, String? contactPhone});
typedef CustomerBenefit = ({
  int relationId,
  String name,
  String benefitsContent,
  DateTime startsOn,
  DateTime endsOn,
});
typedef CustomerContract = ({
  int relationId,
  String contractNo,
  DateTime signedOn,
});
typedef MembershipDefinition = ({int id, String name, String benefitsContent});
typedef CustomerMembershipInput = ({
  int membershipId,
  String contractNo,
  DateTime signedOn,
  DateTime startsOn,
  DateTime endsOn,
});
typedef ManagedCustomerMembership = ({
  int relationId,
  CustomerMembershipInput values,
});

final class CustomerView {
  const CustomerView({
    required this.id,
    required this.name,
    required this.type,
    this.contact,
    this.address,
    this.notes,
    this.membershipBenefits,
    this.membershipContracts,
  });

  final int id;
  final String name;
  final CustomerType type;
  final CustomerProjection<CustomerContact?>? contact;
  final CustomerProjection<String?>? address;
  final CustomerProjection<String?>? notes;
  final CustomerPage<CustomerBenefit>? membershipBenefits;
  final CustomerPage<CustomerContract>? membershipContracts;
}

typedef CustomerInput = ({
  String name,
  CustomerType customerType,
  String? contactName,
  String? contactPhone,
  String? address,
  String? notes,
});

final class CustomerUserAccess {
  const CustomerUserAccess({
    this.canViewContact = false,
    this.canViewAddress = false,
    this.canViewNotes = false,
    this.canViewMembership = false,
    this.canViewContract = false,
  });

  final bool canViewContact;
  final bool canViewAddress;
  final bool canViewNotes;
  final bool canViewMembership;
  final bool canViewContract;
}

typedef CustomerUser = ({int userId, String? name, CustomerUserAccess access});

abstract final class CustomerFieldLimits {
  static const keyword = 128;
  static const name = 128;
  static const contactName = 64;
  static const contactPhone = 32;
  static const address = 512;
  static const notes = 2000;
  static const membershipName = 64;
  static const benefitsContent = 4000;
  static const contractNo = 64;

  static String? validationError(
    String value,
    int max, {
    bool required = false,
  }) {
    if (value.runes.length > max) return '最多输入 $max 个字符';
    if (required && value.trim().isEmpty) return '不能为空';
    return null;
  }
}
