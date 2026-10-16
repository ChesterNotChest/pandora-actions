package com.pandora.server.services;

import com.pandora.server.repositories.DepartmentRepository;
import com.pandora.server.repositories.TeamRepository;
import com.pandora.server.requests.BusinessException;
import com.pandora.server.requests.CountResult;
import com.pandora.server.requests.CreateDepartmentRequest;
import com.pandora.server.requests.DepartmentDetail;
import com.pandora.server.requests.DepartmentSummary;
import com.pandora.server.requests.ErrorCode;
import com.pandora.server.requests.PageResult;
import com.pandora.server.requests.UpdateDepartmentRequest;
import com.pandora.server.schema.Department;
import com.pandora.server.schema.PermissionOperation;
import com.pandora.server.schema.PermissionResource;
import com.pandora.server.schema.RecordStatus;
import com.pandora.server.schema.Team;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Pageable;
import org.springframework.data.domain.Sort;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;

/**
 * 部门模块的门面。
 *
 * <p>它是 {@code controller} 的唯一入口，也是事务边界与权限判定所在之处。部门模块的逻辑
 * 尚未复杂到需要把实现抽到 {@code DepartmentModule}，故本类兼作实现 —— 为对称而造一个空壳
 * 不是分层，是噪音。
 *
 * <p>跨模块读取（团队模块要取一个部门）走 {@link #requireEnabledDepartment(Integer)}：
 * 对方没有 {@code Module} 时调它的 {@code Service}，正是服务端基础规范定下的调用方式。
 */
@Service
public class DepartmentService {

    private static final int DEFAULT_PAGE_SIZE = 20;

    private static final int MAX_PAGE_SIZE = 100;

    /** 排序以名称升序为主、主键升序兜底，保证同一数据两次请求顺序一致、跨页不重不漏。 */
    private static final Sort STABLE_SORT = Sort.by(Sort.Order.asc("deptName"), Sort.Order.asc("deptId"));

    private final DepartmentRepository departmentRepository;

    private final TeamRepository teamRepository;

    private final UserFacts userFacts;

    private final PermissionGate permissionGate;

    private final CurrentOperatorProvider currentOperatorProvider;

    public DepartmentService(DepartmentRepository departmentRepository,
                             TeamRepository teamRepository,
                             UserFacts userFacts,
                             PermissionGate permissionGate,
                             CurrentOperatorProvider currentOperatorProvider) {
        this.departmentRepository = departmentRepository;
        this.teamRepository = teamRepository;
        this.userFacts = userFacts;
        this.permissionGate = permissionGate;
        this.currentOperatorProvider = currentOperatorProvider;
    }

    /** 分页读取部门集合；空结果是成功的空集合。 */
    @Transactional(readOnly = true)
    public PageResult<DepartmentSummary> readDepartments(String name, Integer page, Integer size) {
        Operator operator = currentOperatorProvider.currentOperator();
        permissionGate.require(operator, PermissionResource.DEPT, PermissionOperation.VIEW, null);
        Pageable pageable = PageRequest.of(toPageIndex(page), toPageSize(size), STABLE_SORT);
        Page<Department> found = departmentRepository.findByStatusAndDeptNameContaining(
                RecordStatus.ENABLED, name == null ? "" : name.trim(), pageable);
        return PageResult.of(found,
                department -> new DepartmentSummary(department.getDeptId(), department.getDeptName(), department.getLeaderId()));
    }

    /** 部门数：只计未逻辑删除的记录。 */
    @Transactional(readOnly = true)
    public CountResult countDepartments() {
        Operator operator = currentOperatorProvider.currentOperator();
        permissionGate.require(operator, PermissionResource.DEPT, PermissionOperation.VIEW, null);
        return new CountResult(departmentRepository.countByStatus(RecordStatus.ENABLED));
    }

    /** 读取单个部门详情；不存在的部门返回 {@code NOT_FOUND}，不返回空对象。 */
    @Transactional(readOnly = true)
    public DepartmentDetail readDepartment(Integer deptId) {
        Operator operator = currentOperatorProvider.currentOperator();
        permissionGate.require(operator, PermissionResource.DEPT, PermissionOperation.VIEW, null);
        Department department = requireEnabledDepartment(deptId);
        return toDetail(department);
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
        Operator operator = currentOperatorProvider.currentOperator();
        if (!operator.positionName().isAdministratorOrFounder()) {
            throw new BusinessException(ErrorCode.FORBIDDEN, PermissionGate.FORBIDDEN_MESSAGE);
        }
        permissionGate.require(operator, PermissionResource.DEPT, PermissionOperation.EDIT, null);
        Integer leaderId = requireExistingLeader(request.leaderId());
        Department created = departmentRepository.save(new Department(request.deptName().trim(), leaderId));
        return toDetail(created);
    }

    /** 修改本部门名称与负责人；部门老总只放行自己负责的部门。 */
    @Transactional
    public DepartmentDetail updateDepartment(Integer deptId, UpdateDepartmentRequest request) {
        Operator operator = currentOperatorProvider.currentOperator();
        Department department = requireEnabledDepartment(deptId);
        permissionGate.require(operator, PermissionResource.DEPT, PermissionOperation.EDIT, department.getLeaderId());
        Integer leaderId = requireExistingLeader(request.leaderId());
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
        Operator operator = currentOperatorProvider.currentOperator();
        Department department = requireEnabledDepartment(deptId);
        permissionGate.require(operator, PermissionResource.DEPT, PermissionOperation.EDIT, department.getLeaderId());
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
                .orElseThrow(() -> new BusinessException(ErrorCode.NOT_FOUND, "部门不存在"));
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

    /**
     * 校验被指定的负责人。
     *
     * <p>未指定（空）是允许的：创建部门时可暂不任命负责人。指定了但不是一个有效用户时
     * 返回 {@code NOT_FOUND} —— 不写入、不生成孤立部门，且文案不区分「不存在」与「已离职」，
     * 免得成为枚举账号的通道。
     */
    private Integer requireExistingLeader(Integer leaderId) {
        if (leaderId == null) {
            return null;
        }
        if (!userFacts.exists(leaderId)) {
            throw new BusinessException(ErrorCode.NOT_FOUND, "指定的负责人不存在");
        }
        return leaderId;
    }

    private DepartmentDetail toDetail(Department department) {
        Integer leaderId = department.getLeaderId();
        String leaderName = leaderId == null ? null : userFacts.realNameOf(leaderId).orElse(null);
        return new DepartmentDetail(
                department.getDeptId(),
                department.getDeptName(),
                leaderId,
                leaderName,
                department.getStatus().name(),
                department.getCreatedAt());
    }

    /** 页码从 1 起对外，从 0 起对 Spring Data。 */
    private static int toPageIndex(Integer page) {
        return page == null || page < 1 ? 0 : page - 1;
    }

    private static int toPageSize(Integer size) {
        if (size == null || size < 1) {
            return DEFAULT_PAGE_SIZE;
        }
        return Math.min(size, MAX_PAGE_SIZE);
    }
}
