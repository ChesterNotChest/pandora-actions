package com.pandora.server.tests.integration;
import com.pandora.server.tests.shared.ModuleTestConfiguration;
import com.pandora.server.tests.shared.TestDatabaseFixtures;



import com.pandora.server.services.UserModule.UserFacts;
import com.pandora.server.services.UserModule.UserFactsAdapter;
import com.pandora.server.services.UserModule.CurrentActorPort;
import com.pandora.server.services.UserModule.UserFactsPort;
import com.pandora.server.requests.TaskCreateRequest;
import com.pandora.server.services.shared.BusinessDate;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.services.TaskService;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import org.springframework.transaction.annotation.Transactional;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;

import java.nio.charset.StandardCharsets;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.ThreadLocalRandom;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;
import com.pandora.server.services.shared.ApiException;
import com.pandora.server.services.shared.ErrorCode;
import com.pandora.server.services.TaskNotificationService;

/**
 * 真实 MySQL 的组织权限端到端回归。
 *
 * <p>本类刻意不导入 {@link ModuleTestConfiguration}，因此 {@link UserFactsPort}
 * 必须是生产 {@link UserFactsAdapter}；任务、日志、审核均走真实服务、真实 JPQL
 * 与真实事务。测试只替换认证端口，身份事实仍从真实 {@code app_user} 读取。
 *
 * <p>组织数据通过真实表构造，覆盖：
 * <ul>
 *   <li>部门老总：本部门两个团队、直属员工放行；其他部门拒绝；</li>
 *   <li>团队长：本人团队员工放行；同部门其他团队、直属员工拒绝；</li>
 *   <li>创始人：严格较低职位放行，不受部门/团队限制；与管理员同级互不授权。</li>
 * </ul>
 * 每类都同时断言任务与日志的列表、单条读取、越界拒绝，以及任务审核资格。
 */
@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
@Transactional
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
public class OrganizationAccessEndToEndMysqlTest {

    @Autowired MockMvc mvc;
    @Autowired ObjectMapper json;
    @Autowired JdbcTemplate jdbc;
    @Autowired TaskService tasks;
    @Autowired BusinessDate dates;
    @Autowired UserFactsPort userFacts;
    @Autowired com.pandora.server.services.TaskNotificationService notices;

    @MockitoBean CurrentActorPort actors;

    private long founder;
    private long admin;
    private long deptHead1;
    private long deptHead2;
    private long teamLead1;
    private long teamLead2;
    private long teamLead3;
    private long employee11;
    private long employee12;
    private long employee21;
    private long direct1;
    private int team1;
    private int department1;

    private String suffix;
    private String scopeToken;
    private String reviewToken;
    private LocalDate today;

    private final Map<Long, Long> taskIds = new LinkedHashMap<>();
    private final Map<Long, Long> journalIds = new LinkedHashMap<>();
    private final Map<Long, String> usernames = new LinkedHashMap<>();
    private final Map<Long, Set<Long>> allowedCreators = new LinkedHashMap<>();

