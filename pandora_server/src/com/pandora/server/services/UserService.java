package com.pandora.server.services;

import com.pandora.server.repositories.DepartmentRepository;
import com.pandora.server.repositories.JournalEntryRepository;
import com.pandora.server.repositories.JournalRepository;
import com.pandora.server.repositories.TeamRepository;
import com.pandora.server.repositories.UserDepartmentRepository;
import com.pandora.server.repositories.UserRepository;
import com.pandora.server.repositories.UserTeamRepository;
import com.pandora.server.schema.Department;
import com.pandora.server.schema.JobTitle;
import com.pandora.server.schema.JournalEntry;
import com.pandora.server.schema.PermissionEntity.PermissionOp;
import com.pandora.server.schema.PermissionEntity.PermissionResource;
import com.pandora.server.schema.Position;
import com.pandora.server.schema.RecordStatus;
import com.pandora.server.schema.Team;
import com.pandora.server.schema.User;
import com.pandora.server.schema.UserDepartment;
import com.pandora.server.schema.UserDtos;
import com.pandora.server.schema.UserTeam;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashMap;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.stream.Collectors;

/**
 * 人员管理 —— 录入、变更、离职，以及「我的」页面里的个人资料与统计。
 *
 * <p><b>增删仅限管理员</b>：规格对「人员的添加与删除」有硬性要求，故本类在写
 * 操作上直接校验当前用户是否为管理员。之所以不走权限矩阵：矩阵管的是
 * 任务、日志、用户、部门、AI 报告这些<b>资源</b>的查看与增改，而「谁能管人员
 * 的增删」是规格单列的一条更窄的规则 —— 矩阵里 {@code user:edit} 对多个职位
 * 都是放行的（例如创始人可改自己），把它当作人员增删的判据会放行了本不该放行的人。
 *
 * <p><b>离职不删除记录</b>：以 {@link RecordStatus#DISABLED} 表达，记录留在库里。
 * 本类没有、也不会有物理删除的调用 —— 数据访问层根本没有那个方法。
 */
@Service
public class UserService {

    private final UserRepository userRepository;
    private final DepartmentRepository departmentRepository;
    private final TeamRepository teamRepository;
    private final UserDepartmentRepository userDepartmentRepository;
    private final UserTeamRepository userTeamRepository;
    private final JournalRepository journalRepository;
    private final JournalEntryRepository journalEntryRepository;
    private final AuthService authService;
    private final PermissionService permissionService;
    private final ViewAssembler assembler;

    public UserService(UserRepository userRepository,
                       DepartmentRepository departmentRepository,
                       TeamRepository teamRepository,
                       UserDepartmentRepository userDepartmentRepository,
                       UserTeamRepository userTeamRepository,
                       JournalRepository journalRepository,
                       JournalEntryRepository journalEntryRepository,
                       AuthService authService,
                       PermissionService permissionService,
                       ViewAssembler assembler) {
        this.userRepository = userRepository;
        this.departmentRepository = departmentRepository;
        this.teamRepository = teamRepository;
        this.userDepartmentRepository = userDepartmentRepository;
        this.userTeamRepository = userTeamRepository;
        this.journalRepository = journalRepository;
        this.journalEntryRepository = journalEntryRepository;
        this.authService = authService;
        this.permissionService = permissionService;
        this.assembler = assembler;
    }

    // ── 读 ────────────────────────────────────────────────────────

    @Transactional(readOnly = true)
    public List<UserDtos.UserSummary> list(User actor, boolean includeDisabled) {
        // 「用户 看」在矩阵里五行都是完全放行，故这里不做逐行的可见性过滤。
        // 仍然走一次判定，是为了让「矩阵决定放行」这条要求在这里也成立 ——
        // 将来矩阵改了，这里不需要改。
        permissionService.require(actor, PermissionResource.USER, PermissionOp.VIEW,
                null, "查看人员列表");

        List<User> users = userRepository.findAllByRecordStatusOrderByIdAsc(RecordStatus.ACTIVE);
        if (includeDisabled) {
            List<User> disabled = userRepository.findAll().stream()
                    .filter(u -> !u.getRecordStatus().isActive())
                    .sorted(Comparator.comparing(User::getId))
                    .toList();
            users = new ArrayList<>(users);
            users.addAll(disabled);
        }
        return summaries(users);
    }

