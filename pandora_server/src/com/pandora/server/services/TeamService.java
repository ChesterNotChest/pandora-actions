package com.pandora.server.services;

import com.pandora.server.repositories.TeamRepository;
import com.pandora.server.requests.CountResult;
import com.pandora.server.requests.CreateTeamRequest;
import com.pandora.server.requests.PageResult;
import com.pandora.server.requests.TeamDetail;
import com.pandora.server.requests.TeamSummary;
import com.pandora.server.requests.UpdateTeamRequest;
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
import java.util.Map;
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

    public TeamService(TeamRepository teamRepository,
                       DepartmentService departmentService,
                       UserDepartmentService userDepartmentService,
                       UserFacts userFacts,
                       PermissionService permissions,
                       CurrentOperatorProvider currentOperatorProvider) {
        this.teamRepository = teamRepository;
        this.departmentService = departmentService;
        this.userDepartmentService = userDepartmentService;
        this.userFacts = userFacts;
        this.permissions = permissions;
        this.currentOperatorProvider = currentOperatorProvider;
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
    @Transactional
    public TeamDetail createTeam(CreateTeamRequest request) {
        UserFact actor = currentOperatorProvider.currentOperator();
        if (request.deptId() == null) {
            throw new BusinessException("VALIDATION_FAILED", 400, "请求参数校验失败",
                    Map.of("deptId", "所属部门不能为空"));
        }
        Department department = departmentService.requireEnabledDepartment(request.deptId());
        permissions.require(actor, PermissionOperation.edit, PermissionResource.team, noFacts());
        if (!isWithinOrganizationBoundary(actor, department)) {
            throw BusinessException.forbidden();
        }
        Long leaderId = requireExistingLeader(request.leaderId());
        requireLeaderBelongsToDepartment(leaderId, department.getDeptId());
        Team created = teamRepository.save(new Team(request.teamName().trim(), department.getDeptId(), leaderId));
        return toDetail(created);
    }

    /**
     * 修改团队名称与负责人。
     *
     * <p>请求中出现部门标识字段（包括 null）时按改属请求拒绝。此判断先于授权与更新的任何一步：
     * 改属不是「无权做某事」，而是「不存在这件事」——任何角色都不得放行，管理员也不例外。
     */
    @Transactional
    public TeamDetail updateTeam(Integer teamId, UpdateTeamRequest request) {
        UserFact actor = currentOperatorProvider.currentOperator();
        Team team = requireEnabledTeam(teamId);
        if (request.departmentSpecified()) {
            throw BusinessException.forbidden();
        }
        Department department = departmentService.requireEnabledDepartment(team.getDeptId());
        requireTeamMaintenance(actor, team, department);
        Long leaderId = requireExistingLeader(request.leaderId());
        requireLeaderBelongsToDepartment(leaderId, team.getDeptId());
        team.setTeamName(request.teamName().trim());
        team.setLeaderId(leaderId);
        return toDetail(teamRepository.save(team));
    }

    /** 逻辑删除团队；不改属、不物理删除，也不牵连用户或团队成员关系记录。 */
    @Transactional
    public void deleteTeam(Integer teamId) {
        UserFact actor = currentOperatorProvider.currentOperator();
        Team team = requireEnabledTeam(teamId);
        Department department = departmentService.requireEnabledDepartment(team.getDeptId());
        requireTeamMaintenance(actor, team, department);
        team.setStatus(RecordStatus.DISABLED);
        teamRepository.save(team);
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
     * 团队维护的完整判定：权限矩阵基础准则 + 组织边界。
     *
     * <p>团队长即便在矩阵上拿到自己团队的 {@code crt:edit:team}，也过不了组织边界 ——
     * 那条准则支撑的是「本人负责团队的成员关系维护」（属团队成员模块），
     * 不构成创建团队、任命负责人或改属的授权。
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
     * 校验被指定的负责人：有效用户，且职位不高于团队层级。
     *
     * <p>未指定（空）沿用现有清空语义；指定了但用户不存在返回 {@code NOT_FOUND}，
     * 用户存在但职位高于团队层级返回 {@code VALIDATION_FAILED} 并定位 {@code leaderId}。
     * 只设上限，较低职位仍可任命，不因任命改变职位或矩阵。
     */
    private Long requireExistingLeader(Long leaderId) {
        if (leaderId == null) {
            return null;
        }
        UserFact leader = userFacts.findUserFact(leaderId)
                .orElseThrow(() -> new BusinessException("NOT_FOUND", 404, "指定的负责人不存在"));
        if (!OrganizationPositionLimits.allowsTeamMemberOrLeader(leader.role())) {
            throw BusinessException.invalid("leaderId", "负责人职位高于团队层级");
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
        if (!userDepartmentService.userBelongsToDepartment(leaderId, deptId)) {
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
        return new ResourceFacts(userFacts.findUserFact(ownerId).orElse(null), List.of());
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