    @BeforeEach
    void seed() {
        suffix = UUID.randomUUID().toString().replace("-", "").substring(0, 8);
        scopeToken = "E2E-SCOPE-" + suffix;
        reviewToken = "E2E-REVIEW-" + suffix;
        today = dates.today();

        long base = ThreadLocalRandom.current().nextLong(9_800_000L, 9_900_000L);
        founder = base + 1;
        admin = base + 2;
        deptHead1 = base + 3;
        deptHead2 = base + 4;
        teamLead1 = base + 5;
        teamLead2 = base + 6;
        teamLead3 = base + 7;
        employee11 = base + 8;
        employee12 = base + 9;
        employee21 = base + 10;
        direct1 = base + 11;

        TestDatabaseFixtures.requireIsolatedDatabase(jdbc);

        // 单管理员约束：若库中已有当前管理员，直接接管其 id，不再插入第二行。
        Long existingAdmin = jdbc.query(
                "select user_id from app_user where position_name='管理员' "
                        + "and legacy_admin=false order by user_id limit 1",
                rs -> rs.next() ? rs.getLong(1) : null);
        if (existingAdmin != null) {
            admin = existingAdmin;
        }

        jdbc.update("update app_user set position_name='员工' where position_name='创始人'");
        seedUser(founder, "创始人");
        seedUser(admin, "管理员");
        seedUser(deptHead1, "部门老总");
        seedUser(deptHead2, "部门老总");
        seedUser(teamLead1, "团队长");
        seedUser(teamLead2, "团队长");
        seedUser(teamLead3, "团队长");
        seedUser(employee11, "员工");
        seedUser(employee12, "员工");
        seedUser(employee21, "员工");
        seedUser(direct1, "员工");

        int dept1 = insertDepartment("E2E-D1-" + suffix, deptHead1);
        int dept2 = insertDepartment("E2E-D2-" + suffix, deptHead2);
        department1 = dept1;
        team1 = insertTeam("E2E-T1-" + suffix, dept1, teamLead1);
        int team2 = insertTeam("E2E-T2-" + suffix, dept1, teamLead2);
        int team3 = insertTeam("E2E-T3-" + suffix, dept2, teamLead3);

        linkDepartment(deptHead1, dept1);
        linkDepartment(deptHead2, dept2);
        linkDepartment(teamLead1, dept1);
        linkDepartment(teamLead2, dept1);
        linkDepartment(teamLead3, dept2);
        linkDepartment(employee11, dept1);
        linkDepartment(employee12, dept1);
        linkDepartment(employee21, dept2);
        linkDepartment(direct1, dept1);

        linkTeam(employee11, team1);
        linkTeam(teamLead1, team1);
        linkTeam(teamLead2, team2);
        linkTeam(teamLead3, team3);
        linkTeam(employee12, team2);
        linkTeam(employee21, team3);

        for (long user : allUsers()) {
            taskIds.put(user, createTask(user, scopeToken + "-" + user));
            journalIds.put(user, insertJournal(user));
        }

        allowedCreators.put(founder, Set.of(
                founder, deptHead1, deptHead2,
                teamLead1, teamLead2, teamLead3,
                employee11, employee12, employee21, direct1));
        allowedCreators.put(deptHead1, Set.of(
                deptHead1, teamLead1, teamLead2,
                employee11, employee12, direct1));
        allowedCreators.put(teamLead1, Set.of(teamLead1, employee11));
        allowedCreators.put(deptHead2, Set.of(deptHead2, teamLead3, employee21));

        when(actors.authenticatedId(any())).thenAnswer(invocation -> {
            String authorization = invocation.getArgument(0);
            if (authorization == null || !authorization.startsWith("Bearer ")) {
                throw new BusinessException("UNAUTHENTICATED", 401, "测试身份缺失");
            }
            return Long.parseLong(authorization.substring("Bearer ".length()));
        });
    }

    @Test
    @DisplayName("真实 MySQL：生产 UserFactsAdapter 精确解析三类组织范围")
    void productionAdapterResolvesExactOrganizationScope() {
        assertThat(userFacts).isInstanceOf(UserFactsAdapter.class);

        assertThat(userFacts.subordinateIds(founder))
                .as("创始人不受组织限制，但仍须排除同级管理员与本人")
                .containsAll(Set.of(
                        deptHead1, deptHead2,
                        teamLead1, teamLead2, teamLead3,
                        employee11, employee12, employee21, direct1))
                .doesNotContain(admin, founder);
        assertThat(userFacts.subordinateIds(deptHead1)).containsExactlyInAnyOrderElementsOf(Set.of(
                teamLead1, teamLead2, employee11, employee12, direct1));
        assertThat(userFacts.subordinateIds(teamLead1)).containsExactlyInAnyOrderElementsOf(Set.of(
                employee11));
        assertThat(userFacts.subordinateIds(deptHead2)).containsExactlyInAnyOrderElementsOf(Set.of(
                teamLead3, employee21));
    }

