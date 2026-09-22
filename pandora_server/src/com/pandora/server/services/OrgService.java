package com.pandora.server.services;

import com.pandora.server.repositories.DepartmentRepository;
import com.pandora.server.repositories.TeamRepository;
import com.pandora.server.repositories.UserDepartmentRepository;
import com.pandora.server.repositories.UserRepository;
import com.pandora.server.repositories.UserTeamRepository;
import com.pandora.server.schema.Department;
import com.pandora.server.schema.Position;
import com.pandora.server.schema.RecordStatus;
import com.pandora.server.schema.Team;
import com.pandora.server.schema.User;
import com.pandora.server.schema.UserDepartment;
import com.pandora.server.schema.UserDtos;
import com.pandora.server.schema.UserTeam;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.ArrayDeque;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.Deque;
import java.util.HashSet;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.function.Function;
import java.util.stream.Collectors;

/**
 * 组织架构 —— 上下级关系的判定与树的构造。
 *
 * <p><b>上下级来自人员关系，不是来自部门的包含关系。</b>
 * {@code data-model} 的「团队与部门之间没有硬关联」明说了这一点：团队不持部门
 * 字段，一个团队归属哪个部门由该团队负责人的所属部门推导。这不只是建模偏好 ——
 * 它决定了组织架构树怎么长，也决定了权限的「自己或下级」如何判定。
 *
 * <p>故本服务定义：
 *
 * <blockquote>
 * 一个人的<b>下级</b>，是他<b>直接或间接纳管</b>的人 —— 由「他负责的部门的成员」
 * 与「他负责的团队的成员」逐层展开得到。
 * </blockquote>
 *
 * <p>创始人与管理员的纳管范围是全员：他们站在组织的最上层，
 * 这也是 {@code access-control} 把二者列为同级最高层级的含义。
 *
 * <p>注意「退化为自己」是<b>有意为之</b>：{@code access-control} 明确
 * 「无下级时『自己或下级』等价于『自己』」，统一使用 {@code hie} 让矩阵各行
 * 保持同一套准则，无需为最低层级单独换一个值。一个人的下级集合为空是本服务的
 * 正常返回值，不是缺陷。
 */
@Service
public class OrgService {

    private final UserRepository userRepository;
    private final DepartmentRepository departmentRepository;
    private final TeamRepository teamRepository;
    private final UserDepartmentRepository userDepartmentRepository;
    private final UserTeamRepository userTeamRepository;

    public OrgService(UserRepository userRepository,
                      DepartmentRepository departmentRepository,
                      TeamRepository teamRepository,
                      UserDepartmentRepository userDepartmentRepository,
                      UserTeamRepository userTeamRepository) {
        this.userRepository = userRepository;
        this.departmentRepository = departmentRepository;
        this.teamRepository = teamRepository;
        this.userDepartmentRepository = userDepartmentRepository;
        this.userTeamRepository = userTeamRepository;
    }

    /**
     * 某人的下级集合（不含本人）。无下级时返回空集 —— 这是「hie 退化为 slf」
     * 那句话在实现上的样子。
     */
    @Transactional(readOnly = true)
    public Set<Long> subordinateIds(Long userId) {
        User self = userRepository.findById(userId)
                .orElseThrow(() -> ApiException.notFound("用户不存在"));

        Set<Long> allActive = userRepository.findAllByRecordStatus(RecordStatus.ACTIVE)
                .stream().map(User::getId).collect(Collectors.toSet());

        // 管理员与创始人站在最上层，纳管全员。
        if (self.getPosition() == Position.ADMIN || self.getPosition() == Position.FOUNDER) {
            Set<Long> subs = new HashSet<>(allActive);
            subs.remove(userId);
            return subs;
        }

        Set<Long> result = new LinkedHashSet<>();
        Set<Long> visited = new HashSet<>();
        Deque<Long> frontier = new ArrayDeque<>();
        frontier.add(userId);
        visited.add(userId);

        while (!frontier.isEmpty()) {
            Long current = frontier.poll();
            for (Long member : directlyManagedUserIds(current)) {
                if (visited.add(member)) {
                    result.add(member);
                    frontier.add(member);
                }
            }
        }
        return result;
    }

    /** 某人直接纳管的人：他负责的部门的成员 + 他负责的团队的成员。 */
    private Set<Long> directlyManagedUserIds(Long leaderId) {
        Set<Long> deptIds = departmentRepository
                .findByLeaderIdAndRecordStatus(leaderId, RecordStatus.ACTIVE)
                .stream().map(Department::getId).collect(Collectors.toSet());
        Set<Long> teamIds = teamRepository
                .findByLeaderIdAndRecordStatus(leaderId, RecordStatus.ACTIVE)
                .stream().map(Team::getId).collect(Collectors.toSet());

        Set<Long> members = new HashSet<>();
        if (!deptIds.isEmpty()) {
            userDepartmentRepository
                    .findByDepartmentIdInAndRecordStatus(deptIds, RecordStatus.ACTIVE)
                    .forEach(ud -> members.add(ud.getUserId()));
        }
        if (!teamIds.isEmpty()) {
            userTeamRepository
                    .findByTeamIdInAndRecordStatus(teamIds, RecordStatus.ACTIVE)
                    .forEach(ut -> members.add(ut.getUserId()));
        }
        members.remove(leaderId);
        return members;
    }

