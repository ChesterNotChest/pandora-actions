import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/audit/api/backend_audit_repository.dart';
import 'package:pandora_actions/admin/features/audit/audit_models.dart';

import '../support/test_admin_api.dart';

void main() {
  test('迁移审计保留未知生成枚举之外的动作和SYSTEM快照', () async {
    final backend = MockBackend();
    addTearDown(() => backend.api.close());
    backend.handler = (request) async {
      expect(request.url.path, '/api/audit-logs');
      expect(
        request.headers['Authorization'] ?? request.headers['authorization'],
        'Bearer test-token',
      );
      return ok({
        'page': 0,
        'size': 20,
        'total': 1,
        'last': true,
        'items': [
          {
            'id': 900,
            'occurredAt': '2026-11-22T00:00:00Z',
            'actorUserId': 0,
            'actorName': '数据迁移',
            'actorPosition': 'SYSTEM',
            'action': 'LEGACY_AFFILIATION_EXPORT',
            'targetType': 'DEPARTMENT',
            'targetId': 10,
            'relatedType': 'USER',
            'relatedId': 3,
            'success': true,
            'beforeJson': {'disabled': true, 'deptId': 10},
          },
        ],
      });
    };
    final repository = BackendAdminAuditRepository.shared(api: backend.api);
    final page = await repository.fetch(
      const AuditQuery(filters: AuditFilters()),
    );
    final entry = page.items.single;
    expect(entry.actorUserId, '0');
    expect(entry.actorName, '数据迁移');
    expect(entry.actorPosition, 'SYSTEM');
    expect(entry.actionCode, 'LEGACY_AFFILIATION_EXPORT');
    expect(entry.actionLabel, '组织归属迁移');
    expect(entry.beforeJson['disabled'], isTrue);
    expect(backend.requests, hasLength(1), reason: '不查人员当前身份改写历史');
  });
}
