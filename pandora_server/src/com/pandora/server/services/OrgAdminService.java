package com.pandora.server.services;

import com.pandora.server.repositories.DepartmentRepository;
import com.pandora.server.repositories.TeamRepository;
import com.pandora.server.repositories.UserDepartmentRepository;
import com.pandora.server.repositories.UserRepository;
import com.pandora.server.repositories.UserTeamRepository;
import com.pandora.server.schema.Department;
import com.pandora.server.schema.OrgDtos;
import com.pandora.server.schema.Position;
import com.pandora.server.schema.RecordStatus;
import com.pandora.server.schema.Team;
import com.pandora.server.schema.User;
import com.pandora.server.schema.UserDepartment;
import com.pandora.server.schema.UserDtos;
import com.pandora.server.schema.UserTeam;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.stream.Collectors;

/**
 * 组织架构的建立与呈现 —— 部门与团队的增改、逐级任命、树形结构。
 *
 * <p><b>逐级建立</b>（规格原文）：创始人创立部门并任命部门负责人；部门负责人
 * 在本部门内创建团队并任命团队负责人；团队负责人将人员加入本团队。
 *
 * <p><b>只在本级范围内进行</b>：任何一步都不得跨出本级。这里的「本级」不用
 * 部门对团队的包含关系来判断 —— 团队<b>没有</b>部门字段。判据落在人员关系上：
 * <ul>
 *   <li>建团队时，被任命的团队负责人必须<b>已经是我所负责部门的成员</b></li>
 *   <li>加成员时，我必须是<b>该团队的负责人</b></li>
 * </ul>
 * 这正是 {@code data-model} 那句「上下级来自人员关系，而不是来自部门对团队的
 * 包含」在写操作上的样子。
 *
 * <p><b>团队没有权限矩阵规则</b>（权威矩阵没有「团队」一列，见 {@code access-control}
 * 的已知缺口）。故这里的放行不查矩阵，而由上面两条本级判据直接管辖 ——
 * 取值与理由记在仓库根 {@code QUESTIONS.md} 的 Q-41。
 */
@Service
public class OrgAdminService {

    private final DepartmentRepository departmentRepository;
    private final TeamRepository teamRepository;
    private final UserRepository userRepository;
    private final UserDepartmentRepository userDepartmentRepository;
    private final UserTeamRepository userTeamRepository;
    private final OrgService orgService;

    public OrgAdminService(DepartmentRepository departmentRepository,
                           TeamRepository teamRepository,
                           UserRepository userRepository,
                           UserDepartmentRepository userDepartmentRepository,
                           UserTeamRepository userTeamRepository,
                           OrgService orgService) {
        this.departmentRepository = departmentRepository;
        this.teamRepository = teamRepository;
        this.userRepository = userRepository;
        this.userDepartmentRepository = userDepartmentRepository;
        this.userTeamRepository = userTeamRepository;
        this.orgService = orgService;
    }

    // ── 部门 ──────────────────────────────────────────────────────

    @Transactional(readOnly = true)
    public List<OrgDtos.DepartmentView> departments() {
        return departmentRepository.findAllByRecordStatusOrderByIdAsc(RecordStatus.ACTIVE)
                .stream().map(this::toDepartmentView).toList();
    }

    /** 创立部门并任命负责人。创世人或管理员。 */
    @Transactional
    public OrgDtos.DepartmentView createDepartment(User actor, OrgDtos.SaveDepartmentRequest req) {
        requireFounderLevel(actor, "创立部门");
        requireUserIfPresent(req.leaderId());

        LocalDateTime now = LocalDateTime.now();
        Department dept = new Department();
        dept.setName(req.name());
        dept.setLeaderId(req.leaderId());
        dept.setRecordStatus(RecordStatus.ACTIVE);
        dept.setCreatedAt(now);
        dept.setUpdatedAt(now);
        Department saved = departmentRepository.save(dept);

        // 任命即归属：负责人自动成为本部门成员。这不是额外的业务规则，
        // 而是「本级」判据能成立的前提 —— 团队负责人得先是部门成员。
        if (req.leaderId() != null) {
            linkUserDepartment(req.leaderId(), saved.getId(), true, now);
        }
        return toDepartmentView(saved);
    }

