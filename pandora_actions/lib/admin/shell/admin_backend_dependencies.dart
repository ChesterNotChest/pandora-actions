import 'package:chopper/chopper.dart';
import 'package:flutter/foundation.dart' show Uint8List;

import '../../core/api/backend_api.dart';
import '../../core/api/generated/client_index.dart';
import '../../core/api/generated/openapi.swagger.dart' as gen;
import '../../core/errors/app_failure.dart';
import '../../core/runtime/runtime_scope.dart';
import '../features/api/admin_api.dart';
import '../features/api/admin_api_context.dart';
import '../features/audit/api/backend_audit_repository.dart';
import '../features/goal/api/backend_goal_repository.dart';
import '../features/goal_archive/api/backend_goal_archive_repository.dart';
import '../features/customer_import/api/admin_customer_import_repository.dart';
import '../features/home/api/backend_admin_home_repository.dart';
import '../features/organization/api/backend_organization_repository.dart';
import '../features/personnel/api/backend_employee_contract_repository.dart';
import '../features/personnel/api/backend_personnel_repository.dart';
import '../features/task_history/api/backend_task_history_repository.dart';
import 'admin_page_dependencies.dart';
import 'admin_setup_gate.dart';

/// 共享后端客户端与管理端真实端口的生产装配。
///
/// 只在入口运行时存在且配置了业务后端地址时创建；否则返回 null，页面保留
/// 各自「未连接」的显式失败默认实现，不伪造数据。
class AdminBackendDependencies {
  const AdminBackendDependencies._();

  static AdminPageDependencies? tryCreate(RuntimeHandle runtime) {
    if (runtime.info.apiBaseUrl == null) return null;
    BackendApi? backend;
    BackendAdminAuditRepository? audit;
    try {
      final activeBackend = BackendApi.fromRuntime(runtime);
      backend = activeBackend;
      AdminActor currentActor() {
        final user = runtime.session.state.session?.user;
        if (user == null) return const AdminActor.unknown();
        return AdminActor(
          userId: user.id,
          displayName: user.displayName.isEmpty
              ? user.username
              : user.displayName,
          positionName: user.positionName,
        );
      }

      String? currentUserId() => runtime.session.state.session?.user.id;
      final context = AdminApiContext(
        api: _BackendAdminApi(activeBackend),
        actorProvider: currentActor,
        cacheKey: currentUserId,
        businessTime: runtime.businessTime,
      );
      final auditRepository = BackendAdminAuditRepository.shared(
        api: context.api,
      );
      audit = auditRepository;
      return _RuntimeDependencies(
        backend: activeBackend,
        customerImport: AdminCustomerImportRepository(context.api),
        home: BackendAdminHomeRepository(context),
        organization: BackendOrganizationRepository(context),
        personnel: BackendAdminPersonnelRepository(context),
        goals: BackendAdminGoalRepository(context),
        goalArchive: BackendGoalArchiveRepository(context),
        audit: auditRepository,
        taskHistory: BackendTaskHistoryRepository(context.api),
        contracts: BackendEmployeeContractRepository(context),
        setup: _BackendAdminSetup(activeBackend, runtime),
        changeOwnPassword: (current, next) async {
          final token = runtime.session.state.session?.token;
          await activeBackend.invoke(
            (client, authorization) => client.apiProfilePasswordPut(
              authorization: authorization,
              body: gen.ChangePasswordRequest(
                currentPassword: current,
                newPassword: next,
              ),
            ),
          );
          if (token != null && runtime.session.state.session?.token == token) {
            await runtime.session.handleFailure(
              AppFailure.unauthorized(message: '密码已修改，请重新登录'),
              allowRefresh: false,
            );
          }
        },
      );
    } on Object {
      // 运行时尚未配置完整时失败关闭：页面走各自的显式不可用实现。
      audit?.close();
      backend?.close();
      return null;
    }
  }
}

class _RuntimeDependencies extends AdminPageDependencies {
  const _RuntimeDependencies({
    required this._backend,
    required super.home,
    required super.customerImport,
    required super.organization,
    required super.personnel,
    required super.goals,
    required super.goalArchive,
    required super.audit,
    required super.taskHistory,
    required super.contracts,
    required super.changeOwnPassword,
    required super.setup,
  });

  final BackendApi _backend;

  @override
  void dispose() {
    _backend.close();
    super.dispose();
  }
}

class _BackendAdminSetup implements AdminSetupPort {
  const _BackendAdminSetup(this.backend, this.runtime);

  final BackendApi backend;
  final RuntimeHandle runtime;

  @override
  Future<bool> pending() async {
    final result = await backend.invoke(
      (client, _) => client.apiAdminAuthSetupGet(),
    );
    if (result case {'pending': final bool pending}) return pending;
    throw AppFailure.malformedResponse(developerDetail: '管理员设置状态缺失');
  }

  @override
  Future<void> register(AdminSetupRegistration registration) async {
    await backend.invoke(
      (client, _) => client.apiAdminAuthSetupPost(
        body: gen.Registration(
          username: registration.username,
          realName: registration.realName,
          password: registration.password,
          email: registration.email,
          phone: registration.phone,
          setupCode: registration.setupCode,
        ),
      ),
    );
    if (runtime.session.state.session != null) {
      await runtime.session.handleFailure(
        AppFailure.unauthorized(message: '管理员注册完成，请使用新账号登录'),
        allowRefresh: false,
      );
    }
  }
}

/// 把共享 `BackendApi` 适配成管理端的最小请求边界。
///
/// 不复制任何 HTTP 细节：Bearer 注入、包体拆解、失败映射与 DTO→JSON 都由
/// 共享层完成。
class _BackendAdminApi implements AdminApi {
  const _BackendAdminApi(this._backend);

  final BackendApi _backend;

  @override
  String? get authorization => _backend.authorization;

  @override
  Future<dynamic> invoke(
    Future<Response<dynamic>> Function(Openapi client, String? authorization)
    request, {
    Duration? requestTimeout,
  }) => _backend.invoke(request, requestTimeout: requestTimeout);

  @override
  Future<Uint8List> fetchBinary(String path, {String? label}) =>
      _backend.fetchBinary(path, label: label ?? '文件');
}
