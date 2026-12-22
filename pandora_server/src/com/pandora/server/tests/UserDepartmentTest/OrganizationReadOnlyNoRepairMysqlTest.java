package com.pandora.server.tests.UserDepartmentTest;

import com.pandora.server.tests.shared.ModuleTestConfiguration;
import com.pandora.server.tests.shared.TestDatabaseFixtures;

import com.pandora.server.tests.TaskHistoryTest.TaskHistoryMysqlTest;
import com.pandora.server.repositories.TaskRepository.TaskOrganizationJdbcAdapter;
import com.pandora.server.services.UserModule.UserFactsAdapter;
import com.pandora.server.repositories.RolePermissionRepository.RolePermissionRepository;
import com.pandora.server.repositories.TaskRepository.TaskRepository;
import com.pandora.server.repositories.TaskUserRepository.TaskUserRepository;
import com.pandora.server.schema.Task;
import com.pandora.server.services.RolePermissionModule.OrganizationHierarchy;
import com.pandora.server.services.PermissionService;
import com.pandora.server.services.RolePermissionModule.ServicePermissionCriteria;
import com.pandora.server.services.TaskModule.TaskOrganizationFacts;
import com.pandora.server.services.TaskModule.TaskPermission;
import com.pandora.server.services.TaskModule.TaskReviewerResolver;
import com.pandora.server.services.TaskService;
import com.pandora.server.tests.TaskTest.FocusedTaskMysqlApplication;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.context.annotation.AnnotationConfigApplicationContext;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.context.annotation.Primary;
import org.springframework.jdbc.core.JdbcTemplate;

import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 纯判断不写数据的真实 MySQL 回归。
 *
 * <p>使用显式 focused graph；TaskPermission 使用真实 TaskOrganizationJdbcAdapter、
 * OrganizationHierarchy、TaskReviewerResolver 与真实 role_permission 读取接缝，
 * 不 mock 权限或组织事实。通知作为既有 C 边界 mock，不参与判断。
 */
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
public class OrganizationReadOnlyNoRepairMysqlTest {

    @Test
    void readOnlyNoRepair() throws Exception {
        run();
    }

    static void run() throws Exception {
        String url = databaseUrl();
        String user = System.getenv().getOrDefault("DB_USER", "root");
        String password = System.getenv().getOrDefault("DB_PASSWORD", "");
        List<String> keys = List.of("spring.datasource.url", "spring.datasource.username",
                "spring.datasource.password", "spring.datasource.driver-class-name",
                "spring.jpa.hibernate.ddl-auto", "spring.jpa.database-platform",
                "spring.flyway.enabled", "spring.main.web-application-type");
        Map<String, String> previous = new LinkedHashMap<>();
        for (String key : keys) previous.put(key, System.getProperty(key));
        System.setProperty("spring.datasource.url", url);
        System.setProperty("spring.datasource.username", user);
        System.setProperty("spring.datasource.password", password);
        System.setProperty("spring.datasource.driver-class-name", "com.mysql.cj.jdbc.Driver");
        System.setProperty("spring.jpa.hibernate.ddl-auto", "none");
        System.setProperty("spring.jpa.database-platform", "org.hibernate.dialect.MySQLDialect");
        System.setProperty("spring.flyway.enabled", "false");
        System.setProperty("spring.main.web-application-type", "none");
        try (AnnotationConfigApplicationContext context = new AnnotationConfigApplicationContext()) {
            context.registerBean(RealPermissionConfig.class, RealPermissionConfig::new);
            context.register(FocusedTaskMysqlApplication.class,
                    TaskHistoryMysqlTest.Beans.class, ModuleTestConfiguration.class);
            context.refresh();
            JdbcTemplate jdbc = context.getBean(JdbcTemplate.class);
            TestDatabaseFixtures.requireIsolatedDatabase(jdbc);
            TaskPermission permission = context.getBean(TaskPermission.class);
            TaskRepository tasks = context.getBean(TaskRepository.class);
            TaskService service = context.getBean(TaskService.class);
            Seed seed = seed(jdbc);
            try {
                Task valid = tasks.findById(seed.valid).orElseThrow();
                Task departed = tasks.findById(seed.departedOwned).orElseThrow();
                Task cross = tasks.findById(seed.crossOwned).orElseThrow();
                assertTrue(tasks.findById(seed.archivedOwned).isEmpty(),
                        "归档任务必须被普通 getter 排除");

                Map<String, List<Map<String, Object>>> before = snapshot(jdbc);
                for (int round = 0; round < 3; round++) {
                    assertTrue(permission.canView(seed.head1, valid),
                            "valid scope=" + permission.viewScope(seed.head1)
                                    + " permission=" + permission.getClass().getName()
                                    + " dept=" + valid.getDepartmentId()
                                    + " owner=" + valid.getResponsibleUserId());
                    assertTrue(permission.canEdit(seed.owner11, valid));
                    assertFalse(permission.canEdit(seed.head1, valid));
                    assertTrue(permission.canReview(seed.lead1, valid));
                    assertFalse(permission.canReview(seed.head1, valid));
                    assertEquals(java.util.Optional.of(seed.lead1),
                            permission.currentReviewer(valid));

                    assertTrue(permission.canView(seed.head1, cross),
                            "独立部门锚点可以查看跨部门脏任务 scope="
                                    + permission.viewScope(seed.head1) + " dept="
                                    + cross.getDepartmentId() + " owner="
                                    + cross.getResponsibleUserId());
                    assertFalse(permission.canEdit(seed.head1, cross));
                    assertFalse(permission.canReview(seed.head1, cross));
                    assertTrue(permission.currentReviewer(cross).isEmpty(),
                            "跨部门非法 owner 不推造审核人");
                    assertFalse(permission.canEdit(seed.crossOwner, cross),
                            "非法跨部门 owner 不能编辑");

                    assertTrue(permission.canView(seed.viewer12, departed),
                            "独立有效普通关联锚点可以查看负责人离职脏任务");
                    assertFalse(permission.canEdit(seed.viewer12, departed));
                    assertFalse(permission.canReview(seed.lead1, departed));
                    assertTrue(permission.currentReviewer(departed).isEmpty(),
                            "离职 owner 不推造审核人");

                    var scope = permission.viewScope(seed.head1);
                    assertEquals(scope, permission.viewScope(seed.head1));
                    assertTrue(scope.allowed());
                    // 同一实际组织树的集合读取；只读，不调用 succession/通知写入。
                    service.list(seed.head1, null, 0, 20);
                    service.list(seed.viewer12, null, 0, 20);
                }
                assertEquals(before, snapshot(jdbc),
                        "纯权限判断前后 task/task_user/notification/notification_user/"
                                + "app_user/department/team/business_audit_log/task_version/"
                                + "role_permission 持久事实必须完全不变");
            } finally {
                cleanup(jdbc, seed);
            }
        } finally {
            for (String key : keys) {
                String value = previous.get(key);
                if (value == null) System.clearProperty(key);
                else System.setProperty(key, value);
            }
        }
    }

