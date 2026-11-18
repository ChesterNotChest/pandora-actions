package com.pandora.server.tests;

import com.pandora.server.ports.CurrentActorPort;
import com.pandora.server.requests.UserDtos;
import com.pandora.server.schema.Role;
import com.pandora.server.services.BusinessException;
import com.pandora.server.services.PermissionEvaluator.UserFact;
import com.pandora.server.services.UserService;
import jakarta.persistence.EntityManager;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.http.MediaType;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.transaction.annotation.Transactional;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;

import java.nio.charset.StandardCharsets;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/**
 * 合并后的组合集成测试：真实用户/组织/任务服务、迁移与 SQL，仅身份端口使用替身。
 *
 * <p>覆盖跨模块事实链：用户事实 → 组织事实（团队服务/用户—部门服务）→ 团队成员端口 →
 * 任务权限与关联人。测试落在专用 MySQL 测试库，事务结束回滚；不做全表删除。
 */
@SpringBootTest(properties = "spring.config.import=")
@AutoConfigureMockMvc
@ActiveProfiles("test")
@Transactional
class TaskMergeCompositionMysqlTest {

    private static final String DATABASE_NAME = resolveTestDatabaseName();

    @DynamicPropertySource
    static void testDatabase(DynamicPropertyRegistry registry) {
        String host = env("DB_HOST", "127.0.0.1");
        String port = env("DB_PORT", "3306");
        String url = "jdbc:mysql://" + host + ":" + port + "/" + DATABASE_NAME
                + "?characterEncoding=UTF-8&connectionTimeZone=UTC&forceConnectionTimeZoneToSession=true"
                + "&sslMode=DISABLED&allowPublicKeyRetrieval=true";
        registry.add("spring.datasource.url", () -> url);
        registry.add("spring.datasource.username", () -> env("DB_USER", "root"));
        registry.add("spring.datasource.password", () -> env("DB_PASSWORD", ""));
    }

    private static String resolveTestDatabaseName() {
        String name = env("TEST_DB_NAME", "pandora_test");
        if (!name.contains("test")) {
            throw new IllegalStateException("测试库名必须是专用测试库，实际为：" + name);
        }
        return name;
    }

    private static String env(String key, String fallback) {
        String value = System.getenv(key);
        return value == null || value.isBlank() ? fallback : value;
    }

    @Autowired
    private MockMvc mvc;

    @Autowired
    private ObjectMapper json;

    @Autowired
    private UserService users;

    @Autowired
    private JdbcTemplate jdbc;

    @Autowired
    private EntityManager entityManager;

    @MockitoBean
    private CurrentActorPort actors;

    private String suffix;
    private long admin;
    private long departmentHead;
    private long teamLead;
    private long employee;

    @BeforeEach
    void setUp() {
        suffix = UUID.randomUUID().toString().replace("-", "").substring(0, 8);
        TestDatabaseFixtures.upsertUser(jdbc, 9_000_000L, "ci-merge-audit-admin",
                "合并审计管理员", "管理员");
        when(actors.authenticatedId(any())).thenAnswer(invocation -> {
            String authorization = invocation.getArgument(0);
            if (authorization == null || !authorization.startsWith("Bearer ")) {
                throw new BusinessException("UNAUTHENTICATED", 401, "测试身份缺失");
            }
            return Long.parseLong(authorization.substring("Bearer ".length()));
        });

        admin = createUser("admin", "合并管理员", "管理员");
        departmentHead = createUser("head", "合并部门老总", "部门老总");
        teamLead = createUser("lead", "合并团队长", "团队长");
        employee = createUser("staff", "合并员工", "员工");
    }

    @Test
    void personnelKeywordIsFilteredInMysqlBeforePagination() throws Exception {
        JsonNode first = getJson("/api/users?keyword=" + suffix + "&page=0&size=1", admin, 200)
                .path("data");
        assertThat(first.path("total").asLong()).isEqualTo(4);
        assertThat(first.path("items").size()).isEqualTo(1);
        assertThat(first.path("last").asBoolean()).isFalse();
        JsonNode last = getJson("/api/users?keyword=" + suffix + "&page=3&size=1", admin, 200)
                .path("data");
        assertThat(last.path("total").asLong()).isEqualTo(4);
        assertThat(last.path("last").asBoolean()).isTrue();
        assertThat(first.path("items").get(0).path("userId").asLong())
                .isNotEqualTo(last.path("items").get(0).path("userId").asLong());
        assertThat(getJson("/api/users?keyword=missing-" + suffix, admin, 200)
                .path("data").path("total").asLong()).isZero();
    }

