package com.pandora.server.services;

import com.pandora.server.ports.UserLifecycleLockPort;
import com.pandora.server.repositories.TeamRepository;
import com.pandora.server.requests.CountResult;
import com.pandora.server.requests.CreateTeamRequest;
import com.pandora.server.requests.PageResult;
import com.pandora.server.requests.TeamDetail;
import com.pandora.server.requests.TeamSummary;
import com.pandora.server.requests.UpdateTeamRequest;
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
import org.springframework.data.domain.Pageable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Isolation;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Optional;

/**
 * 团队模块的门面。
 *
 * <p>权限判定分两层，两层都必须过：{@link PermissionService} 给出的权威矩阵准则，
 * 以及本模块的组织边界（部门老总仅限本人负责的部门）。只过一层就放行，等于让
 * 「完全放行」的配置吞掉组织范围，或让组织范围绕过配置。
 */
@Service
public class TeamService {

    private static final int DEFAULT_PAGE_SIZE = 20;

    private static final int MAX_PAGE_SIZE = 100;

    private final TeamRepository teamRepository;

    private final DepartmentService departmentService;

    private final UserDepartmentService userDepartmentService;

    private final UserFacts userFacts;

    private final PermissionService permissions;

    private final CurrentOperatorProvider currentOperatorProvider;

    private final UserLifecycleLockPort userLifecycleLock;

    private final RelationLifecycleService relationLifecycle;

    private final AdminAuditRecorder audit;

    /** 既有直接构造测试兼容；生产装配使用带审计的构造器。 */
    @Deprecated
    public TeamService(TeamRepository teamRepository,
                       DepartmentService departmentService,
                       UserDepartmentService userDepartmentService,
                       UserFacts userFacts,
                       PermissionService permissions,
                       CurrentOperatorProvider currentOperatorProvider,
                       UserLifecycleLockPort userLifecycleLock,
                       RelationLifecycleService relationLifecycle) {
        this(teamRepository, departmentService, userDepartmentService, userFacts, permissions,
                currentOperatorProvider, userLifecycleLock, relationLifecycle, AdminAuditRecorder.NOOP);
    }

    @Autowired
    public TeamService(TeamRepository teamRepository,
                       DepartmentService departmentService,
                       UserDepartmentService userDepartmentService,
                       UserFacts userFacts,
                       PermissionService permissions,
                       CurrentOperatorProvider currentOperatorProvider,
                       UserLifecycleLockPort userLifecycleLock,
                       RelationLifecycleService relationLifecycle,
                       AdminAuditRecorder audit) {
        this.teamRepository = teamRepository;
        this.departmentService = departmentService;
        this.userDepartmentService = userDepartmentService;
        this.userFacts = userFacts;
        this.permissions = permissions;
        this.currentOperatorProvider = currentOperatorProvider;
        this.userLifecycleLock = userLifecycleLock;
        this.relationLifecycle = relationLifecycle;
        this.audit = audit;
    }

    /**
     * 分页读取团队集合；空结果是成功的空集合。
     *
     * <p>摘要字段与排序键都由仓储查询决定：分页查询交给数据库，服务层不再取回完整实体
     * 再裁剪，也不再在内存里重排。
     */
    @Transactional(readOnly = true)
    public PageResult<TeamSummary> readTeams(String name, Integer page, Integer size) {
        requireView(currentOperatorProvider.currentOperator());
        Pageable pageable = PageRequest.of(toPageIndex(page), toPageSize(size));
        Page<TeamSummary> found = teamRepository.findSummaries(
                RecordStatus.ENABLED, name == null ? "" : name.trim(), pageable);
        return new PageResult<>(found.getContent(), found.getNumber(), found.getSize(), found.getTotalElements(), !found.hasNext());
    }

    /** 团队数：按团队记录计数，不因成员关系重复计数。 */
    @Transactional(readOnly = true)
    public CountResult countTeams() {
        requireView(currentOperatorProvider.currentOperator());
        return new CountResult(teamRepository.countByStatus(RecordStatus.ENABLED));
    }

    /** 读取单个团队详情；不存在的团队返回 {@code NOT_FOUND}。 */
    @Transactional(readOnly = true)
    public TeamDetail readTeam(Integer teamId) {
        requireView(currentOperatorProvider.currentOperator());
        return toDetail(requireEnabledTeam(teamId));
    }

