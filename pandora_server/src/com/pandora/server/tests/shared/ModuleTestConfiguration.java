package com.pandora.server.tests.shared;
import com.pandora.server.services.AdminAuditLogModule.AuditActorFactsPort;
import com.pandora.server.services.UserModule.CurrentActorPort;
import com.pandora.server.services.UserModule.UserFactsPort;


import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.schema.Role;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.services.UserModule.CurrentOperatorProvider;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import com.pandora.server.services.RolePermissionModule.OrganizationHierarchy;
import com.pandora.server.requests.TaskCreateRequest;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.*;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.scheduling.TaskScheduler;
import org.mockito.Mockito;
import org.springframework.web.context.request.RequestContextHolder;
import org.springframework.web.context.request.ServletRequestAttributes;
import java.util.*;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.ThreadLocalRandom;
import java.util.concurrent.atomic.AtomicLong;
import java.util.stream.Collectors;

/** 测试身份落入真实组织表，登录令牌仍由测试夹具提供。 */
@TestConfiguration(proxyBeanMethods=false)
@Import(ControlledSchedulerConfiguration.class)
public class ModuleTestConfiguration {
    @Bean @Primary
    public TestUsers moduleTestUsers(JdbcTemplate jdbc, OrganizationHierarchy hierarchy) {
        TestUsers users = new TestUsers();
        users.useDatabaseFacts(jdbc, hierarchy);
        return users;
    }

    /**
     * 测试环境的操作者快照：真实 app_user 行优先（审计快照用例会显式落行），
     * 没有落行的测试身份使用稳定的内存快照，避免要求每个既有测试都建用户。
     */
    @Bean @Primary
    public AuditActorFactsPort moduleTestAuditActorFacts(TestUsers users, JdbcTemplate jdbc) {
        return id -> {
            List<AuditActorFactsPort.Snapshot> rows = jdbc.query(
                    "select real_name, position_name from app_user where user_id=?",
                    (rs, row) -> new AuditActorFactsPort.Snapshot(
                            id, rs.getString("real_name"), rs.getString("position_name")),
                    id);
            if (!rows.isEmpty()) {
                return Optional.of(rows.get(0));
            }
            return users.find(id).map(fact -> new AuditActorFactsPort.Snapshot(
                    id, "测试用户" + id, label(fact.role())));
        };
    }

    private static String label(Role role) {
        return switch (role) {
            case ADMIN -> "管理员";
            case FOUNDER -> "创始人";
            case DEPARTMENT_HEAD -> "部门老总";
            case TEAM_LEAD -> "团队长";
            case EMPLOYEE -> "员工";
        };
    }