    @Test
    @DisplayName("真实模块组合：组织成员保护、负责人姓名、任务关联人 hie 与审核/编辑边界")
    void realModulesComposeAcrossOrganizationAndTasks() throws Exception {
        // ── 用户、部门归属与负责人团队 ──────────────────────────────
        int deptId = postJson("/api/departments", admin,
                Map.of("deptName", "合并测试部-" + suffix, "leaderId", departmentHead), 201)
                .path("data").path("deptId").asInt();

        addDepartmentRelation(departmentHead, deptId);
        addDepartmentRelation(teamLead, deptId);
        addDepartmentRelation(employee, deptId);

        int teamId = postJson("/api/teams", admin,
                Map.of("teamName", "合并测试队-" + suffix,
                        "deptId", deptId, "leaderId", teamLead), 201)
                .path("data").path("teamId").asInt();

        JsonNode teamDetail = getJson("/api/teams/" + teamId, admin, 200);
        assertThat(teamDetail.path("data").path("leaderId").asLong()).isEqualTo(teamLead);
        assertThat(teamDetail.path("data").path("leaderName").asText()).isEqualTo("合并团队长");

        // ── 增删团队成员与移除部门归属保护 ──────────────────────────
        postJson("/api/teams/" + teamId + "/members", teamLead,
                Map.of("userId", employee), 200);
        assertThat(teamMemberRows(teamId, employee)).isEqualTo(1);

        mvc.perform(delete("/api/user-departments")
                        .header("Authorization", token(admin))
                        .param("userId", String.valueOf(employee))
                        .param("deptId", String.valueOf(deptId)))
                .andExpect(status().isBadRequest());
        assertThat(departmentRelationStatus(employee, deptId)).isEqualTo("ENABLED");

        deleteJson("/api/teams/" + teamId + "/members/" + employee, teamLead, 200);
        assertThat(teamMemberRows(teamId, employee)).isZero();
        // 移除成员关系按两端标识物理删除；目标有效关系不存在时返回 NOT_FOUND，不幂等成功。
        deleteJson("/api/teams/" + teamId + "/members/" + employee, teamLead, 404);
        assertThat(teamMemberRows(teamId, employee)).isZero();

        deleteJson("/api/user-departments?userId=" + employee + "&deptId=" + deptId,
                admin, 200);
        assertThat(departmentRelationStatus(employee, deptId)).isEqualTo("DISABLED");

        // ── 任务关联人 hie 查看与候选分页 total ─────────────────────
        long firstTask = createTask(employee, "关联任务一-" + suffix, teamLead,
                "2026-12-01T18:00:00");
        long secondTask = createTask(employee, "关联任务二-" + suffix, teamLead,
                "2026-12-02T18:00:00");

        JsonNode detail = getJson("/api/tasks/" + firstTask, teamLead, 200);
        assertThat(detail.path("data").path("creatorId").asLong()).isEqualTo(employee);
        assertThat(detail.path("data").path("assigneeIds").isArray()).isTrue();
        assertThat(detail.path("data").path("assigneeIds").get(0).asLong()).isEqualTo(teamLead);

        JsonNode firstPage = getJson(
                "/api/tasks/assigned/candidates?page=0&size=1", teamLead, 200);
        assertThat(firstPage.path("data").path("page").asInt()).isZero();
        assertThat(firstPage.path("data").path("size").asInt()).isEqualTo(1);
        assertThat(firstPage.path("data").path("total").asLong()).isEqualTo(2);
        assertThat(firstPage.path("data").path("items").size()).isEqualTo(1);
        assertThat(firstPage.path("data").path("last").asBoolean()).isFalse();

        JsonNode secondPage = getJson(
                "/api/tasks/assigned/candidates?page=1&size=1", teamLead, 200);
        assertThat(secondPage.path("data").path("total").asLong()).isEqualTo(2);
        assertThat(secondPage.path("data").path("items").size()).isEqualTo(1);
        assertThat(secondPage.path("data").path("last").asBoolean()).isTrue();

        // 失效关联被排除；关联写入不改变待审核状态。
        JsonNode cleared = putJson("/api/tasks/" + firstTask + "/assignees", employee,
                Map.of("userIds", List.of()), 200);
        assertThat(cleared.path("data").path("assigneeIds").size()).isZero();
        assertThat(cleared.path("data").path("status").asText()).isEqualTo("PENDING_REVIEW");
        assertThat(assigneeDisabled(firstTask, teamLead)).isEqualTo(1);

        JsonNode afterClear = getJson(
                "/api/tasks/assigned/candidates?page=0&size=10", teamLead, 200);
        assertThat(afterClear.path("data").path("total").asLong()).isEqualTo(1);
        assertThat(afterClear.path("data").path("items").get(0).path("id").asLong())
                .isEqualTo(secondTask);
        // Both team membership and the explicit task association were removed.
        getJson("/api/tasks/" + firstTask, teamLead, 403);

        // ── 关联人不因此获得审核资格，也不获得员工编辑 crt ──────────
        long reviewedTask = createTask(departmentHead, "待审核任务-" + suffix,
                teamLead, "2026-12-03T18:00:00");
        JsonNode reviewFailure = postJson("/api/tasks/" + reviewedTask + "/review", teamLead,
                Map.of("decision", "ACCEPT"), 403);
        assertThat(reviewFailure.path("error").path("code").asText()).isEqualTo("FORBIDDEN");

        JsonNode editFailure = putJson("/api/tasks/" + reviewedTask, teamLead,
                editBody("越权编辑"), 403);
        assertThat(editFailure.path("error").path("code").asText()).isEqualTo("FORBIDDEN");

        long staffAssignedTask = createTask(departmentHead, "员工关联任务-" + suffix,
                employee, "2026-12-04T18:00:00");
        JsonNode staffEditFailure = putJson("/api/tasks/" + staffAssignedTask, employee,
                editBody("员工越权编辑"), 403);
        assertThat(staffEditFailure.path("error").path("code").asText()).isEqualTo("FORBIDDEN");
        JsonNode staffReviewFailure = postJson("/api/tasks/" + staffAssignedTask + "/review",
                employee, Map.of("decision", "ACCEPT"), 403);
        assertThat(staffReviewFailure.path("error").path("code").asText())
                .isEqualTo("FORBIDDEN");
    }

