package com.pandora.server.services.RolePermissionModule;

import com.pandora.server.services.TaskModule.TaskOrganizationFacts;

import com.pandora.server.schema.Role;
import org.springframework.stereotype.Component;

import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Optional;

/**
 * 只读组织树锚点原语：从人员/部门/团队锚点自身向上命中。
 *
 * <p>路径只由当前有效组织事实决定：部门直属成员向上到部门负责人与根；
 * 团队成员先到团队负责人再到所属部门负责人与根；候选池普通成员只到根；
 * 创始人/管理员同级，人员锚点互不命中，但部门/团队组织锚点都命中二者。
 *
 * <p>不比较 rank、不读取权限组、不使用缓存、不写任何数据。负责人槽必须由
 * 当前有效成员事实支撑，普通成员不因职位名或目录可见性代表组织。
 */
@Component
public class OrganizationHierarchy {

    private final TaskOrganizationFacts facts;

    public OrganizationHierarchy(TaskOrganizationFacts facts) {
        this.facts = facts;
    }

    /** viewer 是否为人员锚点本人或实际有效祖先。 */
    public boolean personAnchorHit(long anchorUserId, long viewerUserId) {
        TaskOrganizationFacts.Person anchor = facts.findPerson(anchorUserId).orElse(null);
        // 失效归属（停用组织、部门/团队错配、无部门却挂团队）不产生任何路径，
        // 包括锚点本人。候选池（部门/团队均空）是合法顶层直属成员。
        if (!hasEffectiveAffiliation(anchor)) {
            return false;
        }
        if (anchor.id() == viewerUserId) {
            return true;
        }
        return isAncestorOfPerson(anchor, viewerUserId);
    }

    /**
     * 人员当前归属是否构成有效成员节点。
     *
     * <p>在职是前提；部门/团队字段均空表示候选池顶层直属成员。只声明团队不声明
     * 部门、部门或团队已停用、团队不属于该部门，都不构成有效路径，也不做修复。
     */
    public boolean hasEffectiveAffiliation(TaskOrganizationFacts.Person person) {
        if (person == null || !person.active()) {
            return false;
        }
        if (person.departmentId() == null) {
            return person.teamId() == null;
        }
        TaskOrganizationFacts.DepartmentFact department =
                activeDepartment(person.departmentId()).orElse(null);
        if (department == null) {
            return false;
        }
        if (person.teamId() == null) {
            return true;
        }
        TaskOrganizationFacts.TeamFact team = activeTeam(person.teamId()).orElse(null);
        return team != null && team.departmentId() == person.departmentId();
    }

    /** viewer 是否命中部门组织锚点：部门当前有效负责人或根用户。 */
    public boolean departmentAnchorHit(int departmentId, long viewerUserId) {
        TaskOrganizationFacts.DepartmentFact department = activeDepartment(departmentId).orElse(null);
        if (department == null) {
            return false;
        }
        return activeRoot(viewerUserId) || validDepartmentLeader(department, viewerUserId);
    }

    /** viewer 是否命中团队组织锚点：先有有效团队及父部门，再判负责人或根用户。 */
    public boolean teamAnchorHit(int teamId, long viewerUserId) {
        TaskOrganizationFacts.TeamFact team = activeTeam(teamId).orElse(null);
        if (team == null) {
            return false;
        }
        TaskOrganizationFacts.DepartmentFact department =
                activeDepartment(team.departmentId()).orElse(null);
        if (department == null) {
            return false;
        }
        return activeRoot(viewerUserId)
                || validTeamLeader(team, viewerUserId)
                || validDepartmentLeader(department, viewerUserId);
    }

    /**
     * viewer 是否为人员锚点的实际上级路径成员（不含本人）。
     *
     * <p>供审核人解析使用：团队负责人先于部门负责人，最后是根。
     */
    public boolean isAncestorOfPerson(long anchorUserId, long viewerUserId) {
        TaskOrganizationFacts.Person anchor = facts.findPerson(anchorUserId).orElse(null);
        return isAncestorOfPerson(anchor, viewerUserId);
    }