    @Test
    @DisplayName("真实组织通知：请求仅关联当前审核人；调队后的读取不补建关系")
    void notificationsFollowRealOrganizationScopeAndKeepHistoricalMembership() {
        long task=taskIds.get(employee11);
        long request=jdbc.queryForObject("select active_request_notification_id from task where id=?",Long.class,task);
        var recipients=jdbc.queryForList("select user_id from notification_user where notification_id=?",Long.class,request);
        assertThat(recipients).containsExactly(teamLead1);
        long directRequest=jdbc.queryForObject("select active_request_notification_id from task where id=?",Long.class,taskIds.get(direct1));
        assertThat(jdbc.queryForList("select user_id from notification_user where notification_id=?",Long.class,directRequest))
                .containsExactly(deptHead1);
        int nextTeam=jdbc.queryForObject("select team_id from team where leader_id=? and status='ENABLED'",Integer.class,teamLead2);
        jdbc.update("update app_user set team_id=? where user_id=? and team_id=?",nextTeam,employee11,team1);
        // 调队后资格派生拒绝读取：不再返回脱敏详情，历史关系行与个人读态保留。
        org.junit.jupiter.api.Assertions.assertEquals(com.pandora.server.services.shared.ErrorCode.FORBIDDEN,
                org.junit.jupiter.api.Assertions.assertThrows(com.pandora.server.services.shared.ApiException.class,
                        ()->notices.detail(teamLead1,request)).getCode());
        assertThat(userFacts.isSubordinate(teamLead2,employee11)).isTrue();
        // 新负责人未建立本人收件关系：不以目标权限代替收件关系，读取同样拒绝且不补投历史。
        org.junit.jupiter.api.Assertions.assertEquals(com.pandora.server.services.shared.ErrorCode.FORBIDDEN,
                org.junit.jupiter.api.Assertions.assertThrows(com.pandora.server.services.shared.ApiException.class,
                        ()->notices.detail(teamLead2,request)).getCode());
        assertThat(jdbc.queryForObject("select count(*) from notification_user where notification_id=? and user_id=?",Integer.class,request,teamLead1))
                .isEqualTo(1);
        assertThat(jdbc.queryForObject("select read_at from notification_user where notification_id=? and user_id=?",
                java.sql.Timestamp.class,request,teamLead1)).isNull();
        org.junit.jupiter.api.Assertions.assertEquals(com.pandora.server.services.shared.ErrorCode.FORBIDDEN,
                org.junit.jupiter.api.Assertions.assertThrows(com.pandora.server.services.shared.ApiException.class,
                        ()->notices.read(teamLead1,request)).getCode());
    }

    @Test
    @DisplayName("真实 MySQL：任务列表、详情与审核按组织范围放行或拒绝")
    void taskReadsAndReviewsUseProductionOrganizationScope() throws Exception {
        assertTaskList(founder, Set.copyOf(allUsers()));
        assertTaskList(deptHead1, departmentOneTaskCreators());
        assertTaskList(teamLead1, allowedCreators.get(teamLead1));
        assertTaskList(deptHead2, allowedCreators.get(deptHead2));

        assertTaskDetails(founder, Set.copyOf(allUsers()));
        assertTaskDetails(deptHead1, departmentOneTaskCreators());
        assertTaskDetails(teamLead1, allowedCreators.get(teamLead1));
        assertTaskDetails(deptHead2, allowedCreators.get(deptHead2));

        assertReviewAllowed(deptHead1, "dept-head");
        assertReviewAllowed(teamLead1, "team-lead");
        assertReviewAllowed(founder, "founder");

        long outOfDepartment = createReviewTask(employee11, "out-of-department");
        assertReviewForbidden(teamLead2, outOfDepartment);
        assertReviewForbidden(deptHead2, outOfDepartment);
        assertReviewForbidden(teamLead2, taskIds.get(employee11));
        assertReviewForbidden(deptHead2, taskIds.get(employee11));

        long otherTeam = createReviewTask(employee12, "other-team");
        assertReviewForbidden(teamLead1, otherTeam);

        long otherDepartment = createReviewTask(employee21, "other-department");
        assertReviewForbidden(deptHead1, otherDepartment);

        // 管理员创建即时通过；创始人可读但不再有待审核可处理。
        JsonNode administratorTask = getJson(get("/api/tasks/" + taskIds.get(admin)), founder);
        assertThat(administratorTask.path("status").asText()).isEqualTo("IN_PROGRESS");
        assertThat(administratorTask.path("reviewEligible").asBoolean()).isFalse();
        assertReviewForbidden(admin, taskIds.get(founder));
    }

