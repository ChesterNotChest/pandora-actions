package com.pandora.server.services;

import com.pandora.server.repositories.DepartmentRepository;
import com.pandora.server.repositories.TeamRepository;
import com.pandora.server.requests.CountResult;
import com.pandora.server.requests.CreateDepartmentRequest;
import com.pandora.server.requests.DepartmentDetail;
import com.pandora.server.requests.DepartmentSummary;
import com.pandora.server.requests.PageResult;
import com.pandora.server.requests.UpdateDepartmentRequest;
import com.pandora.server.schema.Department;
import com.pandora.server.schema.PermissionOperation;
import com.pandora.server.schema.PermissionResource;
import com.pandora.server.schema.RecordStatus;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.Team;
import com.pandora.server.services.PermissionEvaluator.ResourceFacts;
import com.pandora.server.services.PermissionEvaluator.UserFact;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Pageable;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;

/**
 * 部门模块的门面。
 *
 * <p>它是 {@code controller} 的唯一入口，也是事务边界与权限判定所在之处。
 *
 * <p>权限判定走 {@link PermissionService}：准则来自 {@code role_permission} 表的权威矩阵，
 * 本模块只提供资源事实（部门负责人），不自己解析配置、也不自己解释准则。
 */
@Service
public class DepartmentService {

    private static final int DEFAULT_PAGE_SIZE = 20;

    private static final int MAX_PAGE_SIZE = 100;

    private final DepartmentRepository departmentRepository;

    private final TeamRepository teamRepository;

    private final UserFacts userFacts;

    private final PermissionService permissions;

    private final CurrentOperatorProvider currentOperatorProvider;

    public DepartmentService(DepartmentRepository departmentRepository,
                             TeamRepository teamRepository,
                             UserFacts userFacts,
                             PermissionService permissions,
                             CurrentOperatorProvider currentOperatorProvider) {
        this.departmentRepository = departmentRepository;
        this.teamRepository = teamRepository;
        this.userFacts = userFacts;
        this.permissions = permissions;
        this.currentOperatorProvider = currentOperatorProvider;
    }

    /**
     * 分页读取部门集合；空结果是成功的空集合。
     *
     * <p>摘要字段与排序键都由仓储查询决定：分页查询交给数据库，服务层不再取回完整实体
     * 再裁剪，也不再在内存里重排。
     */
    @Transactional(readOnly = true)
    public PageResult<DepartmentSummary> readDepartments(String name, Integer page, Integer size) {
        requireView(currentOperatorProvider.currentOperator());
        Pageable pageable = PageRequest.of(toPageIndex(page), toPageSize(size));
        Page<DepartmentSummary> found = departmentRepository.findSummaries(
                RecordStatus.ENABLED, name == null ? "" : name.trim(), pageable);
        return new PageResult<>(found.getContent(), found.getNumber(), found.getSize(), found.getTotalElements(), !found.hasNext());
    }

    /** 部门数：只计未逻辑删除的记录。 */
    @Transactional(readOnly = true)
    public CountResult countDepartments() {
        requireView(currentOperatorProvider.currentOperator());
        return new CountResult(departmentRepository.countByStatus(RecordStatus.ENABLED));
    }

    /** 读取单个部门详情；不存在的部门返回 {@code NOT_FOUND}，不返回空对象。 */
    @Transactional(readOnly = true)
    public DepartmentDetail readDepartment(Integer deptId) {
        requireView(currentOperatorProvider.currentOperator());
        return toDetail(requireEnabledDepartment(deptId));
    }

    /**
     * 创建部门并任命负责人。
     *
     * <p>创建只放行管理员与创始人。这条边界单独写在服务层，而不是留给权限矩阵：
     * 矩阵把「增」与「改」合并成一个 {@code edit}，老总的 {@code crt:edit:dept} 因此
     * 也覆盖了「增」。合并了操作类别，不等于合并了操作边界。
     */
    @Transactional
    public DepartmentDetail createDepartment(CreateDepartmentRequest request) {
        UserFact actor = currentOperatorProvider.currentOperator();
        if (actor.role() != Role.ADMIN && actor.role() != Role.FOUNDER) {
            throw BusinessException.forbidden();
        }
        permissions.require(actor, PermissionOperation.edit, PermissionResource.dept, noFacts());
        Long leaderId = requireExistingLeader(request.leaderId());
        Department created = departmentRepository.save(new Department(request.deptName().trim(), leaderId));
        return toDetail(created);
    }

    /** 修改本部门名称与负责人；部门老总只放行自己负责的部门。 */
    @Transactional
    public DepartmentDetail updateDepartment(Integer deptId, UpdateDepartmentRequest request) {
        UserFact actor = currentOperatorProvider.currentOperator();
        Department department = requireEnabledDepartment(deptId);
        permissions.require(actor, PermissionOperation.edit, PermissionResource.dept,
                ownedBy(department.getLeaderId()));
        Long leaderId = requireExistingLeader(request.leaderId());
        department.setDeptName(request.deptName().trim());
        department.setLeaderId(leaderId);
        return toDetail(departmentRepository.save(department));
    }