    @Transactional
    public OrgDtos.DepartmentView updateDepartment(User actor, Long deptId,
                                                  OrgDtos.SaveDepartmentRequest req) {
        Department dept = requireDepartment(deptId);
        // 增改部门走矩阵的 dept:edit 一列（管理员 mng、创始人 mng、老总 crt…）
        requireDepartmentEdit(actor, dept);

        if (req.name() != null && !req.name().isBlank()) {
            dept.setName(req.name());
        }
        LocalDateTime now = LocalDateTime.now();
        if (req.leaderId() != null) {
            requireUserIfPresent(req.leaderId());
            dept.setLeaderId(req.leaderId());
            linkUserDepartment(req.leaderId(), deptId, true, now);
        }
        dept.setUpdatedAt(now);
        Department saved = departmentRepository.save(dept);
        return toDepartmentView(saved);
    }

    @Transactional
    public void disableDepartment(User actor, Long deptId) {
        Department dept = requireDepartment(deptId);
        requireDepartmentEdit(actor, dept);
        dept.setRecordStatus(RecordStatus.DISABLED);   // 逻辑删除
        dept.setUpdatedAt(LocalDateTime.now());
        departmentRepository.save(dept);
    }

    /** 部门负责人把人员加入本部门。 */
    @Transactional
    public OrgDtos.DepartmentView addDepartmentMember(User actor, Long deptId, Long userId) {
        Department dept = requireDepartment(deptId);
        if (!canManageDepartment(actor, dept)) {
            throw ApiException.forbidden("只能为自己负责的部门添加成员");
        }
        requireUser(userId);
        linkUserDepartment(userId, deptId, true, LocalDateTime.now());
        return toDepartmentView(dept);
    }

    @Transactional
    public OrgDtos.DepartmentView removeDepartmentMember(User actor, Long deptId, Long userId) {
        Department dept = requireDepartment(deptId);
        if (!canManageDepartment(actor, dept)) {
            throw ApiException.forbidden("只能为自己负责的部门移除成员");
        }
        linkUserDepartment(userId, deptId, false, LocalDateTime.now());
        return toDepartmentView(dept);
    }

    // ── 团队 ──────────────────────────────────────────────────────

    @Transactional(readOnly = true)
    public List<OrgDtos.TeamView> teams() {
        return teamRepository.findAllByRecordStatusOrderByIdAsc(RecordStatus.ACTIVE)
                .stream().map(this::toTeamView).toList();
    }

    /**
     * 在本部门内创建团队并任命负责人。
     *
     * <p>「本部门」不是团队上的一个字段，而是<b>被任命者的归属</b>：要任命的
     * 团队负责人必须已经是我所负责部门的成员。这样「部门负责人只能在本部门内
     * 建团队」这条约束无需团队的部门字段就能成立。
     */
    @Transactional
    public OrgDtos.TeamView createTeam(User actor, OrgDtos.SaveTeamRequest req) {
        requireUser(req.leaderId());

        if (!isTopLevel(actor)) {
            Set<Long> myDepartments = orgService.departmentIdsOf(actor.getId()).stream()
                    .filter(d -> orgService.leadsDepartment(actor.getId(), d))
                    .collect(Collectors.toSet());
            if (myDepartments.isEmpty()) {
                throw ApiException.forbidden("只有部门负责人能在本部门内创建团队");
            }
            Set<Long> leaderDepartments = orgService.departmentIdsOf(req.leaderId());
            boolean within = leaderDepartments.stream().anyMatch(myDepartments::contains);
            if (!within) {
                throw ApiException.forbidden("团队负责人必须来自你负责的部门");
            }
        }

        LocalDateTime now = LocalDateTime.now();
        Team team = new Team();
        team.setName(req.name());
        team.setLeaderId(req.leaderId());
        team.setRecordStatus(RecordStatus.ACTIVE);
        team.setCreatedAt(now);
        team.setUpdatedAt(now);
        Team saved = teamRepository.save(team);

        linkUserTeam(req.leaderId(), saved.getId(), true, now);
        return toTeamView(saved);
    }