    @Test
    @DisplayName("高职位创建者的任务仅因有效下级关联可见，详情与通用列表 SQL 同源")
    void associationMakesHigherCreatorTaskVisibleInGeneralList() throws Exception {
        int deptId = postJson("/api/departments", admin,
                Map.of("deptName", "关联范围部-"+suffix,"leaderId",departmentHead),201)
                .path("data").path("deptId").asInt();
        addDepartmentRelation(employee,deptId);
        long related = createTask(admin, "高职位关联任务-" + suffix,
                employee, "2026-12-05T18:00:00");
        long unrelated = createTask(admin, "高职位无关任务-" + suffix,
                admin, "2026-12-06T18:00:00");
        getJson("/api/tasks/" + related, departmentHead, 200);
        getJson("/api/tasks/" + unrelated, departmentHead, 403);

        JsonNode page = getJson("/api/tasks?page=0&size=100", departmentHead, 200);
        java.util.List<Long> ids = new java.util.ArrayList<>();
        page.path("data").path("items").forEach(item -> ids.add(item.path("id").asLong()));
        assertThat(ids).contains(related).doesNotContain(unrelated);
        assertThat(page.path("data").path("total").asLong()).isEqualTo(ids.size());

        putJson("/api/tasks/" + related + "/assignees", admin,
                Map.of("userIds", List.of()), 200);
        getJson("/api/tasks/" + related, departmentHead, 403);
        JsonNode after = getJson("/api/tasks?page=0&size=100", departmentHead, 200);
        java.util.List<Long> remaining = new java.util.ArrayList<>();
        after.path("data").path("items").forEach(item -> remaining.add(item.path("id").asLong()));
        assertThat(remaining).doesNotContain(related, unrelated);
        assertThat(after.path("data").path("total").asLong()).isEqualTo(remaining.size());
    }