    /**
     * 逻辑删除部门，并把显式归属该部门的下属团队一并逻辑删除。
     *
     * <p>团队不被改属、不被物理删除；用户、任务与日志不受影响。停止的是部门与团队的
     * 有效性，而不是成员关系事实 —— 关系记录保持原样，只是不再指向一个有效部门。
     */
    @Transactional
    public void deleteDepartment(Integer deptId) {
        UserFact actor = currentOperatorProvider.currentOperator();
        Department department = requireEnabledDepartment(deptId);
        permissions.require(actor, PermissionOperation.edit, PermissionResource.dept,
                ownedBy(department.getLeaderId()));
        department.setStatus(RecordStatus.DISABLED);
        departmentRepository.save(department);
        List<Team> teams = teamRepository.findByDeptIdAndStatus(deptId, RecordStatus.ENABLED);
        for (Team team : teams) {
            team.setStatus(RecordStatus.DISABLED);
            teamRepository.save(team);
        }
    }

    /**
     * 取一个仍有效的部门，不存在则报 {@code NOT_FOUND}。
     *
     * <p>公开是为了让团队模块不用绕过部门模块去读它的表 —— 对方没有 {@code Module} 时
     * 调它的 {@code Service}，这是服务端基础规范允许且要求的跨领域调用方式。
     */
    @Transactional(readOnly = true)
    public Department requireEnabledDepartment(Integer deptId) {
        return findEnabledDepartment(deptId)
                .orElseThrow(() -> new BusinessException("NOT_FOUND", 404, "部门不存在"));
    }

    /**
     * 取一个仍有效的部门，不存在时给空。
     *
     * <p>写入路径用严格版（{@link #requireEnabledDepartment(Integer)}），展示路径用这一版：
     * 团队详情要显示所属部门名称，一个显示不出来不该把整个详情请求变成 404。
     */
    @Transactional(readOnly = true)
    public java.util.Optional<Department> findEnabledDepartment(Integer deptId) {
        if (deptId == null) {
            return java.util.Optional.empty();
        }
        return departmentRepository.findByDeptIdAndStatus(deptId, RecordStatus.ENABLED);
    }

    private void requireView(UserFact actor) {
        permissions.require(actor, PermissionOperation.view, PermissionResource.dept, noFacts());
    }

    /**
     * 校验被指定的负责人。
     *
     * <p>未指定（空）是允许的：创建部门时可暂不任命负责人。指定了但不是一个有效用户时
     * 返回 {@code NOT_FOUND} —— 不写入、不生成孤立部门，且文案不区分「不存在」与「已离职」，
     * 免得成为枚举账号的通道。用户存在但职位高于部门层级时返回
     * {@code VALIDATION_FAILED} 并定位 {@code leaderId}；只设上限，较低职位仍可任命。
     */
    private Long requireExistingLeader(Long leaderId) {
        if (leaderId == null) {
            return null;
        }
        UserFact leader = userFacts.findUserFact(leaderId)
                .orElseThrow(() -> new BusinessException("NOT_FOUND", 404, "指定的负责人不存在"));
        if (!OrganizationPositionLimits.allowsDepartmentMemberOrLeader(leader.role())) {
            throw BusinessException.invalid("leaderId", "负责人职位高于部门层级");
        }
        return leaderId;
    }

    private DepartmentDetail toDetail(Department department) {
        Long leaderId = department.getLeaderId();
        String leaderName = leaderId == null ? null : userFacts.realNameOf(leaderId).orElse(null);
        return new DepartmentDetail(
                department.getDeptId(),
                department.getDeptName(),
                leaderId,
                leaderName,
                department.getStatus().name(),
                department.getCreatedAt());
    }

    /** 无关联人的资源事实：{@code mng} 放行，{@code crt} 与 {@code slf} 不放行。 */
    static ResourceFacts noFacts() {
        return new ResourceFacts(null, List.of());
    }

    /** 以资源负责人构造事实：部门与团队的 {@code edit} 判定只关心负责人是谁。 */
    ResourceFacts ownedBy(Long ownerId) {
        return new ResourceFacts(userFacts.findUserFact(ownerId).orElse(null), List.of());
    }

    /** 页码从 0 起，与共享分页响应一致。 */
    private static int toPageIndex(Integer page) {
        if (page == null) return 0;
        if (page < 0) throw BusinessException.invalid("page", "页码不能为负数");
        return page;
    }

    private static int toPageSize(Integer size) {
        if (size == null) {
            return DEFAULT_PAGE_SIZE;
        }
        if (size < 1 || size > MAX_PAGE_SIZE) {
            throw BusinessException.invalid("size", "每页数量须为 1 至 100");
        }
        return size;
    }
}