    @Transactional
    public OrgDtos.TeamView updateTeam(User actor, Long teamId, OrgDtos.SaveTeamRequest req) {
        Team team = requireTeam(teamId);
        if (!canManageTeam(actor, team)) {
            throw ApiException.forbidden("只能修改自己负责的团队");
        }
        if (req.name() != null && !req.name().isBlank()) {
            team.setName(req.name());
        }
        LocalDateTime now = LocalDateTime.now();
        if (req.leaderId() != null) {
            requireUser(req.leaderId());
            team.setLeaderId(req.leaderId());
            linkUserTeam(req.leaderId(), teamId, true, now);
        }
        team.setUpdatedAt(now);
        Team saved = teamRepository.save(team);
        return toTeamView(saved);
    }

    @Transactional
    public void disableTeam(User actor, Long teamId) {
        Team team = requireTeam(teamId);
        if (!canManageTeam(actor, team)) {
            throw ApiException.forbidden("只能删除自己负责的团队");
        }
        team.setRecordStatus(RecordStatus.DISABLED);   // 逻辑删除
        team.setUpdatedAt(LocalDateTime.now());
        teamRepository.save(team);
    }

    /** 团队负责人把人员加入本团队。 */
    @Transactional
    public OrgDtos.TeamView addTeamMember(User actor, Long teamId, Long userId) {
        Team team = requireTeam(teamId);
        if (!canManageTeam(actor, team)) {
            throw ApiException.forbidden("只能把人员加入自己负责的团队");
        }
        requireUser(userId);
        linkUserTeam(userId, teamId, true, LocalDateTime.now());
        return toTeamView(team);
    }

    @Transactional
    public OrgDtos.TeamView removeTeamMember(User actor, Long teamId, Long userId) {
        Team team = requireTeam(teamId);
        if (!canManageTeam(actor, team)) {
            throw ApiException.forbidden("只能从自己负责的团队移除人员");
        }
        linkUserTeam(userId, teamId, false, LocalDateTime.now());
        return toTeamView(team);
    }

    // ── 树 ────────────────────────────────────────────────────────

    /**
     * 组织架构树。
     *
     * <p>构成依据<b>人员、部门与团队三者的关系</b>：
     * <pre>
     * 公司
     * ├── 部门 A（负责人 张某）
     * │   ├── 团队 A1（负责人 李某）  ← 归属由李某的部门推出 = 部门 A
     * │   │   └── 成员…
     * │   └── 直属成员…
     * └── 未归属
     *     └── 既不在部门也不在团队的人
     * </pre>
     *
     * <p>注意团队挂在部门下是<b>推导</b>的结果，不是存的关系：团队的归属由
     * 其负责人的所属部门决定。负责人没有部门归属时，团队落到「未归属」下。
     */
    @Transactional(readOnly = true)
    public OrgDtos.OrgNode tree() {
        Map<Long, User> users = orgService.activeUsersById();
        List<Department> departments = orgService.activeDepartments();
        List<Team> teams = orgService.activeTeams();

        Map<Long, Set<Long>> membersByDept = new LinkedHashMap<>();
        for (Department d : departments) {
            membersByDept.put(d.getId(), orgService.membersOfDepartment(d.getId()));
        }
        Map<Long, Set<Long>> membersByTeam = new LinkedHashMap<>();
        for (Team t : teams) {
            membersByTeam.put(t.getId(), orgService.membersOfTeam(t.getId()));
        }

        // 团队按「负责人的部门」归到各部下
        Map<Long, List<Team>> teamsByDept = new LinkedHashMap<>();
        List<Team> unassignedTeams = new ArrayList<>();
        for (Team t : teams) {
            Long deptId = orgService.departmentOfTeam(t.getId()).orElse(null);
            if (deptId == null) {
                unassignedTeams.add(t);
            } else {
                teamsByDept.computeIfAbsent(deptId, k -> new ArrayList<>()).add(t);
            }
        }

        Set<Long> placed = new java.util.HashSet<>();

        List<OrgDtos.OrgNode> deptNodes = new ArrayList<>();
        for (Department d : departments) {
            List<OrgDtos.OrgNode> children = new ArrayList<>();

            if (d.getLeaderId() != null && users.containsKey(d.getLeaderId())) {
                placed.add(d.getLeaderId());
                children.add(userNode(users.get(d.getLeaderId()), "负责人"));
            }

            for (Team t : teamsByDept.getOrDefault(d.getId(), List.of())) {
                children.add(teamNode(t, users, membersByTeam));
                placed.addAll(membersByTeam.getOrDefault(t.getId(), Set.of()));
            }

            // 直属本部门、又不在本部门任何团队里的人
            for (Long uid : membersByDept.getOrDefault(d.getId(), Set.of())) {
                if (placed.add(uid) && users.containsKey(uid)) {
                    children.add(userNode(users.get(uid), null));
                }
            }

            deptNodes.add(new OrgDtos.OrgNode("department", d.getId(), d.getName(),
                    d.getLeaderId() == null ? "未任命负责人"
                            : "负责人：" + nameOf(users, d.getLeaderId()),
                    children));
        }

        List<OrgDtos.OrgNode> unassigned = new ArrayList<>();
        for (Team t : unassignedTeams) {
            unassigned.add(teamNode(t, users, membersByTeam));
            placed.addAll(membersByTeam.getOrDefault(t.getId(), Set.of()));
        }
        for (User u : users.values()) {
            if (!placed.contains(u.getId())) {
                unassigned.add(userNode(u, null));
            }
        }

        List<OrgDtos.OrgNode> roots = new ArrayList<>(deptNodes);
        if (!unassigned.isEmpty()) {
            roots.add(new OrgDtos.OrgNode("unassigned", null, "未归属", null, unassigned));
        }

        String topNames = users.values().stream()
                .filter(u -> u.getPosition() == Position.ADMIN || u.getPosition() == Position.FOUNDER)
                .map(User::getName)
                .collect(Collectors.joining("、"));

        return new OrgDtos.OrgNode("company", null, "公司", topNames, roots);
    }

