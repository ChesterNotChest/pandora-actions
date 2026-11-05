package com.pandora.server.services;

import com.pandora.server.ports.UserLifecycleLockPort;
import com.pandora.server.repositories.UserTeamRepository;
import com.pandora.server.requests.PageResult;
import com.pandora.server.requests.UserTeamRelationResponse;
import com.pandora.server.schema.PermissionOperation;
import com.pandora.server.schema.PermissionResource;
import com.pandora.server.schema.AuditAction;
import com.pandora.server.schema.AuditRelatedType;
import com.pandora.server.schema.AuditTargetType;
import com.pandora.server.schema.RecordStatus;
import com.pandora.server.schema.UserTeam;
import com.pandora.server.services.PermissionEvaluator.ResourceFacts;
import com.pandora.server.services.PermissionEvaluator.UserFact;
import com.pandora.server.services.UserTeamPermission.BaseAccess;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Isolation;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
import java.util.Objects;

/**
 * 用户—团队关系模块的门面：团队成员关系的双向读取与维护。
 *
 * <p>维护资格由 {@link UserTeamPermission} 判定（矩阵团队增改列 + 组织边界），
 * 用户与团队的存在性、团队负责人与所属部门由 {@link OrganizationFacts} 提供。
 * 后者的生产实现读取真实用户、团队与用户—部门模块，不再由部署配置驱动。
 *
 * <p>三条不变量：
 * <ol>
 *   <li><b>成员必须归属团队所属部门。</b>不满足时 {@code VALIDATION_FAILED}，
 *       不自动补建用户—部门关系 —— 补建会把一次失败伪装成成功，并让部门归属
 *       在无人察觉时变化。</li>
 *   <li><b>新增成员受职位上限约束。</b>目标不得为管理员、创始人或部门老总；
 *       移除不套用该上限，历史高位关系仍可清理。</li>
 *   <li><b>维护成员不授予其它权限。</b>不改变用户资料、任务或审核的任何判定，
 *       也不因此扩大操作者的可见范围。</li>
 * </ol>
 *
 * <p><b>手动</b>移除成员关系只按「用户 id、团队 id」物理删除目标关系行；团队停用、
 * 部门不可见或用户失权的自动级联则复用 {@code disabled} 置失效并保留行。读取与
 * 手动移除均把 {@code disabled} 行视为不存在，新增时仍按既有 upsert 恢复。
 *
 * <p>见 openspec/specs/backend--user-team/spec.md 与
 * openspec/specs/frontend--admin-organization/spec.md。
 */
@Service
public class UserTeamService {

    private final UserTeamRepository repository;
    private final OrganizationFacts organizationFacts;
    private final UserTeamPermission permission;
    private final DepartmentService departments;
    private final UserDepartmentService userDepartments;
    private final PermissionService permissions;
    private final UserLifecycleLockPort userLifecycleLock;

    private final AdminAuditRecorder audit;

    /** 既有直接构造测试兼容；生产装配使用带审计的构造器。 */
    @Deprecated
    public UserTeamService(UserTeamRepository repository,
                           OrganizationFacts organizationFacts,
                           UserTeamPermission permission,
                           DepartmentService departments,
                           UserDepartmentService userDepartments,
                           PermissionService permissions,
                           UserLifecycleLockPort userLifecycleLock) {
        this(repository, organizationFacts, permission, departments, userDepartments, permissions,
                userLifecycleLock, AdminAuditRecorder.NOOP);
    }

    @Autowired
    public UserTeamService(UserTeamRepository repository,
                           OrganizationFacts organizationFacts,
                           UserTeamPermission permission,
                           DepartmentService departments,
                           UserDepartmentService userDepartments,
                           PermissionService permissions,
                           UserLifecycleLockPort userLifecycleLock,
                           AdminAuditRecorder audit) {
        this.repository = repository;
        this.organizationFacts = organizationFacts;
        this.permission = permission;
        this.departments = departments;
        this.userDepartments = userDepartments;
        this.permissions = permissions;
        this.userLifecycleLock = userLifecycleLock;
        this.audit = audit;
    }

    // ── 维护 ─────────────────────────────────────────────────────