    public boolean isAncestorOfPerson(TaskOrganizationFacts.Person anchor, long viewerUserId) {
        if (!hasEffectiveAffiliation(anchor) || anchor.id() == viewerUserId) {
            return false;
        }
        // 根用户自身作为人员锚点时没有上级；其人员锚点不命中同级另一个根。
        if (isRootRole(anchor.role())) {
            return false;
        }
        // 候选池/无部门普通成员的上级集合只有创始人、管理员。
        if (anchor.departmentId() == null) {
            return activeRoot(viewerUserId);
        }
        TaskOrganizationFacts.DepartmentFact department =
                activeDepartment(anchor.departmentId()).orElse(null);
        if (department == null) {
            return false;
        }
        if (anchor.teamId() != null) {
            TaskOrganizationFacts.TeamFact team = activeTeam(anchor.teamId()).orElse(null);
            if (team == null || team.departmentId() != anchor.departmentId()) {
                return false;
            }
            if (validTeamLeader(team, viewerUserId)) {
                return true;
            }
        }
        if (validDepartmentLeader(department, viewerUserId)) {
            return true;
        }
        // 组织路径有效时根用户位于所有部门/团队之上。
        return activeRoot(viewerUserId);
    }

    /** 当前人员/部门/团队的有界批量快照；供共享用户端口以同一原语导出集合。 */
    public TaskOrganizationFacts.Snapshot snapshot() {
        return facts.snapshot();
    }

    /**
     * 用一次有界快照构造只读原语。集合展开在同一快照上复用本类路径判定，
     * 不为每个无关人员回查数据库，也不缓存到请求之外。
     */
    public static OrganizationHierarchy fromSnapshot(TaskOrganizationFacts.Snapshot snapshot) {
        return new OrganizationHierarchy(new SnapshotFacts(snapshot));
    }

    public boolean activeRoot(long userId) {
        TaskOrganizationFacts.Person person = facts.findPerson(userId).orElse(null);
        return person != null && person.active()
                && (person.role() == Role.ADMIN || person.role() == Role.FOUNDER);
    }

    public Optional<TaskOrganizationFacts.DepartmentFact> activeDepartment(int departmentId) {
        return facts.findDepartment(departmentId).filter(TaskOrganizationFacts.DepartmentFact::active);
    }

    public Optional<TaskOrganizationFacts.TeamFact> activeTeam(int teamId) {
        return facts.findTeam(teamId).filter(TaskOrganizationFacts.TeamFact::active);
    }

    /**
     * 集合范围由同一组织事实与负责人槽判定导出：根=全部，部门负责人=本部门，
     * 团队负责人=本团队，其他有效成员=本人，无有效部门=不可见。SQL 只展开该范围。
     */
    public CollectionScope collectionScope(long viewerId) {
        TaskOrganizationFacts.Person viewer = facts.findPerson(viewerId).orElse(null);
        if (viewer == null || !viewer.active()) {
            return CollectionScope.none();
        }
        if (isRootRole(viewer.role())) {
            return CollectionScope.all(viewerId);
        }
        // 候选池普通人员与失效归属不提供集合范围。
        if (!hasEffectiveAffiliation(viewer) || viewer.departmentId() == null) {
            return CollectionScope.none();
        }
        TaskOrganizationFacts.DepartmentFact department =
                activeDepartment(viewer.departmentId()).orElse(null);
        if (department == null) {
            return CollectionScope.none();
        }
        if (validDepartmentLeader(department, viewerId)) {
            return CollectionScope.department(viewerId, department.id());
        }
        if (viewer.teamId() != null) {
            TaskOrganizationFacts.TeamFact team = activeTeam(viewer.teamId()).orElse(null);
            if (team == null || team.departmentId() != department.id()) {
                return CollectionScope.none();
            }
            if (validTeamLeader(team, viewerId)) {
                return CollectionScope.team(viewerId, department.id(), team.id());
            }
        }
        return CollectionScope.self(viewerId, department.id());
    }

    public record CollectionScope(boolean allowed, Kind kind, long actorId,
                                  Integer departmentId, Integer teamId) {
        public enum Kind { ALL, DEPARTMENT, TEAM, SELF, NONE }

        public static CollectionScope all(long actorId) {
            return new CollectionScope(true, Kind.ALL, actorId, null, null);
        }

        public static CollectionScope department(long actorId, int departmentId) {
            return new CollectionScope(true, Kind.DEPARTMENT, actorId, departmentId, null);
        }

        public static CollectionScope team(long actorId, int departmentId, int teamId) {
            return new CollectionScope(true, Kind.TEAM, actorId, departmentId, teamId);
        }

        public static CollectionScope self(long actorId, int departmentId) {
            return new CollectionScope(true, Kind.SELF, actorId, departmentId, null);
        }

        public static CollectionScope none() {
            return new CollectionScope(false, Kind.NONE, 0L, null, null);
        }
    }