    /**
     * 在已存在部门下创建团队并任命负责人。
     *
     * <p>字段先于授权校验：缺部门是「请求不成立」，与「你是谁」无关；而带着完整请求的
     * 员工一定拿到 {@code FORBIDDEN}，不会因为身份而被改成别的错误。
     */
    @Transactional(isolation = Isolation.READ_COMMITTED)
    public TeamDetail createTeam(CreateTeamRequest request) {
        UserFact actor = currentOperatorProvider.currentOperator();
        AuditEvent failure = AuditEvent.failure(actor.id(), AuditAction.TEAM_CREATE, null,
                AuditSnapshot.of("teamName", request.teamName()));
        try {
            if (request.deptId() == null) {
                throw new BusinessException("VALIDATION_FAILED", 400, "请求参数校验失败",
                        Map.of("deptId", "所属部门不能为空"));
            }
            // 基准资格不依赖目标：团队长/员工在读取部门之前就被拒绝。
            permissions.require(actor, PermissionOperation.edit, PermissionResource.team, noFacts());
            boolean unconditional = actor.role() == Role.ADMIN || actor.role() == Role.FOUNDER;
            // 任命负责人时先锁目标用户，再锁部门；无负责人时不产生用户锁。
            lockLeaderBeforeAppointment(request.leaderId());
            Department department = lockDepartmentForWrite(request.deptId(), unconditional);
            if (!isWithinOrganizationBoundary(actor, department)) {
                throw BusinessException.forbidden();
            }
            Long leaderId = requireExistingLeader(request.leaderId());
            requireLeaderBelongsToDepartment(leaderId, department.getDeptId());
            Team created = teamRepository.save(new Team(request.teamName().trim(), department.getDeptId(), leaderId));
            audit.record(actor.id(), AuditAction.TEAM_CREATE, created.getTeamId().longValue(),
                    AuditSnapshot.empty(), AuditSnapshots.team(created));
            return toDetail(created);
        } catch (RuntimeException ex) {
            audit.failure(failure, ex);
            throw ex;
        }
    }

    /**
     * 修改团队名称与负责人。
     *
     * <p>请求中出现部门标识字段（包括 null）时按改属请求拒绝。此判断先于授权与更新的任何一步：
     * 改属不是「无权做某事」，而是「不存在这件事」——任何角色都不得放行，管理员也不例外。
     *
     * <p>名称与负责人共用此入口，但授权按「字段是否发生有效变化」判定：团队长只可修改本人负责团队
     * 的名称；其回传与现值一致的负责人不构成本次任命，若改任或清空则拒绝。负责人未变化时也不重复
     * 执行任命校验，避免历史负责人事实把一次改名误判为任命。
     */
    @Transactional(isolation = Isolation.READ_COMMITTED)
    public TeamDetail updateTeam(Integer teamId, UpdateTeamRequest request) {
        UserFact actor = currentOperatorProvider.currentOperator();
        AuditEvent failure = AuditEvent.failure(actor.id(), AuditAction.TEAM_UPDATE,
                teamId == null ? null : teamId.longValue(),
                AuditSnapshot.of("teamName", request.teamName()));
        try {
            if (request.departmentSpecified()) {
                throw BusinessException.forbidden();
            }
            if (teamId == null) {
                throw new BusinessException("NOT_FOUND", 404, "团队不存在");
            }
            boolean unconditional = requireTeamUpdateBase(actor);
            // 先锁请求中出现的负责人用户，再进入部门锁；Team 实体仍在锁后首次载入。
            lockLeaderBeforeAppointment(request.leaderId());
            // 锁语句本身按 teamId 子查询取当前部门，是事务内首次数据库写；Team 实体
            // 必须在锁之后首次载入，不能先查实体再靠“重读”碰一级缓存。
            if (departmentService.lockDepartmentOfTeam(teamId) == 0) {
                throw targetDependentNotFound(unconditional);
            }
            Integer deptId = teamRepository.findDeptIdByTeamIdAndStatus(teamId, RecordStatus.ENABLED)
                    .orElseThrow(() -> targetDependentNotFound(unconditional));
            Team team = requireEnabledTeamForWrite(teamId, unconditional);
            Department department = departmentService.findEnabledDepartment(deptId)
                    .orElseThrow(() -> targetDependentNotFound(unconditional));
            requireTeamUpdatePermission(actor, team, department);

            AuditSnapshot before = AuditSnapshots.team(team);
            boolean leaderChanged = !Objects.equals(request.leaderId(), team.getLeaderId());
            if (actor.role() == Role.TEAM_LEAD && leaderChanged) {
                throw BusinessException.forbidden();
            }
            if (leaderChanged) {
                Long leaderId = requireExistingLeader(request.leaderId());
                requireLeaderBelongsToDepartment(leaderId, team.getDeptId());
                team.setLeaderId(leaderId);
            }
            team.setTeamName(request.teamName().trim());
            TeamDetail saved = toDetail(teamRepository.save(team));
            audit.record(actor.id(), AuditAction.TEAM_UPDATE, teamId.longValue(),
                    before, AuditSnapshots.team(team));
            return saved;
        } catch (RuntimeException ex) {
            audit.failure(failure, ex);
            throw ex;
        }
    }

