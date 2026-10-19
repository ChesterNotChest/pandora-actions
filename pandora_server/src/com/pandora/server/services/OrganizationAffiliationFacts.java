package com.pandora.server.services;

import com.pandora.server.ports.UserAffiliationFacts;
import com.pandora.server.repositories.DepartmentRepository;
import com.pandora.server.repositories.TeamRepository;
import com.pandora.server.repositories.UserDepartmentRepository;
import com.pandora.server.repositories.UserTeamRepository;
import com.pandora.server.requests.DepartmentSummary;
import com.pandora.server.requests.TeamSummary;
import com.pandora.server.requests.UserDepartmentEntry;
import com.pandora.server.schema.Department;
import com.pandora.server.schema.Position;
import com.pandora.server.schema.RecordStatus;
import com.pandora.server.schema.Team;
import com.pandora.server.schema.UserTeam;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.function.Function;
import java.util.stream.Collectors;

/**
 * 组织/关系模块对用户详情与职位变更提供的窄只读事实实现。
 *
 * <p>本类只读用户—部门、用户—团队、部门与团队四张表，并且只使用已经表达
 * “启用”条件的数据访问方法：用户—部门关系按 {@link RecordStatus#ENABLED} 取，
 * 用户—团队关系按 {@code disabled = false} 取，部门/团队再按启用状态取。
 * 不写关系，不把负责人关系混入成员归属，也不在用户表复制归属。
 *
 * <p>普通成员与负责人分别判定：普通成员复用 {@link OrganizationPositionLimits}
 * 的成员上限 helper；负责人独立调用 {@code allowsDepartmentLeader} /
 * {@code allowsTeamLeader} 做精确职位核验，不能只靠成员上限。用户模块只拿到
 * {@code fitsPosition} 的结论。
 *
 * <p>本类刻意不依赖 {@code OrganizationFacts}/{@code OrganizationModuleFacts}：
 * 后者由组织模块维护，本次只新增独立的窄事实实现，避免与并行修改冲突。
 */
@Component
@Transactional(readOnly = true)
public class OrganizationAffiliationFacts implements UserAffiliationFacts {

    private final UserDepartmentRepository userDepartments;
    private final UserTeamRepository userTeams;
    private final DepartmentRepository departments;
    private final TeamRepository teams;

    public OrganizationAffiliationFacts(UserDepartmentRepository userDepartments,
                                        UserTeamRepository userTeams,
                                        DepartmentRepository departments,
                                        TeamRepository teams) {
        this.userDepartments = userDepartments;
        this.userTeams = userTeams;
        this.departments = departments;
        this.teams = teams;
    }

    @Override
    public Affiliations find(long userId) {
        List<Integer> departmentIds = userDepartments
                .findEntriesByUserId(userId, RecordStatus.ENABLED)
                .stream()
                .map(UserDepartmentEntry::deptId)
                .distinct()
                .sorted()
                .toList();

        List<Integer> teamIds = userTeams
                .findAllByUserIdAndDisabledFalseOrderByIdAsc(userId)
                .stream()
                .map(UserTeam::getTeamId)
                .distinct()
                .sorted()
                .toList();

        Map<Integer, Department> activeDepartments = departmentIds.isEmpty()
                ? Map.of()
                : departments.findByDeptIdInAndStatus(departmentIds, RecordStatus.ENABLED)
                        .stream()
                        .collect(Collectors.toMap(Department::getDeptId, Function.identity()));

        List<DepartmentSummary> departmentRefs = departmentIds.stream()
                .map(activeDepartments::get)
                .filter(Objects::nonNull)
                .map(department -> new DepartmentSummary(
                        department.getDeptId(), department.getDeptName(), department.getLeaderId()))
                .toList();

        Map<Integer, Team> activeTeams = teamIds.isEmpty()
                ? Map.of()
                : teams.findByTeamIdInAndStatus(teamIds, RecordStatus.ENABLED)
                        .stream()
                        .collect(Collectors.toMap(Team::getTeamId, Function.identity()));

        List<TeamSummary> teamRefs = teamIds.stream()
                .map(activeTeams::get)
                .filter(Objects::nonNull)
                .map(team -> new TeamSummary(
                        team.getTeamId(), team.getTeamName(), team.getDeptId(), team.getLeaderId()))
                .toList();

        List<Integer> ledDepartmentIds = departments
                .findByLeaderIdAndStatus(userId, RecordStatus.ENABLED)
                .stream()
                .map(Department::getDeptId)
                .sorted()
                .toList();

        List<Integer> ledTeamIds = teams
                .findByLeaderIdAndStatus(userId, RecordStatus.ENABLED)
                .stream()
                .map(Team::getTeamId)
                .sorted()
                .toList();

        return new Affiliations(departmentRefs, teamRefs, ledDepartmentIds, ledTeamIds);
    }

    @Override
    public boolean fitsPosition(long userId, Position position) {
        Affiliations affiliations = find(userId);
        boolean departmentMemberFits = affiliations.departments().isEmpty()
                || OrganizationPositionLimits.allowsDepartmentMember(position.role());
        boolean teamMemberFits = affiliations.teams().isEmpty()
                || OrganizationPositionLimits.allowsTeamMember(position.role());
        // 负责人不能复用成员上限：部门负责人只能恰好是部门老总，
        // 团队负责人只能恰好是团队长。负责人为空时不施加该条件。
        boolean departmentLeaderFits = affiliations.ledDepartmentIds().isEmpty()
                || OrganizationPositionLimits.allowsDepartmentLeader(position.role());
        boolean teamLeaderFits = affiliations.ledTeamIds().isEmpty()
                || OrganizationPositionLimits.allowsTeamLeader(position.role());
        return departmentMemberFits && teamMemberFits
                && departmentLeaderFits && teamLeaderFits;
    }
}