    private OrgDtos.OrgNode teamNode(Team team, Map<Long, User> users, Map<Long, Set<Long>> membersByTeam) {
        List<OrgDtos.OrgNode> children = new ArrayList<>();
        if (team.getLeaderId() != null && users.containsKey(team.getLeaderId())) {
            children.add(userNode(users.get(team.getLeaderId()), "负责人"));
        }
        for (Long uid : membersByTeam.getOrDefault(team.getId(), Set.of())) {
            if (users.containsKey(uid) && !Objects.equals(uid, team.getLeaderId())) {
                children.add(userNode(users.get(uid), null));
            }
        }
        return new OrgDtos.OrgNode("team", team.getId(), team.getName(),
                "负责人：" + nameOf(users, team.getLeaderId()), children);
    }

    private OrgDtos.OrgNode userNode(User user, String roleLabel) {
        // 职称进入树的副标题 —— 规格把「组织架构树形的排布」列为职称的用途之一
        String subtitle = roleLabel != null
                ? roleLabel + " · " + user.getPosition().label()
                : user.getPosition().label();
        if (user.getJobTitle() != null) {
            subtitle = subtitle + " · " + user.getJobTitle().label();
        }
        return new OrgDtos.OrgNode("user", user.getId(), user.getName(), subtitle, List.of());
    }

    private String nameOf(Map<Long, User> users, Long id) {
        User u = id == null ? null : users.get(id);
        return u == null ? "未指定" : u.getName();
    }

    // ── 放行判据 ──────────────────────────────────────────────────

    private boolean isTopLevel(User actor) {
        return actor.getPosition() == Position.ADMIN || actor.getPosition() == Position.FOUNDER;
    }

    private void requireFounderLevel(User actor, String action) {
        if (!isTopLevel(actor)) {
            throw ApiException.forbidden("无权" + action + "：该操作仅限创始人或管理员");
        }
    }

    /** 部门的增改走矩阵的 dept:edit。老总一行是「创建者」，落在负责人的判定上。 */
    private void requireDepartmentEdit(User actor, Department dept) {
        if (isTopLevel(actor)) {
            return;
        }
        if (actor.getPosition() == Position.DEPT_HEAD
                && Objects.equals(dept.getLeaderId(), actor.getId())) {
            return;
        }
        throw ApiException.forbidden("无权修改该部门");
    }

    private boolean canManageDepartment(User actor, Department dept) {
        return isTopLevel(actor) || Objects.equals(dept.getLeaderId(), actor.getId());
    }