    /**
     * 为团队新增一名成员。
     *
     * <p>重复提交同一对标识保持成功幂等：不新增第二条关系，也不返回状态冲突。
     * 手动移除会物理删除关系行，故移除后再次新增会新建一行；端点停用或失权级联留下的
     * {@code disabled} 行由 upsert 原地恢复，不新增第二行。
     */
    @Transactional(isolation = Isolation.READ_COMMITTED)
    public UserTeamRelationResponse addMember(long actorId, int teamId, long userId) {
        AuditEvent failure = AuditEvent.failure(actorId, AuditAction.TEAM_MEMBER_ADD,
                AuditTargetType.TEAM, (long) teamId, AuditRelatedType.USER, userId,
                AuditSnapshot.empty());
        try {
            BaseAccess access = requireBaseAccess(actorId);
            // 基准授权不依赖目标；先锁目标用户，再以标量定位团队并锁部门，禁止先部门再用户。
            // 锁前不能载入 Team 实体：一旦进入一级缓存，等锁期间提交的负责人变更会被旧对象遮住。
            userLifecycleLock.lock(userId);
            OrganizationFacts.TeamLocation location = requireTeamForWrite(teamId, access);
            Integer departmentId = location.departmentId();
            if (departmentId == null) {
                throw ApiException.validation("teamId", "团队未归属部门，无法维护成员关系");
            }
            departments.lockEnabledDepartment(departmentId);

            // 锁后重新读取当前团队，确认它仍有效且仍在刚锁定的部门；这一步仍是标量查询，
            // 不碰一级缓存。随后 requireMaintainer 才首次载入 Team 实体，按当前负责人授权。
            OrganizationFacts.TeamLocation locked = organizationFacts.teamLocation(teamId)
                    .orElseThrow(() -> targetDependentNotFound(access));
            if (!Objects.equals(locked.departmentId(), departmentId)) {
                throw ApiException.forbidden();
            }
            requireMaintainer(actorId, teamId);
            PermissionEvaluator.UserFact target = organizationFacts.findUserFact(userId)
                    .orElseThrow(ApiException::userNotFound);
            if (!OrganizationPositionLimits.allowsTeamMember(target.role())) {
                throw ApiException.validation("userId", "目标用户职位高于团队层级");
            }
            if (!userDepartments.lockActiveMembership(userId, departmentId)) {
                throw ApiException.validation("userId", "用户不归属团队所属部门");
            }

            // 一条 upsert 完成新增或复活：并发重复提交不会撞唯一键冒成 500，
            // 重复提交按规格保持成功幂等。
            boolean alreadySelected = repository.findByUserIdAndTeamId(userId, teamId)
                    .map(relation -> !relation.isDisabled()).orElse(false);
            repository.upsert(userId, teamId);
            audit.record(actorId, AuditAction.TEAM_MEMBER_ADD,
                    (long) teamId, AuditRelatedType.USER, userId,
                    AuditSnapshots.membership("TEAM", teamId, userId, "MEMBER")
                            .put("selected", alreadySelected),
                    AuditSnapshots.membership("TEAM", teamId, userId, "MEMBER")
                            .put("selected", true));
            return new UserTeamRelationResponse(userId, teamId);
        } catch (RuntimeException ex) {
            audit.failure(failure, ex);
            throw ex;
        }
    }

    /**
     * 移除一名团队成员。
     *
     * <p>按「用户 id、团队 id」在单次原子删除中物理移除有效关系行，并以影响行数判定
     * 该关系是否存在；不存在（含重复移除）返回 {@code NOT_FOUND}。只删除目标关系，
     * 不删除用户、团队或该用户的其它团队归属。历史 {@code disabled} 行不视为有效关系，
     * 不在本次删除范围内。
     */
    @Transactional
    public void removeMember(long actorId, int teamId, long userId) {
        AuditEvent failure = AuditEvent.failure(actorId, AuditAction.TEAM_MEMBER_REMOVE,
                AuditTargetType.TEAM, (long) teamId, AuditRelatedType.USER, userId,
                AuditSnapshot.empty());
        try {
            BaseAccess access = requireBaseAccess(actorId);
            requireTeamForWrite(teamId, access);
            requireMaintainer(actorId, teamId);
            int removed = repository.deleteActiveByUserIdAndTeamId(userId, teamId);
            if (removed == 0) {
                throw ApiException.userTeamRelationNotFound();
            }
            audit.record(actorId, AuditAction.TEAM_MEMBER_REMOVE,
                    (long) teamId, AuditRelatedType.USER, userId,
                    AuditSnapshots.membership("TEAM", teamId, userId, "MEMBER")
                            .put("selected", true),
                    AuditSnapshots.membership("TEAM", teamId, userId, "MEMBER")
                            .put("selected", false));
        } catch (RuntimeException ex) {
            audit.failure(failure, ex);
            throw ex;
        }
    }

