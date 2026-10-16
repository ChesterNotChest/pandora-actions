package com.pandora.server.services;

import com.pandora.server.repositories.UserDepartmentRepository;
import com.pandora.server.requests.BusinessException;
import com.pandora.server.requests.CreateUserDepartmentRequest;
import com.pandora.server.requests.ErrorCode;
import com.pandora.server.requests.UserDepartmentEntry;
import com.pandora.server.schema.Department;
import com.pandora.server.schema.PermissionOperation;
import com.pandora.server.schema.PermissionResource;
import com.pandora.server.schema.PositionName;
import com.pandora.server.schema.RecordStatus;
import com.pandora.server.schema.UserDepartment;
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

    private final PermissionGate permissionGate;

    private final CurrentOperatorProvider currentOperatorProvider;

    public UserDepartmentService(UserDepartmentRepository userDepartmentRepository,
                                 DepartmentService departmentService,
                                 TeamMemberFacts teamMemberFacts,
                                 UserFacts userFacts,
                                 PermissionGate permissionGate,
                                 CurrentOperatorProvider currentOperatorProvider) {
        this.userDepartmentRepository = userDepartmentRepository;
        this.departmentService = departmentService;
        this.teamMemberFacts = teamMemberFacts;
        this.userFacts = userFacts;
        this.permissionGate = permissionGate;
        this.currentOperatorProvider = currentOperatorProvider;
    }

    /**
     * 按任一端读取关系集合。
     *
     * <p>必须恰好给出一端：两端都给时无法确定调用方要的是哪一批，就不猜；
     * 两端都不给会变成全表读取，那不是查询，是导出。
     */
    @Transactional(readOnly = true)
    public List<UserDepartmentEntry> readRelations(Integer userId, Integer deptId) {
        Operator operator = currentOperatorProvider.currentOperator();
        permissionGate.require(operator, PermissionResource.DEPT, PermissionOperation.VIEW, null);
        boolean hasUser = userId != null;
        boolean hasDept = deptId != null;
        if (hasUser == hasDept) {
            Map<String, String> fields = new LinkedHashMap<>();
            if (!hasUser) {
                fields.put("userId", "按用户端查询时必须给出用户标识");
            }
            if (!hasDept) {
                fields.put("deptId", "按部门端查询时必须给出部门标识");
            }
            throw new BusinessException(ErrorCode.VALIDATION_FAILED, "请求参数校验失败", fields);
        }
        List<UserDepartment> found = hasUser
                ? userDepartmentRepository.findByUserIdAndStatus(userId, RecordStatus.ENABLED)
                : userDepartmentRepository.findByDeptIdAndStatus(deptId, RecordStatus.ENABLED);
        return found.stream().map(UserDepartmentService::toEntry).toList();
    }

    /** 新增一条归属关系；同一对标识重复提交保持成功，且存储中仍只有一条关系。 */
    @Transactional
    public UserDepartmentEntry add(CreateUserDepartmentRequest request) {
        Operator operator = currentOperatorProvider.currentOperator();
        requireBothEnds(request.userId(), request.deptId());
        Department department = departmentService.requireEnabledDepartment(request.deptId());
        if (!userFacts.exists(request.userId())) {
            throw new BusinessException(ErrorCode.NOT_FOUND, "指定的用户不存在");
        }
        requireMaintenanceRight(operator, department, request.userId());
        Optional<UserDepartment> existing =
                userDepartmentRepository.findByUserIdAndDeptId(request.userId(), request.deptId());
        if (existing.isPresent()) {
            UserDepartment relation = existing.get();
            if (relation.getStatus() == RecordStatus.ENABLED) {
                return toEntry(relation);
            }
            relation.setStatus(RecordStatus.ENABLED);
            return toEntry(userDepartmentRepository.save(relation));
        }
        return toEntry(userDepartmentRepository.save(new UserDepartment(request.userId(), request.deptId())));
    }

    /** 移除一条归属关系；重复移除与移除不存在的关系都保持成功。 */
    @Transactional
    public void remove(Integer userId, Integer deptId) {
        Operator operator = currentOperatorProvider.currentOperator();
        requireBothEnds(userId, deptId);
        Department department = departmentService.requireEnabledDepartment(deptId);
        requireMaintenanceRight(operator, department, userId);
        if (teamMemberFacts.userInvolvedInDepartmentTeams(userId, deptId)) {
            throw new BusinessException(ErrorCode.VALIDATION_FAILED, "请求参数校验失败",
                    Map.of("deptId", "移除该归属会破坏团队归属一致性"));
        }
        Optional<UserDepartment> existing = userDepartmentRepository.findByUserIdAndDeptId(userId, deptId);
        if (existing.isEmpty() || existing.get().getStatus() == RecordStatus.DISABLED) {
            return;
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
    public boolean userBelongsToDepartment(Integer userId, Integer deptId) {
        if (userId == null || deptId == null) {
            return false;
        }
        return userDepartmentRepository.existsByUserIdAndDeptIdAndStatus(userId, deptId, RecordStatus.ENABLED);
    }

    private void requireBothEnds(Integer userId, Integer deptId) {
        Map<String, String> fields = new LinkedHashMap<>();
        if (userId == null) {
            fields.put("userId", "用户标识不能为空");
        }
        if (deptId == null) {
            fields.put("deptId", "部门标识不能为空");
        }
        if (!fields.isEmpty()) {
            throw new BusinessException(ErrorCode.VALIDATION_FAILED, "请求参数校验失败", fields);
        }
    }

    /**
     * 维护资格：先过权限矩阵的部门增改准则，再过本规格的直接管理对象边界。
     *
     * <p>管理员与创始人按完全放行维护任意部门；部门老总的 {@code crt:edit:dept} 要求他就是该部门
     * 负责人，且直接管理对象只有本人负责部门下的团队负责人；团队长与员工被矩阵拦截。
     * 两个条件都要过：完全放行的配置绕不过直接管理对象边界，组织范围也绕不过矩阵。
     */
    private void requireMaintenanceRight(Operator operator, Department department, Integer targetUserId) {
        if (!permissionGate.allows(operator, PermissionResource.DEPT, PermissionOperation.EDIT, department.getLeaderId())) {
            throw new BusinessException(ErrorCode.FORBIDDEN, PermissionGate.FORBIDDEN_MESSAGE);
        }
        if (operator.positionName() == PositionName.DEPARTMENT_HEAD
                && !teamMemberFacts.userLeadsTeamOfDepartment(targetUserId, department.getDeptId())) {
            throw new BusinessException(ErrorCode.FORBIDDEN, PermissionGate.FORBIDDEN_MESSAGE);
        }
    }

    private static UserDepartmentEntry toEntry(UserDepartment relation) {
        return new UserDepartmentEntry(relation.getUserId(), relation.getDeptId());
    }
}