    private static Seed seed(JdbcTemplate jdbc) {
        long base = 10_100_000_000L + (System.nanoTime() % 1_000_000);
        long founder = base;
        Long existingAdmin = jdbc.query(
                "select user_id from app_user where position_name='管理员' "
                        + "and legacy_admin=false order by user_id limit 1",
                rs -> rs.next() ? rs.getLong(1) : null);
        boolean createdAdmin = existingAdmin == null;
        long admin = createdAdmin ? base + 1 : existingAdmin;
        long head1 = base + 2;
        long head2 = base + 3;
        long lead1 = base + 4;
        long owner11 = base + 5;
        long viewer12 = base + 6;
        long departed = base + 7;
        long crossOwner = base + 8;
        int dept1 = jdbc.queryForObject("select coalesce(max(dept_id),0)+1 from department", Integer.class);
        int dept2 = dept1 + 1;
        int dept3 = dept1 + 2;
        int team1 = jdbc.queryForObject("select coalesce(max(team_id),0)+1 from team", Integer.class);
        int team2 = team1 + 1;
        jdbc.update("insert into app_user(user_id,username,password_hash,real_name,position_name,"
                        + "status,department_id,team_id) values(?,?,?,?,?,'ENABLED',?,?)",
                founder, "ro_founder_" + base, "x", "创始人", "创始人", null, null);
        if (createdAdmin) {
            jdbc.update("insert into app_user(user_id,username,password_hash,real_name,position_name,"
                            + "status,department_id,team_id) values(?,?,?,?,?,'ENABLED',?,?)",
                    admin, "ro_admin_" + base, "x", "管理员", "管理员", null, null);
        }
        jdbc.update("insert into app_user(user_id,username,password_hash,real_name,position_name,"
                        + "status,department_id,team_id) values(?,?,?,?,?,'ENABLED',?,?)",
                head1, "ro_head1_" + base, "x", "部门老总", "部门老总", dept1, null);
        jdbc.update("insert into app_user(user_id,username,password_hash,real_name,position_name,"
                        + "status,department_id,team_id) values(?,?,?,?,?,'ENABLED',?,?)",
                head2, "ro_head2_" + base, "x", "部门老总", "部门老总", dept2, null);
        jdbc.update("insert into app_user(user_id,username,password_hash,real_name,position_name,"
                        + "status,department_id,team_id) values(?,?,?,?,?,'ENABLED',?,?)",
                lead1, "ro_lead1_" + base, "x", "团队长", "团队长", dept1, team1);
        jdbc.update("insert into app_user(user_id,username,password_hash,real_name,position_name,"
                        + "status,department_id,team_id) values(?,?,?,?,?,'ENABLED',?,?)",
                owner11, "ro_owner_" + base, "x", "员工", "员工", dept1, team1);
        jdbc.update("insert into app_user(user_id,username,password_hash,real_name,position_name,"
                        + "status,department_id,team_id) values(?,?,?,?,?,'ENABLED',?,?)",
                viewer12, "ro_viewer_" + base, "x", "员工", "员工", dept1, team1);
        jdbc.update("insert into app_user(user_id,username,password_hash,real_name,position_name,"
                        + "status,department_id,team_id) values(?,?,?,?,?,'DISABLED',?,?)",
                departed, "ro_departed_" + base, "x", "员工", "员工", dept1, team1);
        jdbc.update("insert into app_user(user_id,username,password_hash,real_name,position_name,"
                        + "status,department_id,team_id) values(?,?,?,?,?,'ENABLED',?,?)",
                crossOwner, "ro_cross_" + base, "x", "员工", "员工", dept2, team2);
        jdbc.update("insert into department(dept_id,dept_name,leader_id,status) values(?,?,?,'ENABLED')",
                dept1, "ro-d1-" + base, head1);
        jdbc.update("insert into department(dept_id,dept_name,leader_id,status) values(?,?,?,'ENABLED')",
                dept2, "ro-d2-" + base, head2);
        jdbc.update("insert into department(dept_id,dept_name,leader_id,status) values(?,?,NULL,'DISABLED')",
                dept3, "ro-d3-" + base);
        jdbc.update("insert into team(team_id,team_name,dept_id,leader_id,status) values(?,?,?,?,'ENABLED')",
                team1, "ro-t1-" + base, dept1, lead1);
        jdbc.update("insert into team(team_id,team_name,dept_id,leader_id,status) values(?,?,?,?,'ENABLED')",
                team2, "ro-t2-" + base, dept2, null);
        long valid = task(jdbc, base + 10, owner11, dept1, "VALID", "PENDING_REVIEW", 1);
        long departedOwned = task(jdbc, base + 11, departed, dept1, "DEPARTED", "PENDING_REVIEW", 0);
        long crossOwned = task(jdbc, base + 12, crossOwner, dept1, "CROSS", "IN_PROGRESS", 0);
        long archivedOwned = task(jdbc, base + 13, owner11, dept3, "ARCHIVED", "IN_PROGRESS", 0);
        jdbc.update("insert into task_user(task_id,user_id,display_order,disabled) values(?,?,?,0)",
                valid, viewer12, 3);
        jdbc.update("insert into task_user(task_id,user_id,display_order,disabled) values(?,?,?,0)",
                departedOwned, viewer12, 4);
        jdbc.update("insert into task_user(task_id,user_id,display_order,disabled) values(?,?,?,0)",
                crossOwned, viewer12, 5);
        long notification = base + 20;
        jdbc.update("insert into notification(id,event_type,target_id,target_type,occurred_at,"
                        + "actor_id,actor_name_snapshot,title,body_summary,target_name_snapshot,"
                        + "task_revision,resolution_state,created_at) values(?,'TASK_REVIEW_REQUESTED',"
                        + "?,'TASK',utc_timestamp(3),?,?,?,?,?,1,'OPEN',utc_timestamp(3))",
                notification, valid, head1, "部门老总", "纯权限", "纯权限", "valid");
        jdbc.update("insert into notification_user(notification_id,user_id,delivered_at,read_at) "
                + "values(?,?,utc_timestamp(3),utc_timestamp(3))", notification, viewer12);
        jdbc.update("insert into business_audit_log(occurred_at,actor_user_id,actor_name,"
                        + "actor_position,action_code,target_type,target_id,before_json,success) "
                        + "values(utc_timestamp(3),?,?,?,'TASK_CREATE','TASK',?,'{}',true)",
                head1, "部门老总", "部门老总", valid);
        jdbc.update("insert into task_version(task_id,version_no,recorded_at,actor_user_id,actor_name,"
                        + "action_code,change_summary,snapshot_json,content_hash) values(?,1,"
                        + "utc_timestamp(3),?,?, 'TASK_CREATE','seed','{\"name\":\"valid\"}',?)",
                valid, head1, "部门老总", "a".repeat(64));
        return new Seed(valid, departedOwned, crossOwned, archivedOwned, head1, head2,
                lead1, owner11, viewer12, departed, crossOwner, dept1, dept2, dept3, team1, team2,
                notification, base, admin, createdAdmin);
    }