    @Transactional(readOnly = true)
    public UserDtos.UserSummary get(User actor, Long userId) {
        User target = requireUser(userId);
        permissionService.require(actor, PermissionResource.USER, PermissionOp.VIEW,
                null, "查看该人员");
        return summaries(List.of(target)).get(0);
    }

    @Transactional(readOnly = true)
    public UserDtos.ProfileView profileOf(User actor) {
        return assembler.toProfileView(actor, departmentRefsOf(actor.getId()), teamRefsOf(actor.getId()));
    }

    /**
     * 「我的」页面的统计。
     *
     * <p>口径是<b>日志条</b>，不是任务完成率：
     * <ul>
     *   <li>工作量 = 挂有日志条的任务数量 —— 日志相当于工作汇报，
     *       有工作汇报即视为有工作量</li>
     *   <li>活跃度 = 日志条数量，按天铺成贡献热力图（需求方称之为「绿墙」）</li>
     * </ul>
     * 数据每次都从库里现算，不缓存，故统计随数据变化，不会呈现过期数值。
     */
    @Transactional(readOnly = true)
    public UserDtos.ProfileStats statsOf(User actor) {
        Long userId = actor.getId();

        // 该用户自己的全部日志
        List<Long> journalIds = journalRepository
                .findByUserIdAndRecordStatusOrderByLogDateDesc(userId, RecordStatus.ACTIVE)
                .stream().map(j -> j.getId()).toList();

        List<JournalEntry> ownEntries = journalIds.isEmpty()
                ? List.of()
                : journalEntryRepository.findByJournalIdInAndRecordStatus(journalIds, RecordStatus.ACTIVE);

        // 工作量：挂有日志条的任务数量。日志条按任务面铺开、去重。
        Set<Long> tasksWithEntries = ownEntries.stream()
                .map(JournalEntry::getTaskId)
                .filter(Objects::nonNull)
                .collect(Collectors.toCollection(LinkedHashSet::new));

        // 热力图：近 365 天，每天一个格子
        LocalDate today = LocalDate.now();
        LocalDate from = today.minusDays(364);
        Map<LocalDate, Long> perDay = ownEntries.stream()
                .filter(e -> e.getCreatedAt() != null)
                .collect(Collectors.groupingBy(
                        e -> e.getCreatedAt().toLocalDate(),
                        Collectors.counting()));

        List<UserDtos.HeatCell> heatmap = new ArrayList<>(365);
        for (LocalDate d = from; !d.isAfter(today); d = d.plusDays(1)) {
            heatmap.add(new UserDtos.HeatCell(d.toString(), perDay.getOrDefault(d, 0L)));
        }

        return new UserDtos.ProfileStats(
                tasksWithEntries.size(),
                ownEntries.size(),
                journalIds.size(),
                heatmap);
    }

    // ── 写 ────────────────────────────────────────────────────────

    /** 录入人员。仅管理员。 */
    @Transactional
    public UserDtos.UserSummary create(User actor, UserDtos.CreateUserRequest req) {
        requireAdmin(actor, "添加人员");

        if (userRepository.findByUsername(req.username()).isPresent()) {
            throw ApiException.conflict("登录名已被占用: " + req.username());
        }
        Position position = Position.of(req.position());

        LocalDateTime now = LocalDateTime.now();
        User user = new User();
        user.setUsername(req.username());
        user.setPasswordHash(authService.encode(req.password()));
        user.setName(req.name());
        user.setAge(req.age());
        user.setPosition(position);
        user.setJobTitle(req.jobTitle() == null || req.jobTitle().isBlank()
                ? null : JobTitle.of(req.jobTitle()));
        user.setMbti(normalizeMbti(req.mbti()));
        user.setAvatarUrl(req.avatarUrl());
        user.setRecordStatus(RecordStatus.ACTIVE);
        user.setCreatedAt(now);
        user.setUpdatedAt(now);
        User saved = userRepository.save(user);

        applyAffiliations(actor, saved.getId(), req.departmentIds(), req.teamIds());
        return summaries(List.of(reload(saved.getId()))).get(0);
    }

