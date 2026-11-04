package com.pandora.server.services;

import com.pandora.server.ports.UserLifecycleLockPort;
import com.pandora.server.repositories.UserDepartmentRepository;
import com.pandora.server.requests.CreateUserDepartmentRequest;
import com.pandora.server.requests.UserDepartmentEntry;
import com.pandora.server.schema.Department;
import com.pandora.server.schema.AuditAction;
import com.pandora.server.schema.AuditRelatedType;
import com.pandora.server.schema.AuditTargetType;
import com.pandora.server.schema.PermissionCriterion;
import com.pandora.server.schema.PermissionOperation;
import com.pandora.server.schema.PermissionResource;
import com.pandora.server.schema.RecordStatus;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.UserDepartment;
import com.pandora.server.services.PermissionEvaluator.ResourceFacts;
import com.pandora.server.services.PermissionEvaluator.UserFact;
import org.springframework.stereotype.Service;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.transaction.annotation.Isolation;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;

/**
 * 用户—部门关系模块的门面。
 *
 * <p>三条容易写错、因此显式写出来的规则：
 * <ul>
 *   <li>维护资格不沿用「用户资料编辑」权限 —— 那是另一个资源的权限，拿它来维护组织关系，
 *       等于把两件事的授权混成一件</li>
 *   <li>新增与移除都是幂等的：重复提交保持成功，而不是冲突</li>
 *   <li>新增只校验目标职位不超过部门老总；移除不套用该上限，历史高位关系仍可清理</li>
 * </ul>
 */
@Service
public class UserDepartmentService {

    private final UserDepartmentRepository userDepartmentRepository;

    private final DepartmentService departmentService;

    private final TeamMemberFacts teamMemberFacts;

    private final UserFacts userFacts;

    private final PermissionService permissions;

    private final CurrentOperatorProvider currentOperatorProvider;

    private final UserLifecycleLockPort userLifecycleLock;

    private final AdminAuditRecorder audit;

    /** 既有直接构造测试兼容；生产装配使用带审计的构造器。 */
    @Deprecated
    public UserDepartmentService(UserDepartmentRepository userDepartmentRepository,
                                 DepartmentService departmentService,
                                 TeamMemberFacts teamMemberFacts,
                                 UserFacts userFacts,
                                 PermissionService permissions,
                                 CurrentOperatorProvider currentOperatorProvider,
                                 UserLifecycleLockPort userLifecycleLock) {
        this(userDepartmentRepository, departmentService, teamMemberFacts, userFacts, permissions,
                currentOperatorProvider, userLifecycleLock, AdminAuditRecorder.NOOP);
    }

    @Autowired
    public UserDepartmentService(UserDepartmentRepository userDepartmentRepository,
                                 DepartmentService departmentService,
                                 TeamMemberFacts teamMemberFacts,
                                 UserFacts userFacts,
                                 PermissionService permissions,
                                 CurrentOperatorProvider currentOperatorProvider,
                                 UserLifecycleLockPort userLifecycleLock,
                                 AdminAuditRecorder audit) {
        this.userDepartmentRepository = userDepartmentRepository;
        this.departmentService = departmentService;
        this.teamMemberFacts = teamMemberFacts;
        this.userFacts = userFacts;
        this.permissions = permissions;
        this.currentOperatorProvider = currentOperatorProvider;
        this.userLifecycleLock = userLifecycleLock;
        this.audit = audit;
    }

    /**
     * 按任一端读取关系集合。
     *
     * <p>必须恰好给出一端：两端都给时无法确定调用方要的是哪一批，就不猜；
     * 两端都不给会变成全表读取，那不是查询，是导出。
     */
    @Transactional(readOnly = true)
    public List<UserDepartmentEntry> readRelations(Long userId, Integer deptId) {
        UserFact actor = currentOperatorProvider.currentOperator();
        boolean hasUser = userId != null;
        boolean hasDept = deptId != null;
        if (hasUser == hasDept) {
            Map<String, String> fields = new LinkedHashMap<>();
            if (hasUser) {
                fields.put("userId", "按用户端查询时不能同时给出部门标识");
                fields.put("deptId", "按部门端查询时不能同时给出用户标识");
            } else {
                fields.put("userId", "按用户端查询时必须给出用户标识");
                fields.put("deptId", "按部门端查询时必须给出部门标识");
            }
            throw new BusinessException("VALIDATION_FAILED", 400, "请求参数校验失败", fields);
        }
        permissions.require(actor, PermissionOperation.view, PermissionResource.dept, noFacts());
        return hasUser
                ? userDepartmentRepository.findEntriesByUserId(userId, RecordStatus.ENABLED)
                : userDepartmentRepository.findEntriesByDeptId(deptId, RecordStatus.ENABLED);
    }

