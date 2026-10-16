package com.pandora.server.services;

import com.pandora.server.repositories.TeamRepository;
import com.pandora.server.requests.BusinessException;
import com.pandora.server.requests.CountResult;
import com.pandora.server.requests.CreateTeamRequest;
import com.pandora.server.requests.ErrorCode;
import com.pandora.server.requests.PageResult;
import com.pandora.server.requests.TeamDetail;
import com.pandora.server.requests.TeamSummary;
import com.pandora.server.requests.UpdateTeamRequest;
import com.pandora.server.schema.Department;
import com.pandora.server.schema.PermissionOperation;
import com.pandora.server.schema.PermissionResource;
import com.pandora.server.schema.PositionName;
import com.pandora.server.schema.RecordStatus;
import com.pandora.server.schema.Team;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Pageable;
import org.springframework.data.domain.Sort;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.Map;

/**
 * 团队模块的门面。
 *
 * <p>权限判定分两层，两层都必须过：权限矩阵的基础准则（按职位与资源配置），
 * 以及本模块的组织边界（部门老总仅限本人负责的部门）。只过一层就放行，等于让
 * 「完全放行」的配置吞掉组织范围，或让组织范围绕过配置。
 */
@Service
public class TeamService {

    private static final int DEFAULT_PAGE_SIZE = 20;

    private static final int MAX_PAGE_SIZE = 100;

    private static final Sort STABLE_SORT = Sort.by(Sort.Order.asc("teamName"), Sort.Order.asc("teamId"));

    private final TeamRepository teamRepository;

    private final DepartmentService departmentService;

    private final UserDepartmentService userDepartmentService;

    private final UserFacts userFacts;

    private final PermissionGate permissionGate;

    private final CurrentOperatorProvider currentOperatorProvider;

    public TeamService(TeamRepository teamRepository,
                       DepartmentService departmentService,
                       UserDepartmentService userDepartmentService,
                       UserFacts userFacts,
                       PermissionGate permissionGate,
                       CurrentOperatorProvider currentOperatorProvider) {
        this.teamRepository = teamRepository;
        this.departmentService = departmentService;
        this.userDepartmentService = userDepartmentService;
        this.userFacts = userFacts;
        this.permissionGate = permissionGate;
        this.currentOperatorProvider = currentOperatorProvider;
    }

    /** 分页读取团队集合；空结果是成功的空集合。 */
    @Transactional(readOnly = true)
    public PageResult<TeamSummary> readTeams(String name, Integer page, Integer size) {
        Operator operator = currentOperatorProvider.currentOperator();
        permissionGate.require(operator, PermissionResource.TEAM, PermissionOperation.VIEW, null);
        Pageable pageable = PageRequest.of(toPageIndex(page), toPageSize(size), STABLE_SORT);
        Page<Team> found = teamRepository.findByStatusAndTeamNameContaining(
                RecordStatus.ENABLED, name == null ? "" : name.trim(), pageable);
        return PageResult.of(found, this::toSummary);
    }

    /** 团队数：按团队记录计数，不因成员关系重复计数。 */
    @Transactional(readOnly = true)
    public CountResult countTeams() {
        Operator operator = currentOperatorProvider.currentOperator();
        permissionGate.require(operator, PermissionResource.TEAM, PermissionOperation.VIEW, null);
        return new CountResult(teamRepository.countByStatus(RecordStatus.ENABLED));
    }

    /** 读取单个团队详情；不存在的团队返回 {@code NOT_FOUND}。 */
    @Transactional(readOnly = true)
    public TeamDetail readTeam(Integer teamId) {
        Operator operator = currentOperatorProvider.currentOperator();
        permissionGate.require(operator, PermissionResource.TEAM, PermissionOperation.VIEW, null);
        Team team = requireEnabledTeam(teamId);
        return toDetail(team);
    }

    /**
     * 在已存在部门下创建团队并任命负责人。
     *
     * <p>字段先于授权校验：缺部门是「请求不成立」，与「你是谁」无关；而带着完整请求的
     * 员工一定拿到 {@code FORBIDDEN}，不会因为身份而被改成别的错误。
     */
    @Transactional
    public TeamDetail createTeam(CreateTeamRequest request) {
        Operator operator = currentOperatorProvider.currentOperator();
        if (request.deptId() == null) {
            throw new BusinessException(ErrorCode.VALIDATION_FAILED, "请求参数校验失败",
                    Map.of("deptId", "所属部门不能为空"));
        }
        Department department = departmentService.requireEnabledDepartment(request.deptId());
        if (!permissionGate.allows(operator, PermissionResource.TEAM, PermissionOperation.EDIT, null)
                || !isWithinOrganizationBoundary(operator, department)) {
            throw new BusinessException(ErrorCode.FORBIDDEN, PermissionGate.FORBIDDEN_MESSAGE);
        }
        Integer leaderId = requireExistingLeader(request.leaderId());
        requireLeaderBelongsToDepartment(leaderId, department.getDeptId());
        Team created = teamRepository.save(new Team(request.teamName().trim(), department.getDeptId(), leaderId));
        return toDetail(created);
    }