    public static class TestUsers implements CurrentActorPort, UserFactsPort, CurrentOperatorProvider {
        /** 历史测试身份从 1 开始；测试库不会在构建之间清空，必须避开这段已落库的 ID。 */
        public static final long LEGACY_ID_LIMIT = 1_000_000_000L;
        /** 每个 JVM 使用独立的身份命名空间，避免下一次构建复用上一次提交的 journal 行。 */
        private static final long RUN_ID_BASE = ThreadLocalRandom.current().nextLong(
                LEGACY_ID_LIMIT + 1, 1L << 49);
        private static final AtomicLong sequence = new AtomicLong();
        private final Map<Long,UserFact> facts = new ConcurrentHashMap<>();
        private final Map<String,Long> tokens = new ConcurrentHashMap<>();
        private final Map<Long,Set<Long>> managedMembers = new ConcurrentHashMap<>();
        private final Map<Long,OrgSlot> orgSlots = new ConcurrentHashMap<>();
        private final ThreadLocal<UserFact> operator = new ThreadLocal<>();
        private JdbcTemplate jdbc;
        private OrganizationHierarchy hierarchy;
        private Integer departmentId;
        private String departmentName;
        private boolean singleFounder;
        public void useDatabaseFacts(JdbcTemplate jdbc, OrganizationHierarchy hierarchy) {
            this.jdbc = jdbc;
            this.hierarchy = hierarchy;
            this.departmentName = "test-dept-" + UUID.randomUUID();
        }
        public void enableDatabaseIdentities(JdbcTemplate jdbc) {
            this.jdbc = jdbc;
            this.departmentName = "test-dept-" + RUN_ID_BASE + "-" + UUID.randomUUID();
            create(Role.FOUNDER);
        }
        /** 生命周期类测试把创始人视为同一当前唯一审核人，避免多次 create 互相降级。 */
        public void enableSingleFounder() {
            this.singleFounder = true;
        }
        public Integer ensureTestDepartment() {
            return jdbc == null ? null : ensureDepartment();
        }
        /** 根用户的创建夹具也显式提交部门，不能依赖旧的创建人归属推断。 */
        public TaskCreateRequest inDepartment(long creatorId, TaskCreateRequest request) {
            Integer selected = jdbc.queryForObject(
                    "select department_id from app_user where user_id=?", Integer.class, creatorId);
            if (find(creatorId).map(f -> f.role() == Role.ADMIN || f.role() == Role.FOUNDER).orElse(false)
                    && request.departmentId() != null) selected = request.departmentId();
            if (selected == null) selected = ensureTestDepartment();
            return new TaskCreateRequest(request.name(), request.detail(), request.startTime(),
                    request.endTime(), request.assigneeUserIds(), selected,
                    request.allDay(), request.initialTagIds(), request.customerIds());
        }
        /** 清理本测试身份命名空间产生的库行，避免污染全局分页/汇总类用例。 */
        public void cleanupDatabase() {
            if (jdbc == null) return;
            String testTasks = "select id from task where creator_id>=" + LEGACY_ID_LIMIT
                    + " or responsible_user_id>=" + LEGACY_ID_LIMIT;
            jdbc.update("delete from notification_user where user_id>=? or notification_id in "
                    + "(select id from notification where target_id in (" + testTasks + "))", LEGACY_ID_LIMIT);
            jdbc.update("delete from notification where target_id in (" + testTasks + ") or actor_id>=?",
                    LEGACY_ID_LIMIT);
            String testLiaisons = "select id from liaison where author_user_id>=" + LEGACY_ID_LIMIT
                    + " or reviewer_user_id>=" + LEGACY_ID_LIMIT;
            jdbc.update("delete from notification_user where notification_id in "
                    + "(select id from notification where target_type='CUSTOMER_LIAISON' "
                    + "and target_id in (" + testLiaisons + "))");
            jdbc.update("delete from notification where target_type='CUSTOMER_LIAISON' "
                    + "and target_id in (" + testLiaisons + ")");
            jdbc.update("delete from task_handover_request where task_id in (" + testTasks + ")");
            jdbc.update("delete from customer_task where task_id in (" + testTasks + ") or bound_by>=?",
                    LEGACY_ID_LIMIT);
            jdbc.update("delete from customer_user where user_id>=? or granted_by>=?",
                    LEGACY_ID_LIMIT, LEGACY_ID_LIMIT);
            jdbc.update("delete from task_version where task_id in (" + testTasks + ")");
            jdbc.update("delete from task_user where user_id>=? or task_id in (" + testTasks + ")",
                    LEGACY_ID_LIMIT);
            jdbc.update("delete from task where creator_id>=? or responsible_user_id>=?",
                    LEGACY_ID_LIMIT, LEGACY_ID_LIMIT);
            jdbc.update("delete from comment where creator_id>=?", LEGACY_ID_LIMIT);
            jdbc.update("delete from journal where creator_id>=?", LEGACY_ID_LIMIT);
            jdbc.update("delete from team where team_name like 'test-team-%'");
            jdbc.update("delete from department where dept_name like 'test-dept-%'");
            // employee_contract / liaison 对 app_user 是 RESTRICT 外键；测试身份释放前
            // 必须按依赖顺序清理对接记录与合同，不能放宽生产外键。
            jdbc.update("delete from liaison where author_user_id>=? or reviewer_user_id>=?",
                    LEGACY_ID_LIMIT, LEGACY_ID_LIMIT);
            jdbc.update("delete from employee_contract where user_id>=?", LEGACY_ID_LIMIT);
            jdbc.update("delete from app_user where user_id>=?", LEGACY_ID_LIMIT);
            facts.clear();
            managedMembers.clear();
            orgSlots.clear();
            departmentId = null;
            departmentName = "test-dept-" + UUID.randomUUID();
            singleFounder = false;
        }
        public UserFact create(Role role) {
            if (role == Role.ADMIN && jdbc != null) {
                UserFact reused = reusableAdmin();
                if (reused != null) return reused;
            }
            if (singleFounder && role == Role.FOUNDER) {
                Optional<UserFact> existing = facts.values().stream()
                        .filter(fact -> fact.role() == Role.FOUNDER).findFirst();
                if (existing.isPresent()) return existing.get();
            }
            long id;
            do {
                id = RUN_ID_BASE + sequence.incrementAndGet();
            } while (jdbc != null && jdbc.queryForObject(
                    "select count(*) from app_user where user_id=?", Integer.class, id) != 0);
            UserFact user = new UserFact(id,role);
            facts.put(user.id(),user);
            if (jdbc != null) persist(user, role);
            return user;
        }