    @Test
    @DisplayName("外部授权表失权：API 读前按当前用户重算，关系置失效并清顺序；恢复权限不自动复活")
    void apiReadReconcilesCurrentUserAfterExternalMatrixChange() throws Exception {
        long taskId = createTask(employee, "失权任务-" + suffix, employee,
                "2026-12-03T18:00:00");
        putJson("/api/tasks/assigned/personal-top", employee,
                Map.of("entries", List.of(Map.of("taskId", taskId, "displayOrder", 1))), 200);
        assertThat(assigneeDisabled(taskId, employee)).isZero();
        assertThat(displayOrderOf(taskId, employee)).isEqualTo(1);

        // 模拟部署方直接维护授权表：应用没有公开的矩阵写接口。
        jdbc.update("update role_permission set permission_entity_name = 'stp:view:task' "
                + "where role_name = 'EMPLOYEE' and operation_name = 'view' and resource_name = 'task'");
        entityManager.clear();

        JsonNode afterLoss = getJson("/api/tasks/assigned/personal-top", employee, 200);
        assertThat(afterLoss.path("data").size()).isZero();
        assertThat(assigneeDisabled(taskId, employee)).isEqualTo(1);
        assertThat(displayOrderOf(taskId, employee)).isNull();

        // 权限恢复不自动复活关系；显式重新关联才恢复，且不恢复旧展示顺序。
        jdbc.update("update role_permission set permission_entity_name = 'hie:view:task' "
                + "where role_name = 'EMPLOYEE' and operation_name = 'view' and resource_name = 'task'");
        entityManager.clear();
        JsonNode afterRestore = getJson("/api/tasks/assigned/personal-top", employee, 200);
        assertThat(afterRestore.path("data").size()).isZero();
        assertThat(assigneeDisabled(taskId, employee)).isEqualTo(1);

        putJson("/api/tasks/" + taskId + "/assignees", employee,
                Map.of("userIds", List.of(employee)), 200);
        assertThat(assigneeDisabled(taskId, employee)).isZero();
        assertThat(displayOrderOf(taskId, employee)).isNull();
    }

    @Test
    @DisplayName("团队/部门删除：同一事务停用 user_team，手动移除仍走物理删除")
    void teamAndDepartmentDeletionDisableUserTeamInSameTransaction() throws Exception {
        int deptId = postJson("/api/departments", admin,
                Map.of("deptName", "关系生命周期部-" + suffix), 201)
                .path("data").path("deptId").asInt();
        addDepartmentRelation(employee, deptId);
        int teamId = postJson("/api/teams", admin,
                Map.of("teamName", "关系生命周期队-" + suffix, "deptId", deptId), 201)
                .path("data").path("teamId").asInt();
        postJson("/api/teams/" + teamId + "/members", admin,
                Map.of("userId", employee), 200);
        assertThat(teamMemberDisabled(teamId, employee)).isZero();

        deleteJson("/api/teams/" + teamId, admin, 200);
        assertThat(teamMemberDisabled(teamId, employee)).isEqualTo(1);
        assertThat(userTeamRows(teamId)).as("级联停用保留关系行").isEqualTo(1);

        int secondDept = postJson("/api/departments", admin,
                Map.of("deptName", "关系生命周期二部-" + suffix), 201)
                .path("data").path("deptId").asInt();
        addDepartmentRelation(employee, secondDept);
        int secondTeam = postJson("/api/teams", admin,
                Map.of("teamName", "关系生命周期二队-" + suffix, "deptId", secondDept), 201)
                .path("data").path("teamId").asInt();
        postJson("/api/teams/" + secondTeam + "/members", admin,
                Map.of("userId", employee), 200);

        deleteJson("/api/departments/" + secondDept, admin, 200);
        assertThat(teamStatus(secondTeam)).isEqualTo("DISABLED");
        assertThat(teamMemberDisabled(secondTeam, employee)).isEqualTo(1);
        assertThat(userTeamRows(secondTeam)).as("部门级联同样保留关系行").isEqualTo(1);
    }

