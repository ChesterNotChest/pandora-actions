import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/customer/api/customer_projection_codec.dart';
import 'package:pandora_actions/field/features/customer/customer_models.dart';

const _base = {'id': 9, 'name': '客户', 'customerType': 'ORDINARY'};

void main() {
  test('absent projections remain absent, including other membership data', () {
    final view = CustomerProjectionCodec.customer({
      ..._base,
      'address': null,
      'membershipContracts': {
        'items': [
          {'relationId': 3, 'contractNo': 'C-03', 'signedOn': '2026-11-29'},
        ],
        'page': 0,
        'size': 20,
        'total': 21,
      },
    });
    expect(view.type, CustomerType.ordinary);
    expect(view.contact, isNull);
    expect(view.address, isNotNull);
    expect(view.address!.value, isNull);
    expect(view.membershipBenefits, isNull);
    expect(view.membershipContracts!.items.single.contractNo, 'C-03');
    expect(view.membershipContracts!.hasMore, isTrue);
  });

  test('benefits-only response does not manufacture contracts', () {
    final view = CustomerProjectionCodec.customer({
      ..._base,
      'membershipBenefits': {'items': [], 'page': 0, 'size': 20, 'total': 0},
    });
    expect(view.membershipBenefits!.items, isEmpty);
    expect(view.membershipContracts, isNull);
  });

  test('unknown customer type fails rather than displaying the wrong type', () {
    expect(
      () =>
          CustomerProjectionCodec.customer({..._base, 'customerType': 'OTHER'}),
      throwsFormatException,
    );
  });
}