    private static long task(JdbcTemplate jdbc, long id, long owner, int department,
                             String name, String status, long revision) {
        jdbc.update("insert into task(id,name,detail,creator_id,department_id,responsible_user_id,"
                        + "start_time,end_time,effective_end_time,status,all_day,created_time,"
                        + "notification_revision) values(?,?,?,?,?,?,utc_timestamp(3),"
                        + "date_add(utc_timestamp(3), interval 2 hour),"
                        + "date_add(utc_timestamp(3), interval 2 hour),?,0,utc_timestamp(3),?)",
                id, name, "detail", owner, department, owner, status, revision);
        return id;
    }

    private static Map<String, List<Map<String, Object>>> snapshot(JdbcTemplate jdbc) {
        Map<String, List<Map<String, Object>>> rows = new LinkedHashMap<>();
        Map<String, String> tables = new LinkedHashMap<>();
        tables.put("task", "id");
        tables.put("task_user", "id");
        tables.put("notification", "id");
        tables.put("notification_user", "id");
        tables.put("app_user", "user_id");
        tables.put("department", "dept_id");
        tables.put("team", "team_id");
        tables.put("business_audit_log", "id");
        tables.put("task_version", "id");
        tables.put("role_permission", "role_name,operation_name,resource_name");
        for (Map.Entry<String, String> entry : tables.entrySet()) {
            rows.put(entry.getKey(), jdbc.queryForList(
                    "select * from " + entry.getKey() + " order by " + entry.getValue()));
        }
        return rows;
    }