    /** 变更人员。{@code null} 字段不改动；只有管理员能改职位名。 */
    @Transactional
    public UserDtos.UserSummary update(User actor, Long userId, UserDtos.UpdateUserRequest req) {
        User target = requireUser(userId);
        LocalDateTime now = LocalDateTime.now();

        // 改自己：矩阵里「用户 改」多为 slf，即本人可改。走一次判定以求一致。
        boolean self = Objects.equals(actor.getId(), userId);
        if (self) {
            permissionService.require(actor, PermissionResource.USER, PermissionOp.EDIT,
                    com.pandora.server.schema.AccessTarget.ownedBy(actor.getId()), "修改本人资料");
        } else {
            requireAdmin(actor, "修改他人资料");
        }

        if (req.name() != null && !req.name().isBlank()) {
            target.setName(req.name());
        }
        if (req.age() != null) {
            target.setAge(req.age());
        }
        if (req.mbti() != null) {
            target.setMbti(normalizeMbti(req.mbti()));
        }
        if (req.avatarUrl() != null) {
            target.setAvatarUrl(req.avatarUrl());
        }

        // 职位名与职称只由管理员改。职称按规格「只由管理员在管理端的人员管理
        // 页面逐人编辑」，职位名同理 —— 二者都不该被本人顺手改掉。
        if (!self && actor.getPosition() == Position.ADMIN) {
            if (req.position() != null && !req.position().isBlank()) {
                target.setPosition(Position.of(req.position()));
            }
            if (req.jobTitle() != null) {
                target.setJobTitle(req.jobTitle().isBlank() ? null : JobTitle.of(req.jobTitle()));
            }
        }

        if (req.password() != null && !req.password().isBlank()) {
            target.setPasswordHash(authService.encode(req.password()));
        }

        target.setUpdatedAt(now);
        userRepository.save(target);

        if (req.departmentIds() != null || req.teamIds() != null) {
            applyAffiliations(actor, userId, req.departmentIds(), req.teamIds());
        }
        return summaries(List.of(reload(userId))).get(0);
    }

    /** 离职。仅管理员。<b>不删除记录</b>，只置 DISABLED。 */
    @Transactional
    public void disable(User actor, Long userId) {
        requireAdmin(actor, "删除人员");
        if (Objects.equals(actor.getId(), userId)) {
            throw ApiException.badRequest("不能停用自己的账号");
        }
        User target = requireUser(userId);
        target.setRecordStatus(RecordStatus.DISABLED);
        target.setUpdatedAt(LocalDateTime.now());
        userRepository.save(target);
    }

    /** 复职。仅管理员。 */
    @Transactional
    public void enable(User actor, Long userId) {
        requireAdmin(actor, "恢复人员");
        User target = requireUser(userId);
        target.setRecordStatus(RecordStatus.ACTIVE);
        target.setUpdatedAt(LocalDateTime.now());
        userRepository.save(target);
    }

    /** 本人修改个人资料。职位名与职称不在可改范围内。 */
    @Transactional
    public UserDtos.ProfileView updateProfile(User actor, UserDtos.UpdateProfileRequest req) {
        User me = userRepository.findById(actor.getId())
                .orElseThrow(() -> ApiException.notFound("用户不存在"));
        if (req.name() != null && !req.name().isBlank()) {
            me.setName(req.name());
        }
        if (req.age() != null) {
            me.setAge(req.age());
        }
        if (req.mbti() != null) {
            me.setMbti(normalizeMbti(req.mbti()));
        }
        if (req.avatarUrl() != null) {
            me.setAvatarUrl(req.avatarUrl());
        }
        me.setUpdatedAt(LocalDateTime.now());
        userRepository.save(me);
        return profileOf(me);
    }

    // ── 内部 ──────────────────────────────────────────────────────

    /**
     * 人员的增删限管理员。
     *
     * <p>这里刻意写成一个显式的判断而不是查矩阵：规格把「人员增删仅限管理员」
     * 单列为一条要求，且它比矩阵的 {@code user:edit} 更窄。用它去查矩阵会得出
     * 相反的结论（矩阵里创始人对 {@code user:edit} 是 {@code slf}，
     * 部门老总是 {@code slf} —— 那些说的是「改自己的资料」）。
     */
    private void requireAdmin(User actor, String action) {
        if (actor.getPosition() != Position.ADMIN) {
            throw ApiException.forbidden("无权" + action + "：该操作仅限管理员");
        }
    }

    private User requireUser(Long userId) {
        return userRepository.findById(userId)
                .orElseThrow(() -> ApiException.notFound("人员不存在"));
    }