    /**
     * 新增一条归属关系；同一对标识重复或并发提交都保持成功，存储中仍只有一条关系。
     *
     * <p>先锁部门行，再以数据库 upsert 写入：部门锁把新增/移除与团队创建、负责人
     * 变更、团队成员新增串行化；upsert 本身复用唯一键，跨事务并发也不会撞唯一键冒 500。
     * 已停用的历史行由 upsert 原地恢复为 ENABLED，不新增第二行。
     */
    @Transactional(isolation = Isolation.READ_COMMITTED)
    public UserDepartmentEntry add(CreateUserDepartmentRequest request) {
        UserFact actor = currentOperatorProvider.currentOperator();
        AuditTargetType failureType = AuditTargetType.DEPARTMENT;
        AuditEvent failure = request.deptId() == null || request.userId() == null
                ? AuditEvent.failure(actor.id(), AuditAction.DEPARTMENT_MEMBER_ADD,
                        failureType, request.deptId() == null ? null : request.deptId().longValue(),
                        null, null, AuditSnapshot.empty())
                : AuditEvent.failure(actor.id(), AuditAction.DEPARTMENT_MEMBER_ADD,
                        failureType, request.deptId().longValue(),
                        AuditRelatedType.USER, request.userId(), AuditSnapshot.empty());
        try {
            requireBothEnds(request.userId(), request.deptId());
            boolean unconditional = requireDepartmentEditBase(actor);
            // 字段与基准授权已完成；先锁目标用户，再锁部门，与离职/职位更新串行。
            userLifecycleLock.lock(request.userId());
            Department department = lockDepartmentForWrite(request.deptId(), unconditional);
            permissions.require(actor, PermissionOperation.edit, PermissionResource.dept,
                    ownedBy(department.getLeaderId()));
            // 用户锁之后才读取职位/状态，取得的是当前事实而非锁前快照。
            UserFact target = userFacts.findUserFact(request.userId())
                    .orElseThrow(() -> new BusinessException("NOT_FOUND", 404, "指定的用户不存在"));
            if (!OrganizationPositionLimits.allowsDepartmentMember(target.role())) {
                throw BusinessException.invalid("userId", "目标用户职位高于部门层级");
            }
            boolean wasMember = userDepartmentRepository.findByUserIdAndDeptId(
                            request.userId(), request.deptId())
                    .map(relation -> relation.getStatus() == RecordStatus.ENABLED)
                    .orElse(false);
            userDepartmentRepository.upsertEnabled(request.userId(), request.deptId());
            audit.record(actor.id(), AuditAction.DEPARTMENT_MEMBER_ADD,
                    request.deptId().longValue(),
                    AuditRelatedType.USER, request.userId(),
                    membershipSnapshot(department, request.userId(), wasMember),
                    membershipSnapshot(department, request.userId(), true));
            return new UserDepartmentEntry(request.userId(), request.deptId());
        } catch (RuntimeException ex) {
            audit.failure(failure, ex);
            throw ex;
        }
    }

    /**
     * 移除一条归属关系；部门存在时，重复移除与移除不存在的关系都保持成功。
     *
     * <p>先锁部门行，再以数据库当前读确认该用户是否仍涉及该部门下的团队。团队创建、
     * 负责人变更与团队成员新增使用同一把部门锁；等待锁期间的提交不会被旧快照漏掉。
     */
    @Transactional(isolation = Isolation.READ_COMMITTED)
    public void remove(Long userId, Integer deptId) {
        UserFact actor = currentOperatorProvider.currentOperator();
        AuditEvent failure = userId == null || deptId == null
                ? AuditEvent.failure(actor.id(), AuditAction.DEPARTMENT_MEMBER_REMOVE,
                        AuditTargetType.DEPARTMENT, deptId == null ? null : deptId.longValue(),
                        null, null, AuditSnapshot.empty())
                : AuditEvent.failure(actor.id(), AuditAction.DEPARTMENT_MEMBER_REMOVE,
                        AuditTargetType.DEPARTMENT, deptId.longValue(),
                        AuditRelatedType.USER, userId, AuditSnapshot.empty());
        try {
            requireBothEnds(userId, deptId);
            boolean unconditional = requireDepartmentEditBase(actor);
            Department department = lockDepartmentForWrite(deptId, unconditional);
            permissions.require(actor, PermissionOperation.edit, PermissionResource.dept,
                    ownedBy(department.getLeaderId()));
            if (!userFacts.exists(userId)) {
                throw new BusinessException("NOT_FOUND", 404, "指定的用户不存在");
            }
            if (teamMemberFacts.lockInvolvementInDepartmentTeams(userId, deptId)) {
                throw new BusinessException("VALIDATION_FAILED", 400, "请求参数校验失败",
                        Map.of("deptId", "移除该归属会破坏团队归属一致性"));
            }
            Optional<UserDepartment> existing = userDepartmentRepository.findByUserIdAndDeptId(userId, deptId);
            boolean wasMember = existing.isPresent()
                    && existing.get().getStatus() == RecordStatus.ENABLED;
            if (existing.isEmpty() || existing.get().getStatus() == RecordStatus.DISABLED) {
                audit.record(actor.id(), AuditAction.DEPARTMENT_MEMBER_REMOVE,
                        deptId.longValue(), AuditRelatedType.USER, userId,
                        membershipSnapshot(department, userId, wasMember),
                        membershipSnapshot(department, userId, false));
                return;
            }
            UserDepartment relation = existing.get();
            relation.setStatus(RecordStatus.DISABLED);
            userDepartmentRepository.save(relation);
            audit.record(actor.id(), AuditAction.DEPARTMENT_MEMBER_REMOVE,
                    deptId.longValue(), AuditRelatedType.USER, userId,
                    membershipSnapshot(department, userId, wasMember),
                    membershipSnapshot(department, userId, false));
        } catch (RuntimeException ex) {
            audit.failure(failure, ex);
            throw ex;
        }
    }