    /**
     * 修改团队名称与负责人。
     *
     * <p>请求中带有非空部门标识时按改属请求拒绝。此判断先于授权与更新的任何一步：
     * 改属不是「无权做某事」，而是「不存在这件事」——任何角色都不得放行，管理员也不例外。
     */
    @Transactional
    public TeamDetail updateTeam(Integer teamId, UpdateTeamRequest request) {
        Operator operator = currentOperatorProvider.currentOperator();
        Team team = requireEnabledTeam(teamId);
        if (request.deptId() != null) {
            throw new BusinessException(ErrorCode.FORBIDDEN, PermissionGate.FORBIDDEN_MESSAGE);
        }
        Department department = departmentService.requireEnabledDepartment(team.getDeptId());
        requireTeamMaintenance(operator, team, department);
        Integer leaderId = requireExistingLeader(request.leaderId());
        requireLeaderBelongsToDepartment(leaderId, team.getDeptId());
        team.setTeamName(request.teamName().trim());
        team.setLeaderId(leaderId);
        return toDetail(teamRepository.save(team));
    }

    /** 逻辑删除团队；不改属、不物理删除，也不牵连用户或团队成员关系记录。 */
    @Transactional
    public void deleteTeam(Integer teamId) {
        Operator operator = currentOperatorProvider.currentOperator();
        Team team = requireEnabledTeam(teamId);
        Department department = departmentService.requireEnabledDepartment(team.getDeptId());
        requireTeamMaintenance(operator, team, department);
        team.setStatus(RecordStatus.DISABLED);
        teamRepository.save(team);
    }

    private Team requireEnabledTeam(Integer teamId) {
        if (teamId == null) {
            throw new BusinessException(ErrorCode.NOT_FOUND, "团队不存在");
        }
        return teamRepository.findByTeamIdAndStatus(teamId, RecordStatus.ENABLED)
                .orElseThrow(() -> new BusinessException(ErrorCode.NOT_FOUND, "团队不存在"));
    }

    /**
     * 团队维护的完整判定：权限矩阵基础准则 + 组织边界。
     *
     * <p>团队长即便在矩阵上拿到自己团队的 {@code crt:edit:team}，也过不了组织边界 ——
     * 那条准则支撑的是「本人负责团队的成员关系维护」（属团队成员模块），
     * 不构成创建团队、任命负责人或改属的授权。
     */
    private void requireTeamMaintenance(Operator operator, Team team, Department department) {
        if (!permissionGate.allows(operator, PermissionResource.TEAM, PermissionOperation.EDIT, team.getLeaderId())) {
            throw new BusinessException(ErrorCode.FORBIDDEN, PermissionGate.FORBIDDEN_MESSAGE);
        }
        if (!isWithinOrganizationBoundary(operator, department)) {
            throw new BusinessException(ErrorCode.FORBIDDEN, PermissionGate.FORBIDDEN_MESSAGE);
        }
    }

    /** 组织边界：管理员与创始人全局放行；部门老总仅限本人负责的部门；其余一律不放行。 */
    private boolean isWithinOrganizationBoundary(Operator operator, Department department) {
        if (operator.positionName().isAdministratorOrFounder()) {
            return true;
        }
        if (operator.positionName() == PositionName.DEPARTMENT_HEAD) {
            return department.getLeaderId() != null && department.getLeaderId().equals(operator.userId());
        }
        return false;
    }

    private Integer requireExistingLeader(Integer leaderId) {
        if (leaderId == null) {
            return null;
        }
        if (!userFacts.exists(leaderId)) {
            throw new BusinessException(ErrorCode.NOT_FOUND, "指定的负责人不存在");
        }
        return leaderId;
    }

    /**
     * 负责人必须已属于团队所属部门。
     *
     * <p>这里刻意不自动补建部门关系：自动补建会把「校验失败」变成一条悄悄写下的归属，
     * 而归属该由人来决定。
     */
    private void requireLeaderBelongsToDepartment(Integer leaderId, Integer deptId) {
        if (leaderId == null) {
            return;
        }
        if (!userDepartmentService.userBelongsToDepartment(leaderId, deptId)) {
            throw new BusinessException(ErrorCode.VALIDATION_FAILED, "请求参数校验失败",
                    Map.of("leaderId", "负责人必须属于团队所属部门"));
        }
    }

    private TeamSummary toSummary(Team team) {
        return new TeamSummary(team.getTeamId(), team.getTeamName(), team.getDeptId(), team.getLeaderId());
    }

    private TeamDetail toDetail(Team team) {
        Integer leaderId = team.getLeaderId();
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