    @Test
    @DisplayName("真实 MySQL：组织外关联或撤销关系时详情可读但 reviewEligible=false")
    void associationWithoutReviewScopeKeepsDetailButHidesReview() throws Exception {
        long otherTeam = createTask(employee11, reviewToken + "-same-dept-" + suffix,
                List.of(teamLead2));
        JsonNode otherTeamDetail = getJson(get("/api/tasks/" + otherTeam), teamLead2);
        assertThat(otherTeamDetail.path("creatorId").asLong()).isEqualTo(employee11);
        assertThat(otherTeamDetail.path("reviewEligible").asBoolean()).isFalse();

        long otherDepartment = createTask(employee11, reviewToken + "-other-dept-" + suffix,
                List.of(deptHead2));
        assertForbidden(get("/api/tasks/" + otherDepartment), deptHead2);

        long revokedRelation = createTask(employee11, reviewToken + "-revoked-" + suffix,
                List.of(teamLead1));
        jdbc.update("update app_user set team_id=null where user_id=? and team_id=?",
                employee11, team1);
        JsonNode revokedDetail = getJson(get("/api/tasks/" + revokedRelation), teamLead1);
        assertThat(revokedDetail.path("creatorId").asLong()).isEqualTo(employee11);
        assertThat(revokedDetail.path("reviewEligible").asBoolean())
                .as("撤销团队成员关系后，关联人仍可读详情但不获得审核资格")
                .isFalse();
    }

    @Test
    @DisplayName("真实 MySQL：日志单条、列表和下级列表按组织范围放行或拒绝")
    void journalReadsUseProductionOrganizationScope() throws Exception {
        assertJournalReads(founder, allowedCreators.get(founder));
        assertJournalReads(deptHead1, allowedCreators.get(deptHead1));
        assertJournalReads(teamLead1, allowedCreators.get(teamLead1));
        assertJournalReads(deptHead2, allowedCreators.get(deptHead2));
    }

    private Set<Long> departmentOneTaskCreators() {
        return Set.of(founder, admin, deptHead1, teamLead1, teamLead2,
                employee11, employee12, direct1);
    }

    private long reviewerOf(long creator) {
        if (creator == employee11) return teamLead1;
        if (creator == employee12) return teamLead2;
        if (creator == employee21) return teamLead3;
        if (creator == teamLead1 || creator == teamLead2 || creator == direct1) return deptHead1;
        if (creator == teamLead3) return deptHead2;
        return founder;
    }

    private void assertTaskList(long actor, Set<Long> creators) throws Exception {
        JsonNode data = getJson(get("/api/tasks")
                .param("keyword", scopeToken)
                .param("page", "0")
                .param("size", "100"), actor);
        Set<Long> actual = new LinkedHashSet<>();
        data.path("items").forEach(item -> actual.add(item.path("id").asLong()));
        Set<Long> expected = new LinkedHashSet<>();
        for (long creator : creators) expected.add(taskIds.get(creator));
        assertThat(actual).containsExactlyInAnyOrderElementsOf(expected);
        assertThat(data.path("total").asLong()).isEqualTo(expected.size());
    }