    /**
     * 逻辑删除团队；不改属、不物理删除团队或用户，但同事务失效有效成员关系。
     *
     * <p>先锁团队所属部门再校验负责人：团队成员新增也以该部门行为串行化点。
     * 不先锁部门就只停用团队，会在“新增已读到旧团队、停用已提交”的窗口里留下
     * 指向已停用团队的有效关系。
     */
    @Transactional
    public void deleteTeam(Integer teamId) {
        UserFact actor = currentOperatorProvider.currentOperator();
        AuditEvent failure = AuditEvent.failure(actor.id(), AuditAction.TEAM_DISABLE,
                teamId == null ? null : teamId.longValue(),
                AuditSnapshot.of("status", "DISABLED"));
        try {
            Integer deptId = teamRepository.findDeptIdByTeamIdAndStatus(teamId, RecordStatus.ENABLED)
                    .orElseThrow(() -> new BusinessException("NOT_FOUND", 404, "团队不存在"));
            Department department = departmentService.lockEnabledDepartment(deptId);
            Team team = requireEnabledTeam(teamId);
            if (!Objects.equals(team.getDeptId(), deptId)) {
                throw new BusinessException("NOT_FOUND", 404, "团队不存在");
            }
            requireTeamMaintenance(actor, team, department);
            AuditSnapshot before = AuditSnapshots.team(team);
            team.setStatus(RecordStatus.DISABLED);
            teamRepository.save(team);
            relationLifecycle.disableTeamRelationsForTeam(teamId);
            audit.record(actor.id(), AuditAction.TEAM_DISABLE, teamId.longValue(),
                    before, AuditSnapshots.team(team));
        } catch (RuntimeException ex) {
            audit.failure(failure, ex);
            throw ex;
        }
    }

    /**
     * 跨模块只读事实：按标识读取仍有效的团队。
     *
     * <p><b>这是模块内部事实入口，不做鉴权。</b>调用方属于另一个领域，应在自己的
     * 用例里完成授权；本方法只回答「团队是否存在、属于哪个部门、负责人是谁」。
     * 返回窄记录而不是实体，避免其它模块读到可变字段或写回团队。
     *
     * <p>见 {@code standard--backend-server-foundation} 的跨领域调用边界。
     */
    @Transactional(readOnly = true)
    public Optional<TeamFact> findEnabledTeamFact(Integer teamId) {
        if (teamId == null || teamId <= 0) {
            return Optional.empty();
        }
        return teamRepository.findByTeamIdAndStatus(teamId, RecordStatus.ENABLED)
                .map(team -> new TeamFact(team.getTeamId(), team.getDeptId(), team.getLeaderId()));
    }