    /** 某人是否直接负责某个部门。 */
    @Transactional(readOnly = true)
    public boolean leadsDepartment(Long userId, Long departmentId) {
        return departmentRepository.findById(departmentId)
                .filter(d -> d.getRecordStatus().isActive())
                .map(d -> userId.equals(d.getLeaderId()))
                .orElse(false);
    }

    /** 单个在职部门。放行判定要拿部门的负责人当目标资源，故取实体而非 id。 */
    @Transactional(readOnly = true)
    public Optional<Department> activeDepartment(Long departmentId) {
        return departmentRepository.findById(departmentId)
                .filter(d -> d.getRecordStatus().isActive());
    }

    /** 某人是否直接负责某个团队。 */
    @Transactional(readOnly = true)
    public boolean leadsTeam(Long userId, Long teamId) {
        return teamRepository.findById(teamId)
                .filter(t -> t.getRecordStatus().isActive())
                .map(t -> userId.equals(t.getLeaderId()))
                .orElse(false);
    }

    /** 某部门的在职成员 id。 */
    @Transactional(readOnly = true)
    public Set<Long> membersOfDepartment(Long departmentId) {
        return userDepartmentRepository
                .findByDepartmentIdAndRecordStatus(departmentId, RecordStatus.ACTIVE)
                .stream().map(UserDepartment::getUserId)
                .collect(Collectors.toCollection(LinkedHashSet::new));
    }

    /** 某团队的在职成员 id。 */
    @Transactional(readOnly = true)
    public Set<Long> membersOfTeam(Long teamId) {
        return userTeamRepository
                .findByTeamIdAndRecordStatus(teamId, RecordStatus.ACTIVE)
                .stream().map(UserTeam::getUserId)
                .collect(Collectors.toCollection(LinkedHashSet::new));
    }

    /** 某人所归属的部门 id。 */
    @Transactional(readOnly = true)
    public Set<Long> departmentIdsOf(Long userId) {
        return userDepartmentRepository.findByUserIdAndRecordStatus(userId, RecordStatus.ACTIVE)
                .stream().map(ud -> ud.getDepartmentId()).collect(Collectors.toSet());
    }

    /** 某人所归属的团队 id。 */
    @Transactional(readOnly = true)
    public Set<Long> teamIdsOf(Long userId) {
        return userTeamRepository.findByUserIdAndRecordStatus(userId, RecordStatus.ACTIVE)
                .stream().map(ut -> ut.getTeamId()).collect(Collectors.toSet());
    }

    /** 某人所归属的部门，带名称。 */
    @Transactional(readOnly = true)
    public List<UserDtos.NamedRef> departmentRefsOf(Long userId) {
        Map<Long, String> names = departmentRepository
                .findAllByRecordStatusOrderByIdAsc(RecordStatus.ACTIVE).stream()
                .collect(Collectors.toMap(Department::getId, Department::getName, (a, b) -> a));
        return userDepartmentRepository.findByUserIdAndRecordStatus(userId, RecordStatus.ACTIVE)
                .stream().map(UserDepartment::getDepartmentId)
                .filter(names::containsKey)
                .sorted(Comparator.comparing(names::get))
                .map(id -> new UserDtos.NamedRef(id, names.get(id)))
                .toList();
    }

    /** 某人所归属的团队，带名称。 */
    @Transactional(readOnly = true)
    public List<UserDtos.NamedRef> teamRefsOf(Long userId) {
        Map<Long, String> names = teamRepository
                .findAllByRecordStatusOrderByIdAsc(RecordStatus.ACTIVE).stream()
                .collect(Collectors.toMap(Team::getId, Team::getName, (a, b) -> a));
        return userTeamRepository.findByUserIdAndRecordStatus(userId, RecordStatus.ACTIVE)
                .stream().map(UserTeam::getTeamId)
                .filter(names::containsKey)
                .sorted(Comparator.comparing(names::get))
                .map(id -> new UserDtos.NamedRef(id, names.get(id)))
                .toList();
    }

    /**
     * 一个团队归属哪个部门 —— <b>取该团队负责人所属的部门</b>。
     *
     * <p>这是「团队不持部门字段」这条要求唯一的落脚点：团队自己没有部门，
     * 想知道它的部门就得走负责人这条路。
     */
    @Transactional(readOnly = true)
    public Optional<Long> departmentOfTeam(Long teamId) {
        return teamRepository.findById(teamId)
                .filter(t -> t.getRecordStatus().isActive())
                .map(Team::getLeaderId)
                .flatMap(leaderId -> leaderId == null
                        ? Optional.empty()
                        : departmentIdsOf(leaderId).stream().findFirst());
    }

    /** 一次取全部在职用户，供上层构造树或做名称映射。 */
    @Transactional(readOnly = true)
    public Map<Long, User> activeUsersById() {
        return userRepository.findAllByRecordStatus(RecordStatus.ACTIVE)
                .stream().collect(Collectors.toMap(User::getId, Function.identity(), (a, b) -> a));
    }

    /** 全部在职部门。 */
    @Transactional(readOnly = true)
    public List<Department> activeDepartments() {
        return departmentRepository.findAllByRecordStatusOrderByIdAsc(RecordStatus.ACTIVE);
    }

    /** 全部在职团队。 */
    @Transactional(readOnly = true)
    public List<Team> activeTeams() {
        return teamRepository.findAllByRecordStatusOrderByIdAsc(RecordStatus.ACTIVE);
    }

    /** 供树形构造使用的可变副本。 */
    static List<Long> toList(Set<Long> ids) {
        return new ArrayList<>(ids);
    }
}