    private boolean canManageTeam(User actor, Team team) {
        return isTopLevel(actor) || Objects.equals(team.getLeaderId(), actor.getId());
    }

    // ── 关联的增删（一律逻辑删除） ────────────────────────────────

    private void linkUserDepartment(Long userId, Long deptId, boolean active, LocalDateTime now) {
        UserDepartment link = userDepartmentRepository
                .findById(new UserDepartment.Key(userId, deptId))
                .orElseGet(() -> {
                    UserDepartment fresh = new UserDepartment(userId, deptId);
                    fresh.setCreatedAt(now);
                    return fresh;
                });
        link.setRecordStatus(active ? RecordStatus.ACTIVE : RecordStatus.DISABLED);
        link.setUpdatedAt(now);
        userDepartmentRepository.save(link);
    }

    private void linkUserTeam(Long userId, Long teamId, boolean active, LocalDateTime now) {
        UserTeam link = userTeamRepository.findById(new UserTeam.Key(userId, teamId))
                .orElseGet(() -> {
                    UserTeam fresh = new UserTeam(userId, teamId);
                    fresh.setCreatedAt(now);
                    return fresh;
                });
        link.setRecordStatus(active ? RecordStatus.ACTIVE : RecordStatus.DISABLED);
        link.setUpdatedAt(now);
        userTeamRepository.save(link);
    }

    // ── 装配 ──────────────────────────────────────────────────────

    private OrgDtos.DepartmentView toDepartmentView(Department dept) {
        Map<Long, User> users = orgService.activeUsersById();
        Map<Long, String> names = users.values().stream()
                .collect(Collectors.toMap(User::getId, User::getName, (a, b) -> a));
        List<UserDtos.NamedRef> members = orgService.membersOfDepartment(dept.getId()).stream()
                .filter(names::containsKey)
                .sorted(Comparator.comparing(names::get))
                .map(id -> new UserDtos.NamedRef(id, names.get(id)))
                .toList();
        return new OrgDtos.DepartmentView(dept.getId(), dept.getName(), dept.getLeaderId(),
                dept.getLeaderId() == null ? null : names.get(dept.getLeaderId()), members);
    }

    private OrgDtos.TeamView toTeamView(Team team) {
        Map<Long, User> users = orgService.activeUsersById();
        Map<Long, String> names = users.values().stream()
                .collect(Collectors.toMap(User::getId, User::getName, (a, b) -> a));
        Map<Long, String> deptNames = departmentRepository
                .findAllByRecordStatusOrderByIdAsc(RecordStatus.ACTIVE).stream()
                .collect(Collectors.toMap(Department::getId, Department::getName, (a, b) -> a));

        Long derivedDept = orgService.departmentOfTeam(team.getId()).orElse(null);
        List<UserDtos.NamedRef> members = orgService.membersOfTeam(team.getId()).stream()
                .filter(names::containsKey)
                .sorted(Comparator.comparing(names::get))
                .map(id -> new UserDtos.NamedRef(id, names.get(id)))
                .toList();

        return new OrgDtos.TeamView(team.getId(), team.getName(), team.getLeaderId(),
                team.getLeaderId() == null ? null : names.get(team.getLeaderId()),
                derivedDept,
                derivedDept == null ? null : deptNames.get(derivedDept),
                members);
    }

    private Department requireDepartment(Long id) {
        return departmentRepository.findById(id)
                .filter(d -> d.getRecordStatus().isActive())
                .orElseThrow(() -> ApiException.notFound("部门不存在"));
    }

    private Team requireTeam(Long id) {
        return teamRepository.findById(id)
                .filter(t -> t.getRecordStatus().isActive())
                .orElseThrow(() -> ApiException.notFound("团队不存在"));
    }

    private void requireUser(Long id) {
        if (id == null) {
            throw ApiException.badRequest("必须指定人员");
        }
        requireUserIfPresent(id);
    }

    private void requireUserIfPresent(Long id) {
        if (id == null) {
            return;
        }
        userRepository.findById(id)
                .filter(u -> u.getRecordStatus().isActive())
                .orElseThrow(() -> ApiException.notFound("人员不存在"));
    }
}
