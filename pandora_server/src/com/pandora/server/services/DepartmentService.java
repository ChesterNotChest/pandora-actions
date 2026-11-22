package com.pandora.server.services;

import com.pandora.server.ports.UserLifecycleLockPort;
import com.pandora.server.repositories.DepartmentRepository;
import com.pandora.server.repositories.TeamRepository;
import com.pandora.server.requests.CountResult;
import com.pandora.server.requests.CreateDepartmentRequest;
import com.pandora.server.requests.DepartmentDetail;
import com.pandora.server.requests.DepartmentSummary;
import com.pandora.server.requests.PageResult;
import com.pandora.server.requests.UpdateDepartmentRequest;
import com.pandora.server.schema.Department;
import com.pandora.server.schema.AuditAction;
import com.pandora.server.schema.PermissionCriterion;
import com.pandora.server.schema.PermissionOperation;
import com.pandora.server.schema.PermissionResource;
import com.pandora.server.schema.RecordStatus;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.Team;
import com.pandora.server.services.PermissionEvaluator.ResourceFacts;
import com.pandora.server.services.PermissionEvaluator.UserFact;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import jakarta.persistence.EntityManager;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.data.domain.Pageable;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Isolation;
import org.springframework.transaction.annotation.Propagation;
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

    private final UserLifecycleLockPort userLifecycleLock;

    private final EntityManager entityManager;

    private final RelationLifecycleService relationLifecycle;

    private final TaskTopOrderCleaner taskTopOrderCleaner;

    private final AdminAuditRecorder audit;

    /** 既有直接构造测试兼容；生产装配使用带审计的构造器。 */
    @Deprecated
    public DepartmentService(DepartmentRepository departmentRepository,
                             TeamRepository teamRepository,
                             UserFacts userFacts,
                             PermissionService permissions,
                             CurrentOperatorProvider currentOperatorProvider,
                             UserLifecycleLockPort userLifecycleLock,
                             EntityManager entityManager,
                             RelationLifecycleService relationLifecycle,
                             TaskTopOrderCleaner taskTopOrderCleaner) {
        this(departmentRepository, teamRepository, userFacts, permissions, currentOperatorProvider,
                userLifecycleLock, entityManager, relationLifecycle, taskTopOrderCleaner,
                AdminAuditRecorder.NOOP);
    }

    @Autowired
    public DepartmentService(DepartmentRepository departmentRepository,
                             TeamRepository teamRepository,
                             UserFacts userFacts,
                             PermissionService permissions,
                             CurrentOperatorProvider currentOperatorProvider,
                             UserLifecycleLockPort userLifecycleLock,
                             EntityManager entityManager,
                             RelationLifecycleService relationLifecycle,
                             TaskTopOrderCleaner taskTopOrderCleaner,
                             AdminAuditRecorder audit) {
        this.departmentRepository = departmentRepository;
        this.teamRepository = teamRepository;
        this.userFacts = userFacts;
        this.permissions = permissions;
        this.currentOperatorProvider = currentOperatorProvider;
        this.userLifecycleLock = userLifecycleLock;
        this.entityManager = entityManager;
        this.relationLifecycle = relationLifecycle;
        this.taskTopOrderCleaner = taskTopOrderCleaner;
        this.audit = audit;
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
    @Transactional(isolation = Isolation.READ_COMMITTED)
    public DepartmentDetail createDepartment(CreateDepartmentRequest request) {
        UserFact actor = currentOperatorProvider.currentOperator();
        AuditEvent failure = AuditEvent.failure(actor.id(), AuditAction.DEPARTMENT_CREATE, null, AuditSnapshot.empty());
        try {
            if (actor.role() != Role.ADMIN && actor.role() != Role.FOUNDER) {
                throw BusinessException.forbidden();
            }
            permissions.require(actor, PermissionOperation.edit, PermissionResource.dept, noFacts());
            lockLeaderBeforeAppointment(request.leaderId());
            Long leaderId = requireExistingLeader(request.leaderId());
            Department created = departmentRepository.save(new Department(request.deptName().trim(), leaderId));
            audit.record(actor.id(), AuditAction.DEPARTMENT_CREATE, created.getDeptId().longValue(),
                    AuditSnapshot.empty(), AuditSnapshots.department(created));
            return toDetail(created);
        } catch (RuntimeException ex) {
            audit.failure(failure, ex);
            throw ex;
        }
    }

    /**
     * 修改本部门名称与负责人；部门老总只放行自己负责的部门。
     *
     * <p>新负责人的用户行锁先于部门行锁取得；部门锁后刷新实体再授权与校验，
     * 避免等待锁期间负责人已变化却按旧对象放行或覆盖。
     */
    @Transactional(isolation = Isolation.READ_COMMITTED)
    public DepartmentDetail updateDepartment(Integer deptId, UpdateDepartmentRequest request) {
        UserFact actor = currentOperatorProvider.currentOperator();
        AuditEvent failure = AuditEvent.failure(actor.id(), AuditAction.DEPARTMENT_UPDATE,
                deptId == null ? null : deptId.longValue(), AuditSnapshot.empty());
        try {
            boolean unconditional = requireDepartmentUpdateBase(actor);
            // 字段与基准授权已完成；先锁被任命用户，再锁部门，禁止反向锁序。
            lockLeaderBeforeAppointment(request.leaderId());
            Department department = lockDepartmentForWrite(deptId, unconditional);
            permissions.require(actor, PermissionOperation.edit, PermissionResource.dept,
                    ownedBy(department.getLeaderId()));
            AuditSnapshot before = AuditSnapshots.department(department);
            failure = failure.withBefore(before);
            Long leaderId = requireExistingLeader(request.leaderId());
            department.setDeptName(request.deptName().trim());
            department.setLeaderId(leaderId);
            DepartmentDetail saved = toDetail(departmentRepository.save(department));
            audit.record(actor.id(), AuditAction.DEPARTMENT_UPDATE, deptId.longValue(),
                    before, AuditSnapshots.department(department));
            return saved;
        } catch (RuntimeException ex) {
            audit.failure(failure, ex);
            throw ex;
        }
    }

    /**
     * 逻辑删除部门，并把显式归属该部门的下属团队一并逻辑删除、成员关系置失效。
     *
     * <p>团队不被改属、不被物理删除；任务、关系行与日志不因归档删除或失效。部门行锁是团队创建、
     * 团队成员新增与成员关系写入的共同串行化点：先锁部门，再停用团队并失效其成员
     * 关系，避免并发新增在“团队已停用”之后仍写入有效关系。归档事务在部门锁内只清空本部门
     * 任务的 {@code task_user.display_order}，保留关系行/disabled、任务与历史；清理失败整体回滚。
     */
    @Transactional
    public void deleteDepartment(Integer deptId) {
        UserFact actor = currentOperatorProvider.currentOperator();
        AuditEvent failure = AuditEvent.failure(actor.id(), AuditAction.DEPARTMENT_DISABLE,
                deptId == null ? null : deptId.longValue(), AuditSnapshot.empty());
        try {
            boolean unconditional = requireDepartmentUpdateBase(actor);
            Department department = lockDepartmentForWrite(deptId, unconditional);
            permissions.require(actor, PermissionOperation.edit, PermissionResource.dept,
                    ownedBy(department.getLeaderId()));
            AuditSnapshot before = AuditSnapshots.department(department);
            failure = failure.withBefore(before);
            taskTopOrderCleaner.clearArchivedDepartment(deptId);
            department.setStatus(RecordStatus.DISABLED);
            departmentRepository.save(department);
            List<Team> teams = teamRepository.findByDeptIdAndStatus(deptId, RecordStatus.ENABLED);
            for (Team team : teams) {
                team.setStatus(RecordStatus.DISABLED);
                teamRepository.save(team);
            }
            relationLifecycle.disableTeamRelationsForDepartment(deptId, actor.id());
            audit.record(actor.id(), AuditAction.DEPARTMENT_DISABLE, deptId.longValue(),
                    before, AuditSnapshots.department(department));
        } catch (RuntimeException ex) {
            audit.failure(failure, ex);
            throw ex;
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
     * 在调用方事务内锁定仍有效的部门行，并返回锁后的部门。
     *
     * <p>这是组织一致性的数据库串行化点。团队创建/负责人变更、用户—部门关系
     * 新增/移除、团队成员新增都先锁同一部门行，再读取、校验和写入关系；锁在调用方
     * 事务提交或回滚时释放。仅应用内锁、仅 {@code @Transactional} 都不够。
     *
     * <p>调用方事务应使用 READ_COMMITTED（或等价地保证锁后读取已提交状态）；
     * 关键归属校验仍以数据库当前读（无实际变化的 UPDATE）完成，避免 MySQL
     * REPEATABLE_READ 的旧快照把等待锁前的旧关系当成现值。
     */
    @Transactional(propagation = Propagation.MANDATORY)
    public Department lockEnabledDepartment(Integer deptId) {
        if (deptId == null) {
            throw new BusinessException("NOT_FOUND", 404, "部门不存在");
        }
        int locked = departmentRepository.lockByDeptIdAndStatus(deptId, RecordStatus.ENABLED);
        if (locked > 0) {
            // 锁后刷新同一持久化上下文里的部门，避免锁前读取把旧负责人带进授权判定。
            Department cached = entityManager.find(Department.class, deptId);
            if (cached != null) {
                entityManager.refresh(cached);
            }
        }
        return requireEnabledDepartment(deptId);
    }

    /**
     * 按团队锁定其所属部门行，返回影响行数；不加载 Team 实体。
     *
     * <p>供团队修改使用：锁语句本身是事务内的首次数据库写，避免先读团队再锁
     * 造成的旧一级缓存或 SQLite 读事务升级失败。调用方随后才能首次载入 Team。
     */
    @Transactional(propagation = Propagation.MANDATORY)
    public int lockDepartmentOfTeam(Integer teamId) {
        if (teamId == null) {
            return 0;
        }
        return departmentRepository.lockByTeamId(
                teamId, RecordStatus.ENABLED, RecordStatus.ENABLED);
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
     * 部门维护的基准资格：不读取目标部门，先按角色/矩阵拒绝。
     *
     * @return 是否无条件授权（管理员/创始人且矩阵 mng）；部门老总为 false，依赖目标
     */
    private boolean requireDepartmentUpdateBase(UserFact actor) {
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

    /**
     * 任命或改任负责人前先锁被任命用户。
     *
     * <p>该用户锁与离职、职位更新共用同一端口；必须先于部门锁取得。
     */
    private void lockLeaderBeforeAppointment(Long leaderId) {
        if (leaderId != null) {
            userLifecycleLock.lock(leaderId);
        }
    }

    /**
     * 目标部门写入：先按标识锁仍有效的部门，再映射目标依赖的 403/404。
     *
     * <p>部门锁在用户锁之后取得，锁后由 {@link #lockEnabledDepartment(Integer)}
     * 刷新实体并返回当前负责人。
     */
    private Department lockDepartmentForWrite(Integer deptId, boolean unconditional) {
        try {
            return lockEnabledDepartment(deptId);
        } catch (BusinessException ex) {
            if ("NOT_FOUND".equals(ex.code()) && !unconditional) {
                throw BusinessException.forbidden();
            }
            throw ex;
        }
    }

    /**
     * 校验被指定的负责人。
     *
     * <p>未指定（空）是允许的：创建部门时可暂不任命负责人。指定了但不是一个有效用户时
     * 返回 {@code NOT_FOUND} —— 不写入、不生成孤立部门，且文案不区分「不存在」与「已离职」，
     * 免得成为枚举账号的通道。用户存在但职位不是部门老总时返回
     * {@code VALIDATION_FAILED} 并定位 {@code leaderId}；管理员、创始人、团队长与员工
     * 均不能担任部门负责人，管理员与创始人的全局能力也不豁免。
     */
    private Long requireExistingLeader(Long leaderId) {
        if (leaderId == null) {
            return null;
        }
        UserFact leader = userFacts.findUserFact(leaderId)
                .orElseThrow(() -> new BusinessException("NOT_FOUND", 404, "指定的负责人不存在"));
        if (!OrganizationPositionLimits.allowsDepartmentLeader(leader.role())) {
            throw BusinessException.invalid("leaderId", "部门负责人职位必须为部门老总");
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
