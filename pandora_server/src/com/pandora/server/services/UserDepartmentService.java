package com.pandora.server.services;

import com.pandora.server.repositories.UserDepartmentRepository;
import com.pandora.server.requests.CreateUserDepartmentRequest;
import com.pandora.server.requests.UserDepartmentEntry;
import com.pandora.server.schema.Department;
import com.pandora.server.schema.PermissionOperation;
import com.pandora.server.schema.PermissionResource;
import com.pandora.server.schema.RecordStatus;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.UserDepartment;
import com.pandora.server.services.PermissionEvaluator.ResourceFacts;
import com.pandora.server.services.PermissionEvaluator.UserFact;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;

/**
 * 用户—部门关系模块的门面。
 *
 * <p>两条容易写错、因此显式写出来的规则：
 * <ul>
 *   <li>维护资格不沿用「用户资料编辑」权限 —— 那是另一个资源的权限，拿它来维护组织关系，
 *       等于把两件事的授权混成一件</li>
 *   <li>新增与移除都是幂等的：重复提交保持成功，而不是冲突</li>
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

    public UserDepartmentService(UserDepartmentRepository userDepartmentRepository,
                                 DepartmentService departmentService,
                                 TeamMemberFacts teamMemberFacts,
                                 UserFacts userFacts,
                                 PermissionService permissions,
                                 CurrentOperatorProvider currentOperatorProvider) {
        this.userDepartmentRepository = userDepartmentRepository;
        this.departmentService = departmentService;
        this.teamMemberFacts = teamMemberFacts;
        this.userFacts = userFacts;
        this.permissions = permissions;
        this.currentOperatorProvider = currentOperatorProvider;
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
        permissions.require(actor, PermissionOperation.view, PermissionResource.dept, noFacts());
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
        return hasUser
                ? userDepartmentRepository.findEntriesByUserId(userId, RecordStatus.ENABLED)
                : userDepartmentRepository.findEntriesByDeptId(deptId, RecordStatus.ENABLED);
    }

    /** 新增一条归属关系；同一对标识重复提交保持成功，且存储中仍只有一条关系。 */
    @Transactional
    public UserDepartmentEntry add(CreateUserDepartmentRequest request) {
        UserFact actor = currentOperatorProvider.currentOperator();
        requireBothEnds(request.userId(), request.deptId());
        Department department = departmentService.requireEnabledDepartment(request.deptId());
        permissions.require(actor, PermissionOperation.edit, PermissionResource.dept,
                ownedBy(department.getLeaderId()));
        if (!userFacts.exists(request.userId())) {
            throw new BusinessException("NOT_FOUND", 404, "指定的用户不存在");
        }
        requireDirectManagementBoundary(actor, department, request.userId());
        userDepartmentRepository.upsert(request.userId(), request.deptId());
        return new UserDepartmentEntry(request.userId(), request.deptId());
    }

    /**
     * 移除一条归属关系；两端存在时，重复移除与移除不存在的关系都保持成功。
     * READ_COMMITTED 保证等待关系写锁后，团队事实读取不会复用校验部门时建立的旧快照。
     */
    @Transactional(isolation = org.springframework.transaction.annotation.Isolation.READ_COMMITTED)
    public void remove(Long userId, Integer deptId) {
        UserFact actor = currentOperatorProvider.currentOperator();
        requireBothEnds(userId, deptId);
        Department department = departmentService.requireEnabledDepartment(deptId);
        permissions.require(actor, PermissionOperation.edit, PermissionResource.dept,
                ownedBy(department.getLeaderId()));
        if (!userFacts.exists(userId)) {
            throw new BusinessException("NOT_FOUND", 404, "指定的用户不存在");
        }
        requireDirectManagementBoundary(actor, department, userId);
        Optional<UserDepartment> existing =
                userDepartmentRepository.findByUserIdAndDeptIdForUpdate(userId, deptId);
        if (existing.isEmpty() || existing.get().getStatus() == RecordStatus.DISABLED) {
            return;
        }
        if (teamMemberFacts.userInvolvedInDepartmentTeams(userId, deptId)) {
            throw new BusinessException("VALIDATION_FAILED", 400, "请求参数校验失败",
                    Map.of("deptId", "移除该归属会破坏团队归属一致性"));
        }
        UserDepartment relation = existing.get();
        relation.setStatus(RecordStatus.DISABLED);
        userDepartmentRepository.save(relation);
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
     * 锁定并核验一条有效部门归属。
     *
     * <p>团队负责人任命、团队成员加入与部门归属移除都先锁同一关系行，保证移除方
     * 必须在其它组织写入提交后重新检查一致性。
     */
    @Transactional
    public boolean lockEnabledMembership(Long userId, Integer deptId) {
        if (userId == null || deptId == null) {
            return false;
        }
        return userDepartmentRepository.findByUserIdAndDeptIdForUpdate(userId, deptId)
                .filter(relation -> relation.getStatus() == RecordStatus.ENABLED)
                .isPresent();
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

    /**
     * 直接管理对象边界：部门老总只能维护本人负责部门下团队负责人的部门关系。
     *
     * <p>矩阵上的 {@code crt:edit:dept} 已经要求操作者就是该部门负责人；这里再收紧到
     * 「目标用户须是该部门下属团队的负责人」。管理员与创始人不受此边界限制。
     */
    private void requireDirectManagementBoundary(UserFact actor, Department department, Long targetUserId) {
        if (actor.role() == Role.DEPARTMENT_HEAD
                && !teamMemberFacts.userLeadsTeamOfDepartment(targetUserId, department.getDeptId())) {
            throw BusinessException.forbidden();
        }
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