        /**
         * 单管理员约束下测试库最多保留一个当前管理员。优先复用本夹具仍有效的
         * 管理员，其次接管库中已有管理员；无法复用时返回 null，由 create() 插入。
         * 接管时把外部夹具留下的姓名/状态归一为测试身份，避免跨用例核对面板漂移。
         */
        private UserFact reusableAdmin() {
            UserFact cached = facts.values().stream()
                    .filter(fact -> fact.role() == Role.ADMIN)
                    .findFirst().orElse(null);
            if (cached != null && adminRowExists(cached.id())) {
                normalizeAdmin(cached.id(), false);
                return cached;
            }
            if (cached != null) {
                facts.remove(cached.id());
            }
            Long existing = jdbc.query(
                    "select user_id from app_user where position_name='管理员' order by user_id limit 1",
                    rs -> rs.next() ? rs.getLong(1) : null);
            if (existing == null) return null;
            UserFact adopted = new UserFact(existing, Role.ADMIN);
            facts.put(existing, adopted);
            normalizeAdmin(existing, true);
            return adopted;
        }

        private boolean adminRowExists(long id) {
            return jdbc.queryForObject(
                    "select count(*) from app_user where user_id=? and position_name='管理员'",
                    Integer.class, id) > 0;
        }

        private void normalizeAdmin(long id, boolean clearOrganization) {
            jdbc.update("update app_user set username=?, real_name=?, position_name='管理员', "
                            + "status='ENABLED'"
                            + (clearOrganization ? ", department_id=null, team_id=null" : "")
                            + " where user_id=?",
                    "test-" + id, "测试用户" + id, id);
        }

        public void role(long id, Role role) {
            facts.put(id,new UserFact(id,role));
            if (jdbc != null) updateDatabaseRole(id, role);
        }
        public void remove(long id) { facts.remove(id); }
        /** Explicit organization facts for module fixtures; no role-only cross-team grant. */
        public void manage(UserFact manager, UserFact... members) {
            Set<Long> ids = Arrays.stream(members).map(UserFact::id).collect(Collectors.toSet());
            Set<Long> previous = managedMembers.getOrDefault(manager.id(), Set.of());
            managedMembers.put(manager.id(), ids);
            if (jdbc != null) persistManagement(manager, ids, previous);
        }
        private void persist(UserFact user, Role role) {
            if (role == Role.FOUNDER) {
                // 每轮测试使用当前创始人作为唯一审核人兜底，避免历史测试数据抢先命中。
                jdbc.update("update app_user set position_name='员工' where position_name='创始人'");
            }
            Integer dept = null;
            Integer team = null;
            if (role == Role.EMPLOYEE || role == Role.DEPARTMENT_HEAD || role == Role.TEAM_LEAD) {
                dept = ensureDepartment();
            }
            if (role == Role.DEPARTMENT_HEAD) {
                String name = "test-dept-" + user.id() + "-" + UUID.randomUUID();
                jdbc.update("insert into department(dept_name,leader_id,status,created_at,updated_at) "
                        + "values(?,null,'ENABLED',current_timestamp,current_timestamp)", name);
                dept = jdbc.queryForObject("select dept_id from department where dept_name=?", Integer.class, name);
            }
            if (role == Role.TEAM_LEAD) {
                jdbc.update("insert into team(team_name,dept_id,leader_id,status,created_at,updated_at) "
                                + "values(?,?,null,'ENABLED',current_timestamp,current_timestamp)",
                        "test-team-" + user.id() + "-" + UUID.randomUUID(), dept);
                team = jdbc.queryForObject("select max(team_id) from team where dept_id=?", Integer.class, dept);
            }
            jdbc.update("insert into app_user(user_id,username,password_hash,real_name,position_name,"
                            + "department_id,team_id,status,created_at,updated_at) "
                            + "values(?,?,?,?,?,?,?,'ENABLED',current_timestamp,current_timestamp)",
                    user.id(), "test-" + user.id(), "unused", "测试用户" + user.id(),
                    label(role), dept, team);
            if (role == Role.TEAM_LEAD) {
                jdbc.update("update team set leader_id=? where team_id=?", user.id(), team);
            }
            if (role == Role.DEPARTMENT_HEAD) {
                jdbc.update("update department set leader_id=? where dept_id=?", user.id(), dept);
            }
            if (dept != null) orgSlots.put(user.id(), new OrgSlot(dept, team));
        }
        private Integer ensureDepartment() {
            if (departmentId != null && jdbc.queryForObject(
                    "select count(*) from department where dept_id=? and status='ENABLED'",
                    Integer.class, departmentId) == 0) {
                departmentId = null;
            }
            if (departmentId == null) {
                jdbc.update("insert into department(dept_name,leader_id,status,created_at,updated_at) "
                                + "values(?,null,'ENABLED',current_timestamp,current_timestamp)",
                        departmentName);
                departmentId = jdbc.queryForObject(
                        "select dept_id from department where dept_name=?", Integer.class, departmentName);
            }
            return departmentId;
        }
        private void persistManagement(UserFact manager, Set<Long> memberIds, Set<Long> previous) {
            OrgSlot slot = orgSlots.get(manager.id());
            if (slot == null) return;
            for (Long member : memberIds) {
                jdbc.update("update app_user set department_id=?, team_id=? where user_id=?",
                        slot.departmentId(), slot.teamId(), member);
                orgSlots.put(member, slot);
            }
            if (memberIds.isEmpty()) {
                for (Long old : previous) {
                    jdbc.update("update app_user set team_id=null where user_id=?", old);
                    orgSlots.put(old, new OrgSlot(slot.departmentId(), null));
                }
            }
        }
        private void updateDatabaseRole(long id, Role role) {
            if (role == Role.ADMIN || role == Role.FOUNDER) {
                jdbc.update("update app_user set department_id=null, team_id=null where user_id=?", id);
            }
            jdbc.update("update app_user set position_name=? where user_id=?", label(role), id);
            if (role != Role.ADMIN && role != Role.FOUNDER && role != Role.TEAM_LEAD) {
                jdbc.update("update team set leader_id=null where leader_id=?", id);
                jdbc.update("update app_user set team_id=null where user_id=?", id);
            }
        }
        private record OrgSlot(Integer departmentId, Integer teamId) {}