    private User reload(Long userId) {
        return requireUser(userId);
    }

    /**
     * MBTI 统一大写。规格把 MBTI 列为要做，但没规定书写形式；
     * 统一成大写可避免「intj」与「INTJ」在统计与呈现上被当成两种。
     */
    private String normalizeMbti(String mbti) {
        if (mbti == null || mbti.isBlank()) {
            return null;
        }
        return mbti.trim().toUpperCase();
    }

    /**
     * 重设归属。多对多：<b>解除不删行</b>，只把关联行的 record_status 置为
     * DISABLED；重新归属则把这行置回 ACTIVE。
     *
     * <p><b>这是一次「组织架构的建立与任命」</b>，故只有在本级范围内才能做：
     * 每一条<b>被加上或被去掉</b>的归属，都要对那个部门/团队过一次判定，判据在
     * {@link PermissionService}（部门走矩阵的 {@code dept:edit}，团队折到它所属
     * 部门的同一格上，见 {@code requireTeam}）。此前这里不看权限，于是本人可以
     * 自行加入任意部门、任意团队 —— 那正是「逐级建立」被绕开的地方。
     *
     * <p><b>没有变化的归属不判定</b>：请求原样回送（例如管理端表单每次都把当前
     * 归属一并送来）时，不该因为「我恰好对这些部门没有增改权」而被拒。判定的
     * 对象是这次改动本身。
     */
    private void applyAffiliations(User actor, Long userId,
                                   List<Long> departmentIds, List<Long> teamIds) {
        LocalDateTime now = LocalDateTime.now();

        if (departmentIds != null) {
            Set<Long> wanted = new HashSet<>(departmentIds);
            Map<Long, UserDepartment> existing = new HashMap<>();
            userDepartmentRepository.findByUserIdAndRecordStatus(userId, RecordStatus.ACTIVE)
                    .forEach(ud -> existing.put(ud.getDepartmentId(), ud));

            requireDepartmentAffiliation(actor, wanted, existing.keySet());

            // 全部关联行（含已停用的）都要看得到，才能把停用过的重新激活
            for (Long deptId : wanted) {
                if (existing.containsKey(deptId)) {
                    continue;
                }
                UserDepartment link = userDepartmentRepository
                        .findById(new UserDepartment.Key(userId, deptId))
                        .orElseGet(() -> {
                            UserDepartment fresh = new UserDepartment(userId, deptId);
                            fresh.setCreatedAt(now);
                            return fresh;
                        });
                link.setRecordStatus(RecordStatus.ACTIVE);
                link.setUpdatedAt(now);
                userDepartmentRepository.save(link);
            }
            for (Map.Entry<Long, UserDepartment> e : existing.entrySet()) {
                if (!wanted.contains(e.getKey())) {
                    UserDepartment link = e.getValue();
                    link.setRecordStatus(RecordStatus.DISABLED);
                    link.setUpdatedAt(now);
                    userDepartmentRepository.save(link);
                }
            }
        }

        if (teamIds != null) {
            Set<Long> wanted = new HashSet<>(teamIds);
            Map<Long, UserTeam> existing = new HashMap<>();
            userTeamRepository.findByUserIdAndRecordStatus(userId, RecordStatus.ACTIVE)
                    .forEach(ut -> existing.put(ut.getTeamId(), ut));

            requireTeamAffiliation(actor, wanted, existing.keySet());

            for (Long teamId : wanted) {
                if (existing.containsKey(teamId)) {
                    continue;
                }
                UserTeam link = userTeamRepository
                        .findById(new UserTeam.Key(userId, teamId))
                        .orElseGet(() -> {
                            UserTeam fresh = new UserTeam(userId, teamId);
                            fresh.setCreatedAt(now);
                            return fresh;
                        });
                link.setRecordStatus(RecordStatus.ACTIVE);
                link.setUpdatedAt(now);
                userTeamRepository.save(link);
            }
            for (Map.Entry<Long, UserTeam> e : existing.entrySet()) {
                if (!wanted.contains(e.getKey())) {
                    UserTeam link = e.getValue();
                    link.setRecordStatus(RecordStatus.DISABLED);
                    link.setUpdatedAt(now);
                    userTeamRepository.save(link);
                }
            }
        }
    }