    /**
     * 跨模块只读事实：以标量查询读取仍有效团队的定位，不载入 {@link Team} 实体。
     *
     * <p>成员维护在锁部门之前用它定位团队，锁后再用它确认部门未变；随后授权重查
     * 才首次载入 Team 实体，取得的是等待部门锁期间已提交的当前负责人，而不是锁前
     * 一级缓存中的旧对象。普通只读展示仍走 {@link #findEnabledTeamFact(Integer)}。
     */
    @Transactional(readOnly = true)
    public Optional<TeamFact> findEnabledTeamLocation(Integer teamId) {
        if (teamId == null || teamId <= 0) {
            return Optional.empty();
        }
        return teamRepository.findLocationByTeamIdAndStatus(teamId, RecordStatus.ENABLED)
                .map(location -> new TeamFact(
                        location.getTeamId(), location.getDeptId(), location.getLeaderId()));
    }

    /**
     * 跨模块只读事实：该部门下仍有效团队的标识集合。
     *
     * <p>与 {@link #findEnabledTeamFact(Integer)} 一样，这是无鉴权的内部事实入口；
     * 只返回标识，不复制团队名称、负责人或状态。调用方负责自己的权限判定。
     */
    @Transactional(readOnly = true)
    public List<Integer> enabledTeamIdsOfDepartment(Integer deptId) {
        if (deptId == null || deptId <= 0) {
            return List.of();
        }
        return teamRepository.findByDeptIdAndStatus(deptId, RecordStatus.ENABLED).stream()
                .map(Team::getTeamId)
                .toList();
    }

    /** 跨模块使用的团队只读事实：标识、所属部门与负责人。 */
    public record TeamFact(int teamId, int deptId, Long leaderId) {
    }

    private void requireView(UserFact actor) {
        permissions.require(actor, PermissionOperation.view, PermissionResource.team, noFacts());
    }

    private Team requireEnabledTeam(Integer teamId) {
        if (teamId == null) {
            throw new BusinessException("NOT_FOUND", 404, "团队不存在");
        }
        return teamRepository.findByTeamIdAndStatus(teamId, RecordStatus.ENABLED)
                .orElseThrow(() -> new BusinessException("NOT_FOUND", 404, "团队不存在"));
    }

    /**
     * 团队修改的基准资格：不读取目标团队，先看矩阵/角色。
     *
     * @return 是否是无条件授权（管理员/创始人且矩阵 mng）；其余通过者均依赖目标事实
     */
    private boolean requireTeamUpdateBase(UserFact actor) {
        PermissionCriterion criterion = permissions.criterion(
                actor.role(), PermissionOperation.edit, PermissionResource.team);
        if (actor.role() == Role.EMPLOYEE || criterion == PermissionCriterion.stp) {
            throw BusinessException.forbidden();
        }
        if (criterion == PermissionCriterion.mng || criterion == PermissionCriterion.crt) {
            return criterion == PermissionCriterion.mng
                    && (actor.role() == Role.ADMIN || actor.role() == Role.FOUNDER);
        }
        throw BusinessException.forbidden();
    }

    /**
     * 目标依赖写入先锁部门；部门在锁时已不可用时，无权者不获得 404 存在性信息。
     */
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

    private Team requireEnabledTeamForWrite(Integer teamId, boolean unconditional) {
        Optional<Team> found = teamRepository.findByTeamIdAndStatus(teamId, RecordStatus.ENABLED);
        if (found.isEmpty()) {
            throw targetDependentNotFound(unconditional);
        }
        return found.get();
    }

    private static BusinessException targetDependentNotFound(boolean unconditional) {
        return unconditional
                ? new BusinessException("NOT_FOUND", 404, "团队不存在")
                : BusinessException.forbidden();
    }

    /**
     * 团队修改的字段级判定：权限矩阵基础准则 + 组织边界。
     *
     * <p>团队长的 {@code crt:edit:team} 来自权威矩阵，只覆盖本人负责团队；该准则在此仅支撑
     * 名称修改，负责人变化由 {@link #updateTeam} 另行拒绝。部门老总仍限本人负责部门；员工由
     * 矩阵拦截或组织边界拒绝。管理员与创始人保留全局范围，但仍不能改属或绕过负责人职位上限。
     */
    private void requireTeamUpdatePermission(UserFact actor, Team team, Department department) {
        permissions.require(actor, PermissionOperation.edit, PermissionResource.team,
                ownedBy(team.getLeaderId()));
        if (actor.role() == Role.TEAM_LEAD) {
            if (!Objects.equals(team.getLeaderId(), actor.id())) {
                throw BusinessException.forbidden();
            }
            return;
        }
        if (!isWithinOrganizationBoundary(actor, department)) {
            throw BusinessException.forbidden();
        }
    }