        @Override public boolean isAncestorOrSelf(long anchorId, long viewerId) {
            return find(anchorId).isPresent() && find(viewerId).isPresent()
                    && hierarchy.personAnchorHit(anchorId, viewerId);
        }

        @Override public Set<Long> subordinateIds(long actorId) {
            if (find(actorId).isEmpty()) return Set.of();
            return facts.keySet().stream()
                    .filter(id -> id != actorId && hierarchy.personAnchorHit(id, actorId))
                    .collect(Collectors.toSet());
        }
        /** 直接调用服务层时显式指定当前操作者；HTTP 调用仍按 Authorization 解析。 */
        public void actAs(UserFact user) { operator.set(user); }
        public void clearActor() { operator.remove(); }
        public String authorization(UserFact user) {
            String token = "Bearer " + UUID.randomUUID();
            tokens.put(token,user.id()); return token;
        }
        public long authenticatedId(String authorization) {
            Long id = authorization == null ? null : tokens.get(authorization);
            if (id == null) throw new BusinessException("UNAUTHENTICATED",401,"测试身份未认证");
            return id;
        }
        public Optional<UserFact> find(long id) { return Optional.ofNullable(facts.get(id)); }
        public Set<Long> idsWithRoles(Set<Role> roles) {
            return facts.values().stream().filter(u -> roles.contains(u.role()))
                    .map(UserFact::id).collect(Collectors.toSet());
        }
        public void subordinate(long actorId, long targetId) {
            managedMembers.computeIfAbsent(actorId, ignored -> ConcurrentHashMap.newKeySet()).add(targetId);
            if (jdbc != null) {
                persistManagement(facts.get(actorId), managedMembers.get(actorId), Set.of());
            }
        }
        @Override
        public UserFact currentOperator() {
            UserFact direct = operator.get();
            if (direct != null) {
                return direct;
            }
            var attributes = RequestContextHolder.getRequestAttributes();
            String authorization = attributes instanceof ServletRequestAttributes request
                    ? request.getRequest().getHeader("Authorization") : null;
            long id = authenticatedId(authorization);
            return find(id).orElseThrow(() ->
                    new BusinessException("UNAUTHENTICATED",401,"测试身份未认证"));
        }
    }
}

/** 独立于测试身份夹具，使用真实认证的全应用测试也能在 test 环境捕获任务。 */
@Configuration(proxyBeanMethods = false)
@Profile("test")
class ControlledSchedulerConfiguration {
    @Bean
    @Primary
    TaskScheduler controlledTaskScheduler() {
        return Mockito.mock(TaskScheduler.class);
    }
}