    private static void cleanup(JdbcTemplate jdbc, Seed seed) {
        jdbc.update("delete from task_version where task_id in (?,?,?,?)",
                seed.valid, seed.departedOwned, seed.crossOwned, seed.archivedOwned);
        jdbc.update("delete from notification_user where notification_id=?", seed.notification);
        jdbc.update("delete from notification where id=?", seed.notification);
        jdbc.update("delete from task_user where task_id in (?,?,?)",
                seed.valid, seed.departedOwned, seed.crossOwned);
        jdbc.update("delete from task where id in (?,?,?,?)",
                seed.valid, seed.departedOwned, seed.crossOwned, seed.archivedOwned);
        jdbc.update("delete from business_audit_log where target_type='TASK' and target_id=?",
                seed.valid);
        jdbc.update("delete from team where team_id in (?,?)", seed.team1, seed.team2);
        jdbc.update("delete from department where dept_id in (?,?,?)",
                seed.dept1, seed.dept2, seed.dept3);
        jdbc.update("delete from app_user where user_id in (?,?,?,?,?,?,?,?)",
                seed.founder, seed.head1, seed.head2, seed.lead1, seed.owner11,
                seed.viewer12, seed.departed, seed.crossOwner);
        if (seed.createdAdmin) {
            jdbc.update("delete from app_user where user_id=?", seed.admin);
        }
    }

    private static String databaseUrl() {
        String name = System.getenv("TEST_DB_NAME");
        if (name == null || name.isBlank()) name = System.getenv("DB_NAME");
        if (name == null || name.isBlank()) name = "pandora_test";
        if (!(name.startsWith("pandora_test") || name.startsWith("pandora_ci"))) {
            throw new IllegalStateException("需要隔离测试库，got " + name);
        }
        return "jdbc:mysql://" + System.getenv().getOrDefault("DB_HOST", "127.0.0.1") + ":"
                + System.getenv().getOrDefault("DB_PORT", "3306") + "/" + name
                + "?characterEncoding=UTF-8&connectionTimeZone=UTC&forceConnectionTimeZoneToSession=true"
                + "&sslMode=DISABLED&allowPublicKeyRetrieval=true";
    }

    @Configuration(proxyBeanMethods = false)
    static class RealPermissionConfig {
        @Bean
        @Primary
        TaskPermission realTaskPermission(TaskOrganizationFacts facts,
                                           OrganizationHierarchy hierarchy,
                                           TaskReviewerResolver reviewers,
                                           TaskUserRepository taskUsers,
                                           RolePermissionRepository matrix,
                                           ModuleTestConfiguration.TestUsers users) {
            PermissionService permissions = new PermissionService(matrix, users, users);
            return new TaskPermission(facts, hierarchy, reviewers, taskUsers,
                    new ServicePermissionCriteria(permissions));
        }
    }

    private record Seed(long valid, long departedOwned, long crossOwned, long archivedOwned,
                        long head1, long head2, long lead1, long owner11, long viewer12,
                        long departed, long crossOwner, int dept1, int dept2, int dept3,
                        int team1, int team2, long notification, long founder,
                        long admin, boolean createdAdmin) {
        long base() { return founder; }
    }
}
