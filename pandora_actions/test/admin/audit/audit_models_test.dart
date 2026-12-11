import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/audit/audit_models.dart';

void main() {
  test('CUSTOMER_IMPORT与历史会员标签', () {
    expect(AuditAction.labelOf('CUSTOMER_IMPORT'), '客户批量导入');
    expect(AuditAction.labelOf('MEMBERSHIP_CREATE'), '新增会员类型');
    expect(AuditAction.labelOf('CUSTOMER_MEMBERSHIP_REMOVE'), '移除客户会员');
  });
  test('CUSTOMER_MEMBERSHIP_ADD_REMOVE标签与旧合同动作不存在', () {
    expect(AuditAction.labelOf('CUSTOMER_MEMBERSHIP_ADD'), '新增客户会员');
    expect(AuditAction.labelOf('CUSTOMER_MEMBERSHIP_REMOVE'), '移除客户会员');
    expect(
      AuditAction.tryParse('CUSTOMER_MEMBERSHIP_ADD'),
      AuditAction.customerMembershipAdd,
    );
    expect(
      AuditAction.tryParse('CUSTOMER_MEMBERSHIP_REMOVE'),
      AuditAction.customerMembershipRemove,
    );
    expect(AuditAction.tryParse('CUSTOMER_MEMBERSHIP_CREATE'), isNull);
    expect(AuditAction.tryParse('CUSTOMER_MEMBERSHIP_UPDATE'), isNull);
    expect(AuditTargetType.tryParse('CUSTOMER_MEMBERSHIP'), isNull);
    expect(AuditAction.labelOf('USER_RESTORE'), '复职人员');
    expect(AuditAction.labelOf('UNKNOWN_ACTION'), '未知动作');
    expect(AuditTargetType.labelOf('CUSTOMER'), '客户');
    expect(AuditTargetType.labelOf('UNKNOWN_TARGET'), '未知目标');
  });
}