    /**
     * 该用户是否已有该部门的有效归属。
     *
     * <p>公开是给团队模块用的：团队负责人必须属于团队所属部门，团队模块需要这条事实，
     * 而它不该绕过本模块去读关系表。本方法只读事实，不做权限判定 —— 判定属于发起写入的
     * 那个模块，重复判定会让两处的规则各自演化。
     */
    @Transactional(readOnly = true)
    public boolean userBelongsToDepartment(Long userId, Integer deptId) {
        if (userId == null || deptId == null) {
            return false;
        }
        return userDepartmentRepository.existsByUserIdAndDeptIdAndStatus(userId, deptId, RecordStatus.ENABLED);
    }

    /**
     * 在调用方已锁定部门后，以数据库当前读确认有效归属并锁住该行。
     *
     * <p>团队创建/负责人变更、团队成员新增在锁住部门后调用；无实际字段变化的
     * UPDATE 会看到等待部门锁期间已提交的插入/恢复/停用，避免旧快照把已移除的
     * 归属当作仍有效。
     */
    @Transactional(propagation = Propagation.MANDATORY)
    public boolean lockActiveMembership(Long userId, Integer deptId) {
        if (userId == null || deptId == null) {
            return false;
        }
        return userDepartmentRepository.lockActiveByUserIdAndDeptId(
                userId, deptId, RecordStatus.ENABLED) > 0;
    }

    /**
     * 部门关系维护的基准资格：不读取目标部门，先按角色/矩阵拒绝。
     *
     * @return 是否无条件授权（管理员/创始人且矩阵 mng）；部门老总为 false，依赖目标
     */
    private boolean requireDepartmentEditBase(UserFact actor) {
        PermissionCriterion criterion = permissions.criterion(
                actor.role(), PermissionOperation.edit, PermissionResource.dept);
        if (criterion == PermissionCriterion.stp) {
            throw BusinessException.forbidden();
        }
        if (criterion == PermissionCriterion.mng) {
            return actor.role() == Role.ADMIN || actor.role() == Role.FOUNDER;
        }
        if (criterion == PermissionCriterion.crt) {
            return false;
        }
        throw BusinessException.forbidden();
    }

    /** 目标依赖写入先锁部门；目标已不可用时无权者不获得 404 存在性信息。 */
    private Department lockDepartmentForWrite(Integer deptId, boolean unconditional) {
        if (unconditional) {
            return departmentService.lockEnabledDepartment(deptId);
        }
        try {
            return departmentService.lockEnabledDepartment(deptId);
        } catch (BusinessException ex) {
            if ("NOT_FOUND".equals(ex.code())) {
                throw BusinessException.forbidden();
            }
            throw ex;
        }
    }

    private void requireBothEnds(Long userId, Integer deptId) {
        Map<String, String> fields = new LinkedHashMap<>();
        if (userId == null) {
            fields.put("userId", "用户标识不能为空");
        }
        if (deptId == null) {
            fields.put("deptId", "部门标识不能为空");
        }
        if (!fields.isEmpty()) {
            throw new BusinessException("VALIDATION_FAILED", 400, "请求参数校验失败", fields);
        }
    }

    private static AuditSnapshot membershipSnapshot(Department department, Long userId,
                                                     boolean selected) {
        return AuditSnapshots.membership("DEPARTMENT", department.getDeptId(), userId, "MEMBER")
                .put("deptName", department.getDeptName())
                .put("selected", selected);
    }

    private static UserDepartmentEntry toEntry(UserDepartment relation) {
        return new UserDepartmentEntry(relation.getUserId(), relation.getDeptId());
    }

    private static ResourceFacts noFacts() {
        return new ResourceFacts(null, List.of());
    }

    private ResourceFacts ownedBy(Long ownerId) {
        return new ResourceFacts(userFacts.findUserFact(ownerId).orElse(null), List.of());
    }
}