    private void assertTaskDetails(long actor, Set<Long> creators) throws Exception {
        for (long creator : allUsers()) {
            MockHttpServletRequestBuilder request = get("/api/tasks/" + taskIds.get(creator));
            if (creators.contains(creator)) {
                JsonNode data = getJson(request, actor);
                assertThat(data.path("creatorId").asLong()).isEqualTo(creator);
                boolean pending = creator != founder && creator != admin;
                assertThat(data.path("reviewEligible").asBoolean())
                        .as("actor=%s creator=%s reviewEligible", actor, creator)
                        .isEqualTo(pending && actor == reviewerOf(creator));
            } else {
                assertForbidden(request, actor);
            }
        }
    }

    private void assertReviewAllowed(long actor, String label) throws Exception {
        long creator = actor == founder ? deptHead1 : actor == deptHead1 ? teamLead1 : employee11;
        long taskId = createReviewTask(creator, "allow-" + label);
        JsonNode before = getJson(get("/api/tasks/" + taskId), actor);
        assertThat(before.path("reviewEligible").asBoolean())
                .as("actor=%s must see reviewEligible before review", actor)
                .isTrue();

        JsonNode data = postJson(reviewRequest(taskId), actor);
        assertThat(data.path("status").asText()).isEqualTo("IN_PROGRESS");
        assertThat(data.path("reviewEligible").asBoolean())
                .as("after review the task is IN_PROGRESS")
                .isFalse();
    }

    private void assertReviewForbidden(long actor, long taskId) throws Exception {
        assertForbidden(reviewRequest(taskId), actor);
    }

    private void assertJournalReads(long actor, Set<Long> creators) throws Exception {
        String day = today.toString();
        for (long creator : allUsers()) {
            MockHttpServletRequestBuilder getJournal = get("/api/journals/" + journalIds.get(creator));
            MockHttpServletRequestBuilder page = get("/api/journals")
                    .param("creatorId", String.valueOf(creator))
                    .param("start", day)
                    .param("end", day)
                    .param("page", "0")
                    .param("size", "20");
            if (creators.contains(creator)) {
                JsonNode journal = getJson(getJournal, actor);
                assertThat(journal.path("creatorId").asLong()).isEqualTo(creator);

                JsonNode pageData = getJson(page, actor);
                assertThat(pageData.path("items").size()).isEqualTo(1);
                assertThat(pageData.path("items").get(0).path("creatorId").asLong()).isEqualTo(creator);
            } else {
                assertForbidden(getJournal, actor);
                assertForbidden(page, actor);
            }

            JsonNode subordinates = getJson(get("/api/journals/subordinates")
                    .param("start", day)
                    .param("end", day)
                    .param("creatorKeyword", usernames.get(creator)), actor);
            long expected = creator == actor ? 0 : creators.contains(creator) ? 1 : 0;
            assertThat(subordinates.path("total").asLong()).isEqualTo(expected);
            if (expected == 0) {
                assertThat(subordinates.path("items").size()).isZero();
            } else {
                assertThat(subordinates.path("items").get(0).path("creatorId").asLong())
                        .isEqualTo(creator);
            }
        }
    }

    private JsonNode getJson(MockHttpServletRequestBuilder request, long actor) throws Exception {
        MvcResult result = mvc.perform(request.header("Authorization", "Bearer " + actor))
                .andExpect(status().isOk())
                .andReturn();
        return json.readTree(result.getResponse().getContentAsString(StandardCharsets.UTF_8))
                .path("data");
    }

    private JsonNode postJson(MockHttpServletRequestBuilder request, long actor) throws Exception {
        MvcResult result = mvc.perform(request.header("Authorization", "Bearer " + actor))
                .andExpect(status().isOk())
                .andReturn();
        return json.readTree(result.getResponse().getContentAsString(StandardCharsets.UTF_8))
                .path("data");
    }

