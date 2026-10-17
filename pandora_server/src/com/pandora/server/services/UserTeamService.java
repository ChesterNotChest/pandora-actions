package com.pandora.server.services;

import com.pandora.server.repositories.UserTeamRepository;
import com.pandora.server.requests.PageResponse;
import com.pandora.server.requests.UserTeamRelationResponse;
import com.pandora.server.schema.UserTeam;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;

/**
 * 用户—团队关系模块的门面：团队成员关系的双向读取与维护。
 *
 * <p>维护资格由 {@link UserTeamPermission} 判定（矩阵团队增改列 + 组织边界），
 * 用户与团队的存在性、团队负责人与所属部门由 {@link OrganizationFacts} 提供。
 *
 * <p>两条不变量：
 * <ol>
 *   <li><b>成员必须归属团队所属部门。</b>不满足时 {@code VALIDATION_FAILED}，
 *       不自动补建用户—部门关系 —— 补建会把一次失败伪装成成功，并让部门归属
 *       在无人察觉时变化。</li>
 *   <li><b>维护成员不授予其它权限。</b>不改变用户资料、任务或审核的任何判定，
 *       也不因此扩大操作者的可见范围。</li>
 * </ol>
 *
 * <p>见 openspec/specs/backend--user-team/spec.md 与
 * openspec/specs/frontend--admin-organization/spec.md。
 */
@Service
public class UserTeamService {

    private final UserTeamRepository repository;
    private final OrganizationFacts organizationFacts;
    private final UserTeamPermission permission;

    public UserTeamService(UserTeamRepository repository,
                           OrganizationFacts organizationFacts,
                           UserTeamPermission permission) {
        this.repository = repository;
        this.organizationFacts = organizationFacts;
        this.permission = permission;
    }

    // ── 维护 ─────────────────────────────────────────────────────

    /**
     * 为团队新增一名成员。
     *
     * <p>重复提交同一对标识保持成功幂等：不新增第二条关系，也不返回状态冲突。
     * 曾移除过的成员会复活同一行。
     */
    @Transactional
    public UserTeamRelationResponse addMember(long actorId, long teamId, long userId) {
        requireTeam(teamId);
        requireMaintainer(actorId, teamId);
        if (!organizationFacts.userExists(userId)) {
            throw ApiException.userNotFound();
        }
        requireMemberInTeamDepartment(teamId, userId);

        UserTeam relation = repository.findByUserIdAndTeamId(userId, teamId).orElse(null);
        if (relation == null) {
            repository.save(UserTeam.create(userId, teamId));
        } else if (relation.isDisabled()) {
            relation.enable();
            repository.save(relation);
        }
        return new UserTeamRelationResponse(userId, teamId);
    }

    /**
     * 移除一名团队成员。
     *
     * <p>只置失效，不删除用户、团队或其它团队归属。目标关系本就不存在（或已失效）时
     * 保持成功幂等 —— 重复移除不是错误，也不影响任何其它关系。
     */
    @Transactional
    public void removeMember(long actorId, long teamId, long userId) {
        requireTeam(teamId);
        requireMaintainer(actorId, teamId);
        repository.findByUserIdAndTeamId(userId, teamId)
                .filter(relation -> !relation.isDisabled())
                .ifPresent(relation -> {
                    relation.disable();
                    repository.save(relation);
                });
    }

    // ── 读取 ─────────────────────────────────────────────────────

    /**
     * 按团队读取成员关系，分页。
     *
     * <p>团队查看在矩阵中对五个职位都是完全放行，故本入口只要求已认证；
     * 操作者参数不参与判定，也不把「组织维护范围」当作「可见范围」。
     */
    @Transactional(readOnly = true)
    public PageResponse<UserTeamRelationResponse> membersOfTeam(long teamId, int page, int size) {
        Paging.requireValid(page, size);
        requireTeam(teamId);
        Page<UserTeam> found = repository.findByTeamIdAndDisabledFalseOrderByIdAsc(
                teamId, PageRequest.of(page, size));
        return toPage(found, page, size);
    }

    /**
     * 按用户读取团队归属，分页。
     *
     * <p>与 {@link #membersOfTeam} 是同一关系的两个方向：两向结果对同一条关系必须一致，
     * 不为查询方向改变归属事实。
     */
    @Transactional(readOnly = true)
    public PageResponse<UserTeamRelationResponse> teamsOfUser(long userId, int page, int size) {
        Paging.requireValid(page, size);
        if (!organizationFacts.userExists(userId)) {
            throw ApiException.userNotFound();
        }
        Page<UserTeam> found = repository.findByUserIdAndDisabledFalseOrderByIdAsc(
                userId, PageRequest.of(page, size));
        return toPage(found, page, size);
    }

    // ── 内部 ─────────────────────────────────────────────────────

    private void requireTeam(long teamId) {
        if (!organizationFacts.teamExists(teamId)) {
            throw ApiException.teamNotFound();
        }
    }

    private void requireMaintainer(long actorId, long teamId) {
        if (!permission.canMaintainMembers(actorId, teamId)) {
            throw ApiException.forbidden();
        }
    }

    /**
     * 成员的用户—部门关系必须包含团队所属部门。
     *
     * <p>团队未归属部门同样拒绝：无法核验一致性时放行，等于让这条约束失效。
     */
    private void requireMemberInTeamDepartment(long teamId, long userId) {
        Long departmentId = organizationFacts.departmentOfTeam(teamId);
        if (departmentId == null) {
            throw ApiException.validation("teamId", "团队未归属部门，无法维护成员关系");
        }
        if (!organizationFacts.userInDepartment(userId, departmentId)) {
            throw ApiException.validation("userId", "用户不归属团队所属部门");
        }
    }

    private PageResponse<UserTeamRelationResponse> toPage(Page<UserTeam> found, int page, int size) {
        List<UserTeamRelationResponse> items = found.getContent().stream()
                .map(relation -> new UserTeamRelationResponse(
                        relation.getUserId(), relation.getTeamId()))
                .toList();
        return PageResponse.of(items, page, size, found.getTotalElements());
    }
}
