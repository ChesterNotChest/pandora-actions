import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/organization/organization_models.dart';

void main() {
  test('全部已知职位可准入Web但不因此获得全局组织维护权限', () {
    for (final role in OrgPosition.values) {
      expect(role.canEnterAdminWorkspace, role != OrgPosition.unknown);
    }
    expect(OrgPosition.employee.isAdminLevel, isFalse);
    expect(OrgPosition.employee.canEnterAdminWorkspace, isTrue);
  });
}
