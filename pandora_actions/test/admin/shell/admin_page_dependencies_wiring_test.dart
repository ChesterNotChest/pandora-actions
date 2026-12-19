import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/admin_app.dart';
import 'package:pandora_actions/admin/features/audit/audit_repository.dart';
import 'package:pandora_actions/admin/features/customer_import/api/admin_customer_import_repository.dart';
import 'package:pandora_actions/admin/features/customer_import/customer_import_page.dart';
import 'package:pandora_actions/admin/features/goal/goal_repository.dart';
import 'package:pandora_actions/admin/features/goal_archive/goal_archive_repository.dart';
import 'package:pandora_actions/admin/features/home/admin_home_models.dart';
import 'package:pandora_actions/admin/features/home/admin_home_repository.dart';
import 'package:pandora_actions/admin/features/organization/organization_repository.dart';
import 'package:pandora_actions/admin/features/personnel/personnel_repository.dart';
import 'package:pandora_actions/admin/shell/admin_page_dependencies.dart';

import '../../api_admin/support/test_admin_api.dart';
import 'support/admin_shell_test_support.dart';

class _DisposableDependencies extends AdminPageDependencies {
  _DisposableDependencies({super.customerImport})
    : super(
        home: _HomeRepository(),
        organization: const UnconnectedOrganizationRepository(),
        personnel: const UnavailableAdminPersonnelRepository(),
        goals: const UnavailableAdminGoalRepository(),
        goalArchive: const UnavailableGoalArchiveRepository(),
        audit: const UnavailableAdminAuditRepository(),
      );

  final ValueNotifier<bool> disposed = ValueNotifier<bool>(false);

  @override
  void dispose() {
    disposed.value = true;
  }
}

class _HomeRepository implements AdminHomeRepository {
  @override
  Future<int> readActiveHeadcount() async => 42;

  @override
  Future<int> readDepartmentCount() async => 3;

  @override
  Future<int> readTeamCount() async => 4;

  @override
  Future<int> readGoalCount() async => 5;

  @override
  Future<JournalWallRead> readJournalDailyCounts({
    required DateTime from,
    required DateTime to,
  }) async => JournalWallRead(from: from, to: to, days: const []);
}

void main() {
  testWidgets('客户导入生产页面绑定使用注入的导入端口', (tester) async {
    final backend = MockBackend();
    addTearDown(backend.api.close);
    final gateway = AdminCustomerImportRepository(backend.api);
    final dependencies = _DisposableDependencies(customerImport: gateway);
    await tester.pumpWidget(
      AdminApp(
        session: admittedSession(),
        dependencies: dependencies,
        initialLocation: '/customer-import',
      ),
    );
    await tester.pumpAndSettle();
    final page = tester.widget<CustomerImportPage>(
      find.byType(CustomerImportPage),
    );
    expect(page.gateway, same(gateway));
    expect(backend.requests, isEmpty);
    expect(find.text('选择 Excel'), findsOneWidget);
  });

  testWidgets('生产页面绑定从 AdminPageDependenciesScope 取得真实端口', (tester) async {
    final dependencies = AdminPageDependencies(
      home: _HomeRepository(),
      organization: const UnconnectedOrganizationRepository(),
      personnel: const UnavailableAdminPersonnelRepository(),
      goals: const UnavailableAdminGoalRepository(),
      goalArchive: const UnavailableGoalArchiveRepository(),
      audit: const UnavailableAdminAuditRepository(),
    );

    await tester.pumpWidget(
      AdminApp(
        session: admittedSession(),
        dependencies: dependencies,
        initialLocation: '/customer-import',
      ),
    );
    await tester.pumpAndSettle();

    // 只有页面真的拿到注入的计数端口，才会显示 42 而不是「暂不可用」。
    expect(find.text('42'), findsOneWidget);
    expect(find.textContaining('后端数据接口尚未接入'), findsNothing);
  });

  testWidgets('入口自建的依赖在 AdminApp dispose 时释放（关闭 BackendApi）', (tester) async {
    final dependencies = _DisposableDependencies();
    await tester.pumpWidget(
      AdminApp(
        session: admittedSession(),
        dependencies: dependencies,
        ownsDependencies: true,
      ),
    );
    await tester.pumpAndSettle();
    expect(dependencies.disposed.value, isFalse);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    expect(dependencies.disposed.value, isTrue);
  });
}