    public boolean validDepartmentLeader(TaskOrganizationFacts.DepartmentFact department,
                                         long userId) {
        if (department == null || !department.active()
                || department.leaderId() == null
                || department.leaderId() != userId) {
            return false;
        }
        TaskOrganizationFacts.Person leader = facts.findPerson(userId).orElse(null);
        return leader != null && leader.active()
                && !isRootRole(leader.role())
                && Objects.equals(leader.departmentId(), department.id())
                && leader.teamId() == null;
    }

    public boolean validTeamLeader(TaskOrganizationFacts.TeamFact team, long userId) {
        if (team == null || !team.active() || team.leaderId() == null || team.leaderId() != userId) {
            return false;
        }
        TaskOrganizationFacts.Person leader = facts.findPerson(userId).orElse(null);
        return leader != null && leader.active()
                && !isRootRole(leader.role())
                && Objects.equals(leader.departmentId(), team.departmentId())
                && Objects.equals(leader.teamId(), team.id());
    }

    /** 该人员当前是否属于任务部门，或为位于部门之上的根用户。 */
    public boolean belongsToDepartmentOrAbove(TaskOrganizationFacts.Person person, int departmentId) {
        if (person == null || !person.active()) {
            return false;
        }
        if (isRootRole(person.role())) {
            return true;
        }
        // 任务部门内但团队/部门错配或停用的人员不是有效人员锚点。
        return hasEffectiveAffiliation(person)
                && Objects.equals(person.departmentId(), departmentId);
    }

    public static boolean isRootRole(Role role) {
        return role == Role.ADMIN || role == Role.FOUNDER;
    }

    /** 单次快照上的事实视图；所有查找都是内存操作，不再访问数据库。 */
    private static final class SnapshotFacts implements TaskOrganizationFacts {
        private final TaskOrganizationFacts.Snapshot snapshot;
        private final Map<Long, Person> people = new LinkedHashMap<>();
        private final Map<Integer, DepartmentFact> departments = new LinkedHashMap<>();
        private final Map<Integer, TeamFact> teams = new LinkedHashMap<>();

        private SnapshotFacts(TaskOrganizationFacts.Snapshot snapshot) {
            this.snapshot = Objects.requireNonNull(snapshot);
            for (Person person : snapshot.people()) {
                people.put(person.id(), person);
            }
            for (DepartmentFact department : snapshot.departments()) {
                departments.put(department.id(), department);
            }
            for (TeamFact team : snapshot.teams()) {
                teams.put(team.id(), team);
            }
        }

        @Override
        public Optional<Person> findPerson(long userId) {
            return Optional.ofNullable(people.get(userId));
        }

        @Override
        public Optional<DepartmentFact> findDepartment(int departmentId) {
            return Optional.ofNullable(departments.get(departmentId));
        }

        @Override
        public Optional<TeamFact> findTeam(int teamId) {
            return Optional.ofNullable(teams.get(teamId));
        }

        @Override
        public Snapshot snapshot() {
            return snapshot;
        }

        @Override
        public List<Long> activeMemberIdsOfTeam(int teamId) {
            TeamFact team = teams.get(teamId);
            if (team == null || !team.active()) {
                return List.of();
            }
            DepartmentFact department = departments.get(team.departmentId());
            if (department == null || !department.active()) {
                return List.of();
            }
            return snapshot.people().stream()
                    .filter(Person::active)
                    .filter(person -> Integer.valueOf(teamId).equals(person.teamId())
                            && Integer.valueOf(team.departmentId()).equals(person.departmentId()))
                    .map(Person::id)
                    .sorted()
                    .toList();
        }

        @Override
        public Optional<Long> founderId() {
            return snapshot.people().stream()
                    .filter(Person::active)
                    .filter(person -> person.role() == Role.FOUNDER)
                    .map(Person::id)
                    .min(Long::compareTo);
        }
    }
}