    /** 归属的增与减都算一次「建立」，都要过判定；没变的不算。 */
    private void requireDepartmentAffiliation(User actor, Set<Long> wanted, Set<Long> current) {
        for (Long deptId : changedOnly(wanted, current)) {
            Department dept = departmentRepository.findById(deptId).orElse(null);
            if (dept != null) {
                permissionService.requireDepartment(actor, dept, "变更该人员的部门归属");
            }
        }
    }

    private void requireTeamAffiliation(User actor, Set<Long> wanted, Set<Long> current) {
        for (Long teamId : changedOnly(wanted, current)) {
            Team team = teamRepository.findById(teamId).orElse(null);
            if (team != null) {
                permissionService.requireTeam(actor, team, "变更该人员的团队归属");
            }
        }
    }

    /** 两边的<b>差集</b>：要加上的与要去掉的，并集返回。交集即「没变」。 */
    private Set<Long> changedOnly(Set<Long> wanted, Set<Long> current) {
        Set<Long> changed = new HashSet<>(wanted);
        changed.addAll(current);
        changed.removeIf(id -> wanted.contains(id) && current.contains(id));
        return changed;
    }

    private List<UserDtos.UserSummary> summaries(List<User> users) {
        if (users.isEmpty()) {
            return List.of();
        }
        Map<Long, String> deptNames = departmentRepository
                .findAllByRecordStatusOrderByIdAsc(RecordStatus.ACTIVE).stream()
                .collect(Collectors.toMap(Department::getId, Department::getName, (a, b) -> a));
        Map<Long, String> teamNames = teamRepository
                .findAllByRecordStatusOrderByIdAsc(RecordStatus.ACTIVE).stream()
                .collect(Collectors.toMap(Team::getId, Team::getName, (a, b) -> a));

        List<Long> ids = users.stream().map(User::getId).toList();
        Map<Long, List<Long>> deptByUser = new LinkedHashMap<>();
        userDepartmentRepository.findByUserIdInAndRecordStatus(ids, RecordStatus.ACTIVE)
                .forEach(ud -> deptByUser.computeIfAbsent(ud.getUserId(), k -> new ArrayList<>())
                        .add(ud.getDepartmentId()));
        Map<Long, List<Long>> teamByUser = new LinkedHashMap<>();
        userTeamRepository.findByUserIdInAndRecordStatus(ids, RecordStatus.ACTIVE)
                .forEach(ut -> teamByUser.computeIfAbsent(ut.getUserId(), k -> new ArrayList<>())
                        .add(ut.getTeamId()));

        return users.stream().map(u -> assembler.toUserSummary(
                u,
                refs(deptByUser.getOrDefault(u.getId(), List.of()), deptNames),
                refs(teamByUser.getOrDefault(u.getId(), List.of()), teamNames))).toList();
    }

    private List<UserDtos.NamedRef> refs(List<Long> ids, Map<Long, String> names) {
        return ids.stream()
                .filter(names::containsKey)
                .map(id -> new UserDtos.NamedRef(id, names.get(id)))
                .toList();
    }

    private List<UserDtos.NamedRef> departmentRefsOf(Long userId) {
        Map<Long, String> names = departmentRepository
                .findAllByRecordStatusOrderByIdAsc(RecordStatus.ACTIVE).stream()
                .collect(Collectors.toMap(Department::getId, Department::getName, (a, b) -> a));
        List<Long> ids = userDepartmentRepository
                .findByUserIdAndRecordStatus(userId, RecordStatus.ACTIVE)
                .stream().map(UserDepartment::getDepartmentId).toList();
        return refs(ids, names);
    }

    private List<UserDtos.NamedRef> teamRefsOf(Long userId) {
        Map<Long, String> names = teamRepository
                .findAllByRecordStatusOrderByIdAsc(RecordStatus.ACTIVE).stream()
                .collect(Collectors.toMap(Team::getId, Team::getName, (a, b) -> a));
        List<Long> ids = userTeamRepository
                .findByUserIdAndRecordStatus(userId, RecordStatus.ACTIVE)
                .stream().map(UserTeam::getTeamId).toList();
        return refs(ids, names);
    }

    /** 供 AI 链路取用户的富上下文用（年龄、职位、职称、MBTI）。 */
    @Transactional(readOnly = true)
    public User requireById(Long userId) {
        return requireUser(userId);
    }
}