    /**
     * 团队生命周期维护的判定（删除等）：权限矩阵基础准则 + 组织边界。
     *
     * <p>团队长即便在矩阵上拿到自己团队的 {@code crt:edit:team}，也不因此获得删除团队、
     * 创建团队、任命负责人或改属的授权；该准则只支撑本人负责团队的名称修改与成员关系维护。
     */
    private void requireTeamMaintenance(UserFact actor, Team team, Department department) {
        permissions.require(actor, PermissionOperation.edit, PermissionResource.team,
                ownedBy(team.getLeaderId()));
        if (!isWithinOrganizationBoundary(actor, department)) {
            throw BusinessException.forbidden();
        }
    }

    /** 组织边界：管理员与创始人全局放行；部门老总仅限本人负责的部门；其余一律不放行。 */
    private boolean isWithinOrganizationBoundary(UserFact actor, Department department) {
        if (actor.role() == Role.ADMIN || actor.role() == Role.FOUNDER) {
            return true;
        }
        if (actor.role() == Role.DEPARTMENT_HEAD) {
            return department.getLeaderId() != null && department.getLeaderId() == actor.id();
        }
        return false;
    }

    /**
     * 任命或改任负责人前先锁被任命用户。
     *
     * <p>该用户锁与离职、职位更新共用同一端口；必须先于部门锁与团队锁取得。
     * 负责人未变化时仍会锁一次，避免“同一请求先读后判”产生新的锁序分支。
     */
    private void lockLeaderBeforeAppointment(Long leaderId) {
        if (leaderId != null) {
            userLifecycleLock.lock(leaderId);
        }
    }

    /**
     * 校验被指定的负责人：有效用户，且职位不高于团队层级。
     *
     * <p>未指定（空）沿用现有清空语义；指定了但用户不存在返回 {@code NOT_FOUND}，
     * 用户存在但职位不是团队长返回 {@code VALIDATION_FAILED} 并定位 {@code leaderId}。
     * 管理员、创始人、部门老总与员工均不能担任团队负责人；任命不改变职位或矩阵。
     */
    private Long requireExistingLeader(Long leaderId) {
        if (leaderId == null) {
            return null;
        }
        UserFact leader = userFacts.findUserFact(leaderId)
                .orElseThrow(() -> new BusinessException("NOT_FOUND", 404, "指定的负责人不存在"));
        if (!OrganizationPositionLimits.allowsTeamLeader(leader.role())) {
            throw BusinessException.invalid("leaderId", "团队负责人职位必须为团队长");
        }
        return leaderId;
    }

    /**
     * 负责人必须已属于团队所属部门。
     *
     * <p>这里刻意不自动补建部门关系：自动补建会把「校验失败」变成一条悄悄写下的归属，
     * 而归属该由人来决定。
     */
    private void requireLeaderBelongsToDepartment(Long leaderId, Integer deptId) {
        if (leaderId == null) {
            return;
        }
        if (!userDepartmentService.lockActiveMembership(leaderId, deptId)) {
            throw new BusinessException("VALIDATION_FAILED", 400, "请求参数校验失败",
                    Map.of("leaderId", "负责人必须属于团队所属部门"));
        }
    }

    private TeamDetail toDetail(Team team) {
        Long leaderId = team.getLeaderId();
        String leaderName = leaderId == null ? null : userFacts.realNameOf(leaderId).orElse(null);
        String deptName = departmentService.findEnabledDepartment(team.getDeptId())
                .map(Department::getDeptName)
                .orElse(null);
        return new TeamDetail(
                team.getTeamId(),
                team.getTeamName(),
                team.getDeptId(),
                deptName,
                leaderId,
                leaderName,
                team.getStatus().name(),
                team.getCreatedAt());
    }

    private static ResourceFacts noFacts() {
        return new ResourceFacts(null, List.of());
    }

    private ResourceFacts ownedBy(Long ownerId) {
        return new ResourceFacts(ownerId == null ? null : userFacts.findUserFact(ownerId).orElse(null), List.of());
    }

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
