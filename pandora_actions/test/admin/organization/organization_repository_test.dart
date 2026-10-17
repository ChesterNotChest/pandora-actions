import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/organization/organization_drafts.dart';
import 'package:pandora_actions/admin/features/organization/organization_failure.dart';
import 'package:pandora_actions/admin/features/organization/organization_repository.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';

import 'organization_test_support.dart';

/// 应用层端口的默认实现、共享失败类型对齐与失败语义：
/// 业务 OpenAPI 为空时，读取与维护都必须**真实失败**，不得返回空成功或假数据；
/// 给用户的失败说明必须是普通说法，实现细节只留在诊断字段。
void main() {
  const repository = UnconnectedOrganizationRepository();

  group('UnconnectedOrganizationRepository', () {
    test('读取抛 backendUnavailable，不返回空组织树', () async {
      await expectLater(
        repository.loadOverview(),
        throwsA(
          isA<AppFailure>().having(
            (failure) => failure.kind,
            'kind',
            FailureKind.backendUnavailable,
          ),
        ),
      );
    });

    test('全部维护方法真实失败，不产生任何写入', () async {
      final List<Future<void> Function()> actions = <Future<void> Function()>[
        () => repository.createDepartment(
          const NewDepartmentDraft(name: '研发部', leaderUserId: 'u1'),
        ),
        () => repository.updateDepartment(
          const DepartmentUpdateDraft(
            departmentId: 'd1',
            name: '研发部',
            leaderUserId: 'u1',
          ),
        ),
        () => repository.deleteDepartment(
          const DepartmentDeletion(departmentId: 'd1'),
        ),
        () => repository.createTeam(
          const NewTeamDraft(
            departmentId: 'd1',
            name: 'A 组',
            leaderUserId: 'u1',
          ),
        ),
        () => repository.assignTeamLeader(
          const LeaderAssignment(teamId: 't1', leaderUserId: 'u1'),
        ),
        () => repository.addTeamMember(
          const MemberAddition(teamId: 't1', userId: 'u1'),
        ),
        () => repository.removeTeamMember(
          const MemberRemoval(teamId: 't1', userId: 'u1'),
        ),
      ];
      for (final action in actions) {
        await expectLater(
          action(),
          throwsA(
            isA<AppFailure>().having(
              (failure) => failure.kind,
              'kind',
              FailureKind.backendUnavailable,
            ),
          ),
        );
      }
    });

    test('失败说明是普通用户说法：讲清不可用与下一步，不暴露内部契约或接入方式', () async {
      try {
        await repository.loadOverview();
        fail('未连接适配器必须抛出失败');
      } on AppFailure catch (failure) {
        expect(failure.kind, FailureKind.backendUnavailable);
        expect(failure.requiresReauthentication, isFalse);
        expect(failure.blocksAdminWorkspace, isFalse);
        expect(OrganizationFailures.isAccessDenied(failure), isFalse);
        expect(failure.isRetryable, isTrue);

        // 产品文案：普通说法，说清「暂时不可用、稍后重试」。
        expect(
          failure.userMessage,
          OrganizationFailures.backendUnavailableMessage,
        );
        expect(failure.userMessage, contains('组织数据暂时不可用'));
        expect(failure.userMessage, contains('稍后重试'));

        // 不泄漏内部异常、接口契约、端点、适配器或接入方式。
        for (final String leaked in kImplementationTerms) {
          expect(
            failure.userMessage,
            isNot(contains(leaked)),
            reason: '用户可见说明不得出现「$leaked」',
          );
          expect(
            failure.message,
            isNot(contains(leaked)),
            reason: 'AppFailure.message 就是产品文案，不得出现「$leaked」',
          );
        }

        // 真实原因仍可诊断，但只留在 developerDetail。
        expect(failure.developerDetail, contains('OpenAPI'));
        expect(
          failure.diagnostic,
          contains('OpenAPI'),
          reason: '诊断串保留原因，便于定位而无需回显给用户',
        );
      }
    });

    test('依赖说明仅供诊断与覆盖记录，并如实描述未完成状态', () {
      expect(
        UnconnectedOrganizationRepository.dependencyNote,
        contains('OpenAPI'),
      );
      expect(
        UnconnectedOrganizationRepository.dependencyNote,
        contains('尚未接入'),
      );
    });
  });

  group('组织模块错误码与共享失败类型的对齐', () {
    test('后端稳定错误码映射到共享失败类别', () {
      expect(
        OrganizationFailures.kindOfBackendCode('VALIDATION_FAILED'),
        FailureKind.validation,
      );
      expect(
        OrganizationFailures.kindOfBackendCode('FORBIDDEN'),
        FailureKind.forbidden,
      );
      expect(
        OrganizationFailures.kindOfBackendCode('NOT_FOUND'),
        FailureKind.notFound,
      );
      expect(
        OrganizationFailures.kindOfBackendCode('STATE_CONFLICT'),
        FailureKind.conflict,
      );
      expect(
        OrganizationFailures.kindOfBackendCode('RATE_LIMITED'),
        FailureKind.rateLimited,
      );
      expect(
        OrganizationFailures.kindOfBackendCode('UNAUTHENTICATED'),
        FailureKind.unauthorized,
      );
      expect(
        OrganizationFailures.kindOfBackendCode('INTERNAL_ERROR'),
        FailureKind.server,
      );
    });

    test('无法识别的错误码不猜测，也不当作成功', () {
      final failure = OrganizationFailures.fromBackendCode('SOMETHING_ELSE');
      expect(failure.kind, FailureKind.unknown);
      expect(failure.userMessage, isNotEmpty);
    });

    test('适配器构造的失败保留后端错误码与字段定位', () {
      final failure = OrganizationFailures.fromBackendCode(
        'VALIDATION_FAILED',
        message: '所属部门缺失',
        fieldName: 'departmentId',
      );
      expect(failure.code, 'VALIDATION_FAILED');
      expect(failure.fieldName, 'departmentId');
      expect(OrganizationFailures.fieldErrorsOf(failure), <String, String>{
        'departmentId': '所属部门缺失',
      });
    });

    test('无字段的失败不产生字段错误', () {
      final failure = OrganizationFailures.fromBackendCode('INTERNAL_ERROR');
      expect(OrganizationFailures.fieldErrorsOf(failure), isEmpty);
    });

    test('已认证但无权限与管理端准入被拒都按无权限呈现', () {
      expect(
        OrganizationFailures.isAccessDenied(
          const AppFailure(FailureKind.forbidden, message: '无权限'),
        ),
        isTrue,
      );
      expect(
        OrganizationFailures.isAccessDenied(AppFailure.admissionDenied()),
        isTrue,
      );
      expect(
        OrganizationFailures.isAccessDenied(
          const AppFailure(FailureKind.validation, message: '校验失败'),
        ),
        isFalse,
      );
    });

    test('只有凭据失效与管理端准入被拒需要会话层处理', () {
      expect(
        OrganizationFailures.requiresSessionHandling(
          AppFailure.unauthorized(message: '凭据失效'),
        ),
        isTrue,
      );
      expect(
        OrganizationFailures.requiresSessionHandling(
          AppFailure.admissionDenied(),
        ),
        isTrue,
      );
      expect(
        OrganizationFailures.requiresSessionHandling(
          const AppFailure(FailureKind.forbidden, message: '无权限'),
        ),
        isFalse,
        reason: '普通业务权限不足不得触发管理端退出',
      );
      expect(
        OrganizationFailures.requiresSessionHandling(
          const AppFailure(FailureKind.server, message: '服务端失败'),
        ),
        isFalse,
      );
    });
  });
}