    private long createUser(String usernamePart, String realName, String position) {
        return users.create(new UserFact(9_000_000L, Role.ADMIN),
                        new UserDtos.CreateRequest("merge_" + usernamePart + "_" + suffix, realName, TestIdCards.next(), null, position, null, null))
                .userId();
    }

    private void addDepartmentRelation(long userId, int deptId) throws Exception {
        postJson("/api/user-departments", admin,
                Map.of("userId", userId, "deptId", deptId), 201);
    }

    private long createTask(long creator, String name, long assignee, String endTime)
            throws Exception {
        JsonNode response = postJson("/api/tasks", creator, Map.of(
                "name", name,
                "detail", "组合集成测试",
                "startTime", "2026-12-01T09:00:00+08:00",
                "endTime", endTime + "+08:00",
                "assigneeUserIds", List.of(assignee)), 200);
        return response.path("data").path("task").path("id").asLong();
    }

    private Map<String, Object> editBody(String name) {
        return Map.of(
                "name", name,
                "detail", "组合集成测试",
                "startTime", "2026-12-01T09:00:00+08:00",
                "endTime", "2026-12-05T18:00:00+08:00");
    }

    private JsonNode postJson(String path, long actor, Object body, int expectedStatus)
            throws Exception {
        return read(mvc.perform(post(path)
                        .header("Authorization", token(actor))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(json.writeValueAsString(body)))
                .andExpect(status().is(expectedStatus))
                .andReturn());
    }

    private JsonNode putJson(String path, long actor, Object body, int expectedStatus)
            throws Exception {
        return read(mvc.perform(put(path)
                        .header("Authorization", token(actor))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(json.writeValueAsString(body)))
                .andExpect(status().is(expectedStatus))
                .andReturn());
    }

    private JsonNode getJson(String path, long actor, int expectedStatus) throws Exception {
        return read(mvc.perform(get(path)
                        .header("Authorization", token(actor)))
                .andExpect(status().is(expectedStatus))
                .andReturn());
    }

    private JsonNode deleteJson(String path, long actor, int expectedStatus) throws Exception {
        return read(mvc.perform(delete(path)
                        .header("Authorization", token(actor)))
                .andExpect(status().is(expectedStatus))
                .andReturn());
    }

    private JsonNode read(MvcResult result) throws Exception {
        return json.readTree(result.getResponse().getContentAsString(StandardCharsets.UTF_8));
    }

    private static String token(long userId) {
        return "Bearer " + userId;
    }

    private int teamMemberRows(int teamId, long userId) {
        entityManager.flush();
        Integer rows = jdbc.queryForObject(
                "select count(*) from user_team where team_id = ? and user_id = ?",
                Integer.class, teamId, userId);
        return rows == null ? -1 : rows;
    }

    private int teamMemberDisabled(int teamId, long userId) {
        entityManager.flush();
        Integer disabled = jdbc.queryForObject(
                "select disabled from user_team where team_id = ? and user_id = ?",
                Integer.class, teamId, userId);
        return disabled == null ? -1 : disabled;
    }

    private int userTeamRows(int teamId) {
        entityManager.flush();
        Integer rows = jdbc.queryForObject(
                "select count(*) from user_team where team_id = ?", Integer.class, teamId);
        return rows == null ? -1 : rows;
    }

    private String teamStatus(int teamId) {
        entityManager.flush();
        return jdbc.queryForObject(
                "select status from team where team_id = ?", String.class, teamId);
    }

    private int assigneeDisabled(long taskId, long userId) {
        entityManager.flush();
        Integer disabled = jdbc.queryForObject(
                "select disabled from task_user where task_id = ? and user_id = ?",
                Integer.class, taskId, userId);
        return disabled == null ? -1 : disabled;
    }

    private Integer displayOrderOf(long taskId, long userId) {
        entityManager.flush();
        return jdbc.queryForObject(
                "select display_order from task_user where task_id = ? and user_id = ?",
                Integer.class, taskId, userId);
    }

    private String departmentRelationStatus(long userId, int deptId) {
        entityManager.flush();
        return jdbc.queryForObject(
                "select status from user_department where user_id = ? and dept_id = ?",
                String.class, userId, deptId);
    }
}