    // ── 读取 ─────────────────────────────────────────────────────

    /**
     * 按团队读取成员关系，分页。
     *
     * <p>读取资格由权威矩阵的 {@code team:view} 判定；已认证在职用户在矩阵放行后
     * 可读取有效组织关系。读取 SHALL NOT 授予维护资格，也不把「查看」当作「增改」。
     * 停用团队或停用部门下的关系不返回。
     */
    @Transactional(readOnly = true)
    public PageResult<UserTeamRelationResponse> membersOfTeam(
            UserFact actor, int teamId, int page, int size) {
        Paging.requireValid(page, size);
        permissions.require(actor, PermissionOperation.view, PermissionResource.team, noFacts());
        requireTeam(teamId);
        Page<UserTeam> found = repository.findReadableByTeamIdOrderByIdAsc(
                teamId, RecordStatus.ENABLED, PageRequest.of(page, size));
        return toPage(found, page, size);
    }

    /**
     * 按用户读取团队归属，分页。
     *
     * <p>与 {@link #membersOfTeam} 是同一关系的两个方向：两向结果对同一条关系必须一致，
     * 不为查询方向改变归属事实。读取同样执行 {@code team:view}，只返回有效团队且
     * 其部门仍有效的关系。
     */
    @Transactional(readOnly = true)
    public PageResult<UserTeamRelationResponse> teamsOfUser(
            UserFact actor, long userId, int page, int size) {
        Paging.requireValid(page, size);
        permissions.require(actor, PermissionOperation.view, PermissionResource.team, noFacts());
        if (!organizationFacts.userExists(userId)) {
            throw ApiException.userNotFound();
        }
        Page<UserTeam> found = repository.findReadableByUserIdOrderByIdAsc(
                userId, RecordStatus.ENABLED, PageRequest.of(page, size));
        return toPage(found, page, size);
    }

    // ── 内部 ─────────────────────────────────────────────────────

    private BaseAccess requireBaseAccess(long actorId) {
        BaseAccess access = permission.baseAccess(actorId);
        if (access == BaseAccess.DENIED) {
            throw ApiException.forbidden();
        }
        return access;
    }

    /**
     * 目标存在性按基准类别映射：无条件授权者 404，目标依赖授权者 403。
     *
     * <p>返回标量定位事实；调用方在锁部门前不得再读取 Team 实体。
     */
    private OrganizationFacts.TeamLocation requireTeamForWrite(int teamId, BaseAccess access) {
        return organizationFacts.teamLocation(teamId)
                .orElseThrow(() -> targetDependentNotFound(access));
    }

    private static ApiException targetDependentNotFound(BaseAccess access) {
        return access == BaseAccess.UNCONDITIONAL
                ? ApiException.teamNotFound()
                : ApiException.forbidden();
    }

    private void requireTeam(int teamId) {
        if (!organizationFacts.teamExists(teamId)) {
            throw ApiException.teamNotFound();
        }
    }

    private void requireMaintainer(long actorId, int teamId) {
        if (!permission.canMaintainMembers(actorId, teamId)) {
            throw ApiException.forbidden();
        }
    }

    private static ResourceFacts noFacts() {
        return new ResourceFacts(null, List.of());
    }

    private PageResult<UserTeamRelationResponse> toPage(Page<UserTeam> found, int page, int size) {
        List<UserTeamRelationResponse> items = found.getContent().stream()
                .map(relation -> new UserTeamRelationResponse(
                        relation.getUserId(), relation.getTeamId()))
                .toList();
        return PageResult.of(items, page, size, found.getTotalElements());
    }
}