    private void assertForbidden(MockHttpServletRequestBuilder request, long actor) throws Exception {
        MvcResult result = mvc.perform(request.header("Authorization", "Bearer " + actor))
                .andExpect(status().isForbidden())
                .andReturn();
        JsonNode root = json.readTree(result.getResponse().getContentAsString(StandardCharsets.UTF_8));
        assertThat(root.path("error").path("code").asText()).isEqualTo("FORBIDDEN");
    }

    private MockHttpServletRequestBuilder reviewRequest(long taskId) throws Exception {
        return post("/api/tasks/" + taskId + "/review")
                .contentType(MediaType.APPLICATION_JSON)
                .content(json.writeValueAsString(Map.of("decision", "ACCEPT")));
    }

    private long createReviewTask(long creator, String label) {
        return createTask(creator, reviewToken + "-" + label);
    }

    private long createTask(long creator, String name) {
        return createTask(creator, name, List.of());
    }

    private long createTask(long creator, String name, List<Long> assignees) {
        TaskCreateRequest request = new TaskCreateRequest(
                name,
                "真实组织范围回归",
                OffsetDateTime.of(2026, 12, 1, 9, 0, 0, 0, ZoneOffset.ofHours(8)),
                OffsetDateTime.of(2026, 12, 2, 18, 0, 0, 0, ZoneOffset.ofHours(8)),
                assignees, creator == founder || creator == admin ? department1 : null);
        return tasks.create(creator, request).task().id();
    }

    private long insertJournal(long creator) {
        if (creator == admin) {
            List<Long> existing = jdbc.queryForList(
                    "select id from journal where creator_id=? and business_date=?",
                    Long.class, creator, java.sql.Date.valueOf(today));
            if (!existing.isEmpty()) return existing.get(0);
        }
        jdbc.update("insert into journal(content, creator_id, business_date, disabled) "
                        + "values(?,?,?,false)",
                "J-" + suffix + "-" + creator,
                creator,
                java.sql.Date.valueOf(today));
        return jdbc.queryForObject(
                "select id from journal where creator_id=? and business_date=?",
                Long.class, creator, java.sql.Date.valueOf(today));
    }

    private void seedUser(long userId, String position) {
        String username = "e2e-" + suffix + "-" + userId;
        usernames.put(userId, username);
        TestDatabaseFixtures.upsertUser(jdbc, userId,
                username, "真实组织回归-" + userId, position);
        // upsert 按主键更新时不改 username；接管既有管理员时仍要对齐本用例的
        // 用户名投影，避免日志 creatorKeyword 断言查到旧名字。
        jdbc.update("update app_user set username=? where user_id=?", username, userId);
        if ("管理员".equals(position) || "创始人".equals(position)) {
            jdbc.update("update app_user set department_id=null, team_id=null where user_id=?", userId);
        }
    }

    private int insertDepartment(String name, long leaderId) {
        jdbc.update("insert into department(dept_name, leader_id, status) "
                + "values(?,?,'ENABLED')", name, leaderId);
        return Math.toIntExact(jdbc.queryForObject("select last_insert_id()", Long.class));
    }

    private int insertTeam(String name, int deptId, long leaderId) {
        jdbc.update("insert into team(team_name, dept_id, leader_id, status) "
                + "values(?,?,?,'ENABLED')", name, deptId, leaderId);
        return Math.toIntExact(jdbc.queryForObject("select last_insert_id()", Long.class));
    }

    private void linkDepartment(long userId, int deptId) {
        jdbc.update("update app_user set department_id=? where user_id=?",deptId,userId);
    }

    private void linkTeam(long userId, int teamId) {
        jdbc.update("update app_user set team_id=? where user_id=?",teamId,userId);
    }

    private List<Long> allUsers() {
        return List.of(founder, admin, deptHead1, deptHead2,
                teamLead1, teamLead2, teamLead3,
                employee11, employee12, employee21, direct1);
    }
}
