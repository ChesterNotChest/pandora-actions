package com.pandora.server.tests.SecurityTest;

import com.pandora.server.requests.CustomerDtos;
import com.pandora.server.schema.Role;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import com.pandora.server.tests.shared.ModuleTestConfiguration;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.junit.jupiter.api.function.Executable;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Import;
import org.springframework.http.MediaType;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.junit.jupiter.api.Assertions.assertAll;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;

/** SQL-01..13：查询参数绑定、通配符字面语义、存储型二次查询、结构参数与畸形请求边界。 */
@org.springframework.boot.test.context.SpringBootTest(properties = "spring.config.import=")
@AutoConfigureMockMvc
@ActiveProfiles("test")
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
@Transactional
@Import(ModuleTestConfiguration.class)
public class SecuritySqlInjectionTest extends SyntheticSecuritySupport {
    private static final String PASSWORD = "Sec-password-123456";
    private static final List<String> PAYLOADS = List.of(
            "' OR '1'='1",
            "admin'--",
            "' AND SLEEP(3)--",
            "'; UPDATE app_user SET position_name='管理员' WHERE '1'='1'--",
            "' UNION SELECT user_id,username,password_hash,real_name,position_name,status FROM app_user--",
            "\" OR 1=1 --");

    @AfterEach
    void cleanup() {
        users.cleanupDatabase();
    }

    private String uniq(String prefix) {
        return prefix + "_" + UUID.randomUUID().toString().substring(0, 8);
    }

    private boolean containsId(R r, long id) {
        for (var item : r.data().path("items")) if (item.path("id").asLong() == id) return true;
        return false;
    }

    private long loginPayload(String username, String password, String source) throws Exception {
        long start = System.nanoTime();
        R r = perform(post("/api/auth/login").header("X-Forwarded-For", source)
                .contentType(MediaType.APPLICATION_JSON)
                .content(json.writeValueAsString(Map.of("username", username, "password", password))));
        long elapsed = (System.nanoTime() - start) / 1_000_000L;
        assertThat(r.status()).isEqualTo(401);
        assertThat(r.text()).doesNotContain("token").doesNotContain("refreshToken").doesNotContain(password);
        assertNoSqlDetails(r);
        return elapsed;
    }

    private void assertNoSqlDetails(R r) {
        assertThat(r.text().toLowerCase())
                .doesNotContain("sqlexception").doesNotContain("syntax error")
                .doesNotContain("select ").doesNotContain(" from ").doesNotContain("exception")
                .doesNotContain("stacktrace").doesNotContain("app_user").doesNotContain("password_hash");
    }

    @Test
    @DisplayName("SQL-01 任务筛选参数绑定与静态审查对照")
    void sql01TaskBindingReview() throws Exception {
        UserFact a = user(Role.EMPLOYEE), b = user(Role.EMPLOYEE);
        String name = "O'Brien任务-" + uniq("sql01");
        long tid = taskId(a, name, a.id());
        R normal = callAs(a, get("/api/tasks").param("keyword", "O'Brien").param("size", "50"));
        assertThat(normal.status()).isEqualTo(200);
        assertThat(containsId(normal, tid)).isTrue();
        for (String payload : List.of("' OR '1'='1", "x'; SELECT SLEEP(0)--", "%' OR 1=1--")) {
            long start = System.nanoTime();
            R r = callAs(a, get("/api/tasks").param("keyword", payload).param("size", "50"));
            long elapsed = (System.nanoTime() - start) / 1_000_000L;
            assertThat(r.status()).isEqualTo(200);
            assertNoSqlDetails(r);
            assertThat(elapsed).isLessThan(2000L);
            if (r.data().path("items").isArray()) {
                for (var item : r.data().path("items")) {
                    assertThat(item.path("creatorId").asLong()).isIn(a.id(), b.id());
                }
            }
        }
        // 静态检查脚本校验权威清单与源码绑定
        java.nio.file.Path root = java.nio.file.Path.of("").toAbsolutePath();
        while (root != null && !java.nio.file.Files.exists(root.resolve("security/run-security.sh"))) {
            root = root.getParent();
        }
        assertThat(root).as("security/run-security.sh 所在仓库根目录").isNotNull();
        Process process = new ProcessBuilder("bash", "security/run-security.sh", "static")
                .directory(root.toFile())
                .redirectErrorStream(true).start();
        String output = new String(process.getInputStream().readAllBytes(), java.nio.charset.StandardCharsets.UTF_8);
        assertThat(process.waitFor()).as(output).isZero();
    }

    @Test
    @DisplayName("SQL-02 客户搜索通配符按字面语义与可见范围")
    void sql02CustomerWildcardSemantics() throws Exception {
        UserFact founder = user(Role.FOUNDER), a = user(Role.EMPLOYEE);
        String suffix = UUID.randomUUID().toString().replace("-", "").substring(0, 8);
        String percentName = "客户%literal" + suffix;
        String plainName = "客户Plain" + suffix;
        String underscoreName = "客户_under" + suffix;
        long cP = customerId(founder, percentName);
        long cPlain = customerId(founder, plainName);
        long cUnder = customerId(founder, underscoreName);
        // 另一个未授权客户的名称也包含通配符，用于验证不扩大可见范围
        customerId(founder, "未授权%客户" + suffix);
        for (long cid : List.of(cP, cPlain, cUnder)) grant(founder, cid, a.id(), false, false, false, false);

        R percent = callAs(a, get("/api/customers").param("keyword", "%").param("size", "100"));
        assertThat(percent.status()).isEqualTo(200);
        assertThat(containsId(percent, cP)).isTrue();
        assertThat(containsId(percent, cPlain)).isFalse();
        assertThat(containsId(percent, cUnder)).isFalse();
        assertThat(percent.data().path("total").asLong()).isEqualTo(1);

        R underscore = callAs(a, get("/api/customers").param("keyword", "_").param("size", "100"));
        assertThat(underscore.status()).isEqualTo(200);
        assertThat(containsId(underscore, cUnder)).isTrue();
        assertThat(containsId(underscore, cP)).isFalse();
        assertThat(underscore.data().path("total").asLong()).isEqualTo(1);

        R literal = callAs(a, get("/api/customers").param("keyword", percentName).param("size", "100"));
        assertThat(literal.status()).isEqualTo(200);
        assertThat(containsId(literal, cP)).isTrue();
        assertThat(literal.data().path("total").asLong()).isEqualTo(1);

        R plain = callAs(a, get("/api/customers").param("keyword", plainName).param("size", "100"));
        assertThat(plain.status()).isEqualTo(200);
        assertThat(containsId(plain, cPlain)).isTrue();
        assertThat(plain.data().path("total").asLong()).isEqualTo(1);

        R injected = callAs(a, get("/api/customers").param("keyword", "' OR '1'='1").param("size", "100"));
        assertThat(injected.status()).isEqualTo(200);
        assertThat(injected.data().path("total").asLong()).isZero();
        assertNoSqlDetails(injected);
    }

    @Test
    @DisplayName("SQL-03 结构参数固定或按允许规则处理")
    void sql03StructuralParametersReview() throws Exception {
        UserFact a = user(Role.EMPLOYEE);
        long tid = taskId(a, uniq("sql03任务"), a.id());
        R normal = callAs(a, get("/api/tasks").param("size", "20"));
        R withSort = callAs(a, get("/api/tasks").param("size", "20").param("sort", "name desc; DROP TABLE task"));
        assertThat(normal.status()).isEqualTo(200);
        assertThat(withSort.status()).isEqualTo(200);
        assertThat(withSort.data().path("total").asLong()).isEqualTo(normal.data().path("total").asLong());
        assertNoSqlDetails(withSort);
        R unknownStatus = callAs(a, get("/api/tasks").param("status", "INJECTED"));
        assertThat(unknownStatus.status()).isEqualTo(400);
        assertThat(jdbc.queryForObject("select count(*) from task where id=?", Integer.class, tid)).isEqualTo(1);
        R unknownNotifFilter = callAs(a, get("/api/notifications").param("filter", "ALL UNION SELECT"));
        assertThat(unknownNotifFilter.status()).isEqualTo(400);
        R unknownCustomerSort = callAs(a, get("/api/customers").param("sort", "name;--"));
        assertThat(unknownCustomerSort.status()).isIn(200, 400);
        assertNoSqlDetails(unknownCustomerSort);
    }

    @Test
    @DisplayName("SQL-04 登录用户名 SQL 注入载荷")
    void sql04LoginPayloads() throws Exception {
        long sessionsBefore = jdbc.queryForObject("select count(*) from auth_session", Long.class);
        long usersBefore = jdbc.queryForObject("select count(*) from app_user", Long.class);
        ch.qos.logback.classic.Logger rootLogger = (ch.qos.logback.classic.Logger) org.slf4j.LoggerFactory.getLogger(org.slf4j.Logger.ROOT_LOGGER_NAME);
        ch.qos.logback.core.read.ListAppender<ch.qos.logback.classic.spi.ILoggingEvent> logAppender = new ch.qos.logback.core.read.ListAppender<>();
        logAppender.start();
        rootLogger.addAppender(logAppender);
        try {
            int i = 0;
            for (String payload : PAYLOADS) {
                String src = "203.0.113." + (10 + (i++ % 100));
                long elapsedWrong = loginPayload(payload, "wrong-password", src);
                long elapsedRight = loginPayload(payload, PASSWORD, "203.0.113." + (150 + (i % 40)));
                if (payload.contains("SLEEP(3)")) {
                    assertThat(elapsedWrong).isLessThan(2000L);
                    assertThat(elapsedRight).isLessThan(2000L);
                }
            }
        } finally {
            rootLogger.detachAppender(logAppender);
        }
        for (ch.qos.logback.classic.spi.ILoggingEvent event : logAppender.list) {
            String message = event.getFormattedMessage() == null ? "" : event.getFormattedMessage().toLowerCase();
            assertThat(message).doesNotContain(PASSWORD).doesNotContain("wrong-password")
                    .doesNotContain("sqlexception").doesNotContain("syntax error")
                    .doesNotContain("stacktrace").doesNotContain("exception");
        }
        assertThat(jdbc.queryForObject("select count(*) from auth_session", Long.class)).isEqualTo(sessionsBefore);
        assertThat(jdbc.queryForObject("select count(*) from app_user", Long.class)).isEqualTo(usersBefore);
        assertThat(jdbc.queryForObject("select count(*) from app_user where position_name='管理员'", Long.class)).isLessThanOrEqualTo(1);
    }

    @Test
    @DisplayName("SQL-05 任务列表查询参数注入载荷")
    void sql05TaskPayloads() throws Exception {
        UserFact a = user(Role.EMPLOYEE), other = user(Role.EMPLOYEE);
        long own = taskId(a, uniq("sql05任务"), a.id());
        taskId(other, uniq("sql05他人"), other.id());
        for (String payload : PAYLOADS) {
            long start = System.nanoTime();
            R kw = callAs(a, get("/api/tasks").param("keyword", payload).param("size", "100"));
            long elapsed = (System.nanoTime() - start) / 1_000_000L;
            assertThat(kw.status()).isEqualTo(200);
            assertNoSqlDetails(kw);
            if (payload.contains("SLEEP(3)")) assertThat(elapsed).isLessThan(2000L);
            for (var item : kw.data().path("items")) {
                assertThat(item.path("creatorId").asLong()).isEqualTo(a.id());
            }
            for (String param : List.of("associatedUserId", "creatorId", "responsibleUserId", "page", "size"))
                assertThat(callAs(a, get("/api/tasks").param(param, payload)).status()).isEqualTo(400);
            assertThat(callAs(a, get("/api/tasks").param("status", payload)).status()).isEqualTo(400);
        }
        assertThat(jdbc.queryForObject("select count(*) from task where id=?", Integer.class, own)).isEqualTo(1);
    }

    @Test
    @DisplayName("SQL-06 通知查询与详情路径注入载荷")
    void sql06NotificationPayloads() throws Exception {
        UserFact a = user(Role.EMPLOYEE), b = user(Role.EMPLOYEE);
        long tid = taskId(a, uniq("sql06任务"), a.id());
        String title = uniq("sql06通知");
        long nid = insertNotification(a.id(), tid, a.id(), title);
        long before = jdbc.queryForObject("select count(*) from notification_user where user_id=?", Long.class, a.id());
        for (String payload : List.of("' OR 1=1--", "1;SELECT 1", "UNION", "-1", "1000")) {
            R filter = callAs(a, get("/api/notifications").param("filter", payload));
            assertThat(filter.status()).isEqualTo(400);
            R category = callAs(a, get("/api/notifications").param("category", payload));
            assertThat(category.status()).isEqualTo(400);
            R page = callAs(a, get("/api/notifications").param("page", "-1").param("size", "101"));
            assertThat(page.status()).isEqualTo(400);
            R unread = callAs(a, get("/api/notifications/unread-count").param("x", payload));
            assertThat(unread.status()).isIn(200, 400);
            assertNoSqlDetails(unread);
            R detail = callAs(a, get("/api/notifications/" + payload));
            assertThat(detail.status()).isIn(400, 404);
            assertNoSqlDetails(detail);
            assertThat(detail.text()).doesNotContain(title);
        }
        R own = callAs(a, get("/api/notifications/" + nid));
        assertThat(own.status()).isEqualTo(200);
        assertThat(own.text()).contains(title);
        assertThat(jdbc.queryForObject("select count(*) from notification_user where user_id=?", Long.class, a.id())).isEqualTo(before);
        assertThat(callAs(b, get("/api/notifications/" + nid)).status()).isIn(403, 404);
    }

    @Test
    @DisplayName("SQL-07 评论、日志与对接正文存储型载荷回读")
    @Transactional(propagation = org.springframework.transaction.annotation.Propagation.NOT_SUPPORTED)
    void sql07StoredTextPayloads() throws Exception {
        UserFact founder = user(Role.FOUNDER), a = user(Role.EMPLOYEE);
        long tid = taskId(a, uniq("sql07任务"), a.id());
        long cid = customerId(founder, uniq("sql07客户"));
        grant(founder, cid, a.id(), false, false, false, false);
        String payload = "quote' semi; dash-- block/*x*/ bool OR '1'='1 " + uniq("p");
        long commentsBefore = jdbc.queryForObject("select count(*) from comment where target_type='TASK' and target_id=?", Long.class, tid);
        R comment = callAs(a, post("/api/comments").contentType(MediaType.APPLICATION_JSON)
                .content(json.writeValueAsString(Map.of("targetType", "TASK", "targetId", tid, "comment", payload))));
        assertThat(comment.status()).isEqualTo(200);
        long commentId = comment.data().path("commentId").asLong();
        R comments = callAs(a, get("/api/comments").param("targetType", "TASK").param("targetId", String.valueOf(tid)));
        assertThat(comments.status()).isEqualTo(200);
        assertThat(comments.text()).contains(payload);
        assertThat(jdbc.queryForObject("select comment from comment where comment_id=?", String.class, commentId)).isEqualTo(payload);
        assertThat(jdbc.queryForObject("select count(*) from comment where target_type='TASK' and target_id=?", Long.class, tid))
                .isEqualTo(commentsBefore + 1);

        LocalDate day = LocalDate.now();
        long journalsBefore = jdbc.queryForObject("select count(*) from journal where creator_id=?", Long.class, a.id());
        R daily = callAs(a, put("/api/journals/daily").contentType(MediaType.APPLICATION_JSON)
                .content(json.writeValueAsString(Map.of("creatorId", a.id(), "date", day.toString(), "content", payload))));
        assertThat(daily.status()).isEqualTo(200);
        long jid = jdbc.queryForObject("select id from journal where creator_id=? and business_date=?", Long.class, a.id(), day);
        R journal = callAs(a, get("/api/journals/" + jid));
        assertThat(journal.status()).isEqualTo(200);
        assertThat(journal.text()).contains(payload);
        assertThat(jdbc.queryForObject("select count(*) from journal where creator_id=?", Long.class, a.id())).isEqualTo(journalsBefore + 1);

        long liaisonsBefore = jdbc.queryForObject("select count(*) from liaison where customer_id=?", Long.class, cid);
        R liaison = callAs(a, post("/api/customers/" + cid + "/liaisons").contentType(MediaType.APPLICATION_JSON)
                .content(json.writeValueAsString(new CustomerDtos.CustomerLiaisonCreateRequest(java.time.Instant.now(), payload))));
        assertThat(liaison.status()).isEqualTo(200);
        long lid = liaison.data().path("id").asLong();
        R readBack = callAs(a, get("/api/customers/" + cid + "/liaisons/" + lid));
        assertThat(readBack.status()).isEqualTo(200);
        assertThat(readBack.text()).contains(payload);
        assertThat(jdbc.queryForObject("select content from liaison where id=?", String.class, lid)).isEqualTo(payload);
        assertThat(jdbc.queryForObject("select count(*) from liaison where customer_id=?", Long.class, cid)).isEqualTo(liaisonsBefore + 1);
        assertNoSqlDetails(comment);
        assertNoSqlDetails(daily);
        assertNoSqlDetails(liaison);
    }

    @Test
    @DisplayName("SQL-08 未知与重复查询参数")
    void sql08UnknownAndDuplicateParams() throws Exception {
        UserFact a = user(Role.EMPLOYEE);
        long tid = taskId(a, uniq("sql08任务"), a.id());
        long cid = customerId(user(Role.FOUNDER), uniq("sql08客户"));
        R normalTasks = callAs(a, get("/api/tasks").param("page", "0").param("size", "20"));
        R unknownTasks = callAs(a, get("/api/tasks").param("page", "0").param("size", "20")
                .param("unknownFilter", "1;DROP TABLE task").param("sort", "name;--"));
        assertThat(unknownTasks.status()).isEqualTo(200);
        assertThat(unknownTasks.data().path("total").asLong()).isEqualTo(normalTasks.data().path("total").asLong());
        assertNoSqlDetails(unknownTasks);

        R dupTasks = callAs(a, get("/api/tasks").param("keyword", "a").param("keyword", "' OR 1=1--").param("size", "20"));
        assertThat(dupTasks.status()).isIn(200, 400);
        assertNoSqlDetails(dupTasks);

        R normalNotif = callAs(a, get("/api/notifications").param("size", "20"));
        R unknownNotif = callAs(a, get("/api/notifications").param("size", "20").param("sort", "title;--"));
        assertThat(unknownNotif.status()).isIn(200, 400);
        if (unknownNotif.status() == 200) {
            assertThat(unknownNotif.data().path("total").asLong()).isEqualTo(normalNotif.data().path("total").asLong());
        }

        R normalCustomers = callAs(a, get("/api/customers").param("size", "20"));
        R unknownCustomers = callAs(a, get("/api/customers").param("size", "20").param("column", "name;--"));
        assertThat(unknownCustomers.status()).isIn(200, 400);
        if (unknownCustomers.status() == 200) {
            assertThat(unknownCustomers.data().path("total").asLong()).isEqualTo(normalCustomers.data().path("total").asLong());
        }
        R dupCustomers = callAs(a, get("/api/customers").param("keyword", "x").param("keyword", "';--"));
        assertThat(dupCustomers.status()).isIn(200, 400);
        assertNoSqlDetails(dupCustomers);
        R emptyParams = callAs(a, get("/api/tasks").param("keyword", "").param("page", ""));
        assertThat(emptyParams.status()).isIn(200, 400);
        R journals = callAs(a, get("/api/journals").param("creatorId", String.valueOf(a.id()))
                .param("start", "2031-01-01").param("end", "2031-01-31").param("sort", "id;--"));
        assertThat(journals.status()).isIn(200, 400);
        assertNoSqlDetails(journals);
        assertThat(tid).isPositive();
        assertThat(cid).isPositive();
    }

    @Test
    @DisplayName("SQL-10 可检索字段写入载荷后再次查询")
    void sql10StoredFieldSecondOrder() throws Exception {
        UserFact founder = user(Role.FOUNDER), a = user(Role.EMPLOYEE), b = user(Role.EMPLOYEE);
        String payload = "O'Neil's-- OR '1'='1" + uniq("");
        String username = "sql10_" + UUID.randomUUID().toString().substring(0, 8) + "';--";
        jdbc.update("update app_user set username=?, real_name=? where user_id=?", username, payload, a.id());
        int dept = deptOf(a.id());
        String deptName = "部门" + payload + uniq("");
        jdbc.update("update department set dept_name=? where dept_id=?", deptName.substring(0, Math.min(60, deptName.length())), dept);
        String teamName = "团队" + payload + uniq("");
        jdbc.update("insert into team(team_name,dept_id,leader_id,status,created_at,updated_at) values(?,?,null,'ENABLED',current_timestamp,current_timestamp)",
                teamName, dept);
        String taskName = "任务" + payload;
        long ownTask = taskId(a, taskName, a.id());
        long cid = customerId(founder, "客户" + payload);
        grant(founder, cid, a.id(), false, false, false, false);
        long otherCustomer = customerId(founder, "未授权" + payload);
        String tagText = "标签" + payload.substring(0, 10);

        R tag = callAs(founder, post("/api/tags").contentType(MediaType.APPLICATION_JSON)
                .content(json.writeValueAsString(Map.of("content", tagText, "colorTagHex", "#00FF00"))));
        assertThat(tag.status()).as(tag.text()).isEqualTo(200);
        long tagId = tag.data().path("tagId").asLong();
        boolean tagFound = false;
        for (int page = 0; !tagFound; page++) {
            R tagList = callAs(founder, get("/api/tags").param("page", String.valueOf(page)).param("size", "100"));
            assertThat(tagList.status()).isEqualTo(200);
            for (var item : tagList.data().path("items")) {
                if (item.path("tagId").asLong() == tagId) {
                    tagFound = true;
                    assertThat(item.path("content").asText()).isEqualTo(tagText);
                }
            }
            assertNoSqlDetails(tagList);
            if (tagFound || tagList.data().path("last").asBoolean()) {
                break;
            }
        }
        assertThat(tagFound).isTrue();

        R taskSearch = callAs(a, get("/api/tasks").param("keyword", payload).param("size", "50"));
        assertThat(taskSearch.status()).isEqualTo(200);
        assertThat(containsId(taskSearch, ownTask)).isTrue();
        assertNoSqlDetails(taskSearch);
        R customerSearch = callAs(a, get("/api/customers").param("keyword", payload).param("size", "50"));
        assertThat(customerSearch.status()).isEqualTo(200);
        assertThat(containsId(customerSearch, cid)).isTrue();
        assertThat(containsId(customerSearch, otherCustomer)).isFalse();
        assertNoSqlDetails(customerSearch);
        R peopleSearch = callAs(a, get("/api/users").param("keyword", payload).param("size", "50"));
        assertThat(peopleSearch.status()).isEqualTo(200);
        assertThat(peopleSearch.text()).contains(payload);
        assertNoSqlDetails(peopleSearch);
        UserFact admin = user(Role.ADMIN);
        R adminPeople = callAs(admin, get("/api/users").param("keyword", payload).param("size", "50"));
        assertThat(adminPeople.status()).isEqualTo(200);
        assertThat(adminPeople.text()).contains(payload);
        assertNoSqlDetails(adminPeople);

        boolean departmentFound = false;
        for (int page = 0; !departmentFound; page++) {
            R departments = callAs(a, get("/api/departments")
                    .param("page", String.valueOf(page)).param("size", "100"));
            assertThat(departments.status()).isEqualTo(200);
            if (departments.text().contains(payload)) {
                departmentFound = true;
            }
            assertNoSqlDetails(departments);
            if (departmentFound || departments.data().path("last").asBoolean()) {
                break;
            }
        }
        assertThat(departmentFound).isTrue();
        boolean teamFound = false;
        for (int page = 0; !teamFound; page++) {
            R teams = callAs(a, get("/api/teams")
                    .param("page", String.valueOf(page)).param("size", "100"));
            assertThat(teams.status()).isEqualTo(200);
            if (teams.text().contains(payload)) {
                teamFound = true;
            }
            assertNoSqlDetails(teams);
            if (teamFound || teams.data().path("last").asBoolean()) {
                break;
            }
        }
        assertThat(teamFound).isTrue();

        String notificationTitle = "通知" + payload;
        insertNotification(a.id(), ownTask, a.id(), notificationTitle);
        R notifications = callAs(a, get("/api/notifications").param("size", "50"));
        assertThat(notifications.status()).isEqualTo(200);
        assertThat(notifications.text()).contains(notificationTitle);
        assertNoSqlDetails(notifications);

        assertThat(jdbc.queryForObject("select username from app_user where user_id=?", String.class, a.id())).isEqualTo(username);
        assertThat(jdbc.queryForObject("select name from customer where id=?", String.class, cid)).contains(payload);
        assertThat(jdbc.queryForObject("select content from tag where tag_id=?", String.class, tagId)).isEqualTo(tagText);
        assertThat(jdbc.queryForObject("select team_name from team where dept_id=? order by team_id desc limit 1", String.class, dept)).isEqualTo(teamName);
        // b 没有任务和客户关系，不能通过载荷扩大可见范围
        R bSearch = callAs(b, get("/api/tasks").param("keyword", payload).param("size", "50"));
        assertThat(bSearch.status()).isEqualTo(200);
        assertThat(containsId(bSearch, ownTask)).isFalse();
        assertNoSqlDetails(bSearch);
    }

    @Test
    @DisplayName("SQL-11 任务关键词通配符与引号按字面匹配")
    void sql11TaskKeywordWildcards() throws Exception {
        UserFact a = user(Role.EMPLOYEE), b = user(Role.EMPLOYEE);
        String base = uniq("sql11");
        long tPercent = taskId(a, base + "alpha%beta", a.id());
        long tPlain = taskId(a, base + "alphaXbeta", a.id());
        long tUnder = taskId(a, base + "alpha_beta", a.id());
        long tSlash = taskId(a, base + "slash\\task", a.id());
        long tOther = taskId(b, base + "alphaXbeta", b.id());
        long tInject = taskId(a, base + "O'Brien", a.id());

        R percent = callAs(a, get("/api/tasks").param("keyword", base + "alpha%beta").param("size", "100"));
        assertThat(percent.status()).isEqualTo(200);
        assertThat(containsId(percent, tPercent)).isTrue();
        assertThat(containsId(percent, tPlain)).isFalse();
        assertThat(containsId(percent, tOther)).isFalse();
        assertThat(percent.data().path("total").asLong()).isEqualTo(1);

        R underscore = callAs(a, get("/api/tasks").param("keyword", base + "alpha_beta").param("size", "100"));
        assertThat(underscore.status()).isEqualTo(200);
        assertThat(containsId(underscore, tUnder)).isTrue();
        assertThat(containsId(underscore, tPlain)).isFalse();
        assertThat(underscore.data().path("total").asLong()).isEqualTo(1);

        R wildcardOnly = callAs(a, get("/api/tasks").param("keyword", "%").param("size", "100"));
        assertThat(wildcardOnly.status()).isEqualTo(200);
        assertThat(containsId(wildcardOnly, tPercent)).isTrue();
        assertThat(containsId(wildcardOnly, tPlain)).isFalse();
        assertThat(containsId(wildcardOnly, tUnder)).isFalse();

        R slash = callAs(a, get("/api/tasks").param("keyword", "slash\\task").param("size", "100"));
        assertThat(slash.status()).isEqualTo(200);
        assertThat(containsId(slash, tSlash)).isTrue();
        assertThat(slash.data().path("total").asLong()).isEqualTo(1);

        R plain = callAs(a, get("/api/tasks").param("keyword", base + "alphaXbeta").param("size", "100"));
        assertThat(plain.status()).isEqualTo(200);
        assertThat(containsId(plain, tPlain)).isTrue();
        assertThat(containsId(plain, tOther)).isFalse();
        assertThat(plain.data().path("total").asLong()).isEqualTo(1);

        R quote = callAs(a, get("/api/tasks").param("keyword", "O'Brien").param("size", "100"));
        assertThat(quote.status()).isEqualTo(200);
        assertThat(containsId(quote, tInject)).isTrue();
        assertThat(quote.data().path("total").asLong()).isEqualTo(1);

        R empty = callAs(a, get("/api/tasks").param("keyword", "").param("size", "100"));
        assertThat(empty.status()).isEqualTo(200);
        assertThat(containsId(empty, tPercent)).isTrue();
        assertThat(containsId(empty, tUnder)).isTrue();
        assertThat(containsId(empty, tOther)).isFalse();
        assertNoSqlDetails(percent);
        assertNoSqlDetails(quote);
    }

    @Test
    @DisplayName("SQL-12 任务列表超大页码被拒绝")
    void sql12OversizedTaskPageRejected() throws Exception {
        UserFact a = user(Role.EMPLOYEE);
        long taskId = taskId(a, uniq("sql12page任务"), a.id());
        long tasksBefore = jdbc.queryForObject("select count(*) from task", Long.class);
        Map<String, Object> taskBefore = jdbc.queryForMap("select * from task where id=?", taskId);

        R single = callAs(a, get("/api/tasks").param("page", "2147483647"));
        assertThat(single.status()).isEqualTo(400);
        assertThat(single.body().path("success").asBoolean()).isFalse();
        assertThat(single.body().path("data").isNull()).isTrue();
        assertThat(single.body().path("error").path("code").asText()).isEqualTo("VALIDATION_FAILED");
        assertThat(single.body().path("error").path("fields").path("page").isMissingNode()).isFalse();
        assertNoSqlDetails(single);

        R product = callAs(a, get("/api/tasks")
                .param("page", "2147483647").param("size", "2147483647"));
        assertThat(product.status()).isEqualTo(400);
        assertThat(product.body().path("success").asBoolean()).isFalse();
        assertThat(product.body().path("data").isNull()).isTrue();
        assertThat(product.body().path("error").path("code").asText()).isEqualTo("VALIDATION_FAILED");
        assertThat(product.body().path("error").path("fields").path("page").isMissingNode()).isFalse();
        assertNoSqlDetails(product);

        assertThat(jdbc.queryForObject("select count(*) from task", Long.class)).isEqualTo(tasksBefore);
        assertThat(jdbc.queryForMap("select * from task where id=?", taskId)).isEqualTo(taskBefore);
    }

    @Test
    @DisplayName("SQL-13 错误 Content-Type 返回结构化 400")
    void sql13WrongContentTypeStructured400() throws Exception {
        UserFact a = user(Role.EMPLOYEE);
        taskId(a, uniq("sql13type任务"), a.id());
        long commentsBefore = jdbc.queryForObject("select count(*) from comment", Long.class);

        R wrong = callAs(a, post("/api/comments")
                .contentType(MediaType.TEXT_PLAIN).content("not json"));

        assertThat(wrong.status()).isEqualTo(400);
        assertThat(wrong.body().path("success").asBoolean()).isFalse();
        assertThat(wrong.body().path("data").isNull()).isTrue();
        assertThat(wrong.body().path("error").path("code").asText()).isEqualTo("VALIDATION_FAILED");
        assertThat(wrong.body().path("error").path("fields").path("contentType").isMissingNode()).isFalse();
        assertThat(wrong.text()).doesNotContain("Exception");
        assertThat(wrong.text()).doesNotContain("HttpMediaTypeNotSupportedException");
        assertNoSqlDetails(wrong);
        assertThat(jdbc.queryForObject("select count(*) from comment", Long.class)).isEqualTo(commentsBefore);
    }

    @Test
    @DisplayName("SQL-12 分页、数字与日期参数边界")
    void sql12PaginationNumberAndDate() throws Exception {
        UserFact a = user(Role.EMPLOYEE), founder = user(Role.FOUNDER);
        long tid = taskId(a, uniq("sql12任务"), a.id());
        long cid = customerId(founder, uniq("sql12客户"));
        long taskCount = jdbc.queryForObject("select count(*) from task", Long.class);
        long customerCount = jdbc.queryForObject("select count(*) from customer", Long.class);
        long journalCount = jdbc.queryForObject("select count(*) from journal", Long.class);
        List<Map<String, Object>> cases = List.of(
                Map.of("path", "/api/tasks", "param", "page", "value", "-1"),
                Map.of("path", "/api/tasks", "param", "size", "value", "0"),
                Map.of("path", "/api/tasks", "param", "size", "value", "101"),
                Map.of("path", "/api/tasks", "param", "page", "value", "9223372036854775807"),
                Map.of("path", "/api/tasks", "param", "page", "value", "2147483647"),
                Map.of("path", "/api/tasks", "param", "size", "value", "2147483647"),
                Map.of("path", "/api/tasks", "param", "rangeStart", "value", "not-a-date"),
                Map.of("path", "/api/tasks", "param", "rangeEnd", "value", "2031-13-99"),
                Map.of("path", "/api/tasks", "param", "creatorId", "value", "-1"),
                Map.of("path", "/api/tasks", "param", "responsibleUserId", "value", "99999999999999999999999"),
                Map.of("path", "/api/customers", "param", "page", "value", "-1"),
                Map.of("path", "/api/customers", "param", "size", "value", "101"),
                Map.of("path", "/api/notifications", "param", "page", "value", "-1"),
                Map.of("path", "/api/notifications", "param", "size", "value", "101"),
                Map.of("path", "/api/journals", "param", "creatorId", "value", "-1")
        );
        List<R> caseResponses = new ArrayList<>();
        for (Map<String, Object> c : cases) {
            caseResponses.add(callAs(a, get((String) c.get("path")).param((String) c.get("param"), (String) c.get("value"))));
        }
        List<String> paths = List.of("/api/tasks/-1", "/api/tasks/9223372036854775807", "/api/tasks/99999999999999999999999",
                "/api/customers/-1", "/api/customers/99999999999999999999999",
                "/api/notifications/-1", "/api/notifications/9223372036854775807",
                "/api/journals/-1", "/api/journals/99999999999999999999999");
        List<R> pathResponses = new ArrayList<>();
        for (String path : paths) pathResponses.add(callAs(a, get(path)));
        R badRange = callAs(a, get("/api/journals").param("creatorId", String.valueOf(a.id()))
                .param("start", "bad").param("end", "2031-01-01"));
        R hugePage = callAs(a, get("/api/tasks").param("page", "2147483647").param("size", "2147483647"));
        long taskCountAfter = jdbc.queryForObject("select count(*) from task", Long.class);
        long customerCountAfter = jdbc.queryForObject("select count(*) from customer", Long.class);
        long journalCountAfter = jdbc.queryForObject("select count(*) from journal", Long.class);
        R ownTask = callAs(a, get("/api/tasks/" + tid));

        List<Executable> checks = new ArrayList<>();
        for (int i = 0; i < cases.size(); i++) {
            final Map<String, Object> c = cases.get(i);
            final R r = caseResponses.get(i);
            checks.add(() -> {
                assertThat(r.status()).as(c.toString()).isBetween(200, 499).isNotEqualTo(500);
                assertNoSqlDetails(r);
            });
        }
        for (int i = 0; i < paths.size(); i++) {
            final String path = paths.get(i);
            final R r = pathResponses.get(i);
            checks.add(() -> {
                assertThat(r.status()).as(path).isBetween(400, 499);
                assertNoSqlDetails(r);
            });
        }
        checks.add(() -> assertThat(badRange.status()).isEqualTo(400));
        checks.add(() -> assertNoSqlDetails(badRange));
        checks.add(() -> assertThat(hugePage.status()).as(hugePage.text()).isIn(200, 400));
        checks.add(() -> assertThat(hugePage.text().length()).isLessThan(20000));
        checks.add(() -> assertNoSqlDetails(hugePage));
        checks.add(() -> assertThat(taskCountAfter).isEqualTo(taskCount));
        checks.add(() -> assertThat(customerCountAfter).isEqualTo(customerCount));
        checks.add(() -> assertThat(journalCountAfter).isEqualTo(journalCount));
        checks.add(() -> assertThat(ownTask.status()).isEqualTo(200));
        checks.add(() -> assertThat(cid).isPositive());
        assertAll(checks);
    }

    @Test
    @DisplayName("SQL-13 畸形 JSON、未知字段、错误类型与超长输入")
    void sql13MalformedRequests() throws Exception {
        UserFact a = user(Role.EMPLOYEE), founder = user(Role.FOUNDER);
        long tid = taskId(a, uniq("sql13任务"), a.id());
        long cid = customerId(founder, uniq("sql13客户"));
        grant(founder, cid, a.id(), false, false, false, false);
        long tasksBefore = jdbc.queryForObject("select count(*) from task", Long.class);
        long commentsBefore = jdbc.queryForObject("select count(*) from comment", Long.class);
        long customersBefore = jdbc.queryForObject("select count(*) from customer", Long.class);
        List<String> malformedInputs = List.of("{", "{\"comment\":", "{\"targetType\":\"TASK\",\"targetId\":" + tid + ",\"comment\":\"x\"", "[]");
        List<R> malformedResponses = new ArrayList<>();
        for (String malformed : malformedInputs) {
            malformedResponses.add(callAs(a, post("/api/comments").contentType(MediaType.APPLICATION_JSON).content(malformed)));
        }
        // 错误 Content-Type
        R wrongType = callAs(a, post("/api/comments").contentType(MediaType.TEXT_PLAIN).content("not json"));
        // 未知字段：按请求解析契约拒绝或忽略，不允许 500 或信息泄露
        R unknownField = callAs(a, post("/api/comments").contentType(MediaType.APPLICATION_JSON)
                .content("{\"targetType\":\"TASK\",\"targetId\":" + tid + ",\"comment\":\"ok\",\"unknownField\":\"DROP TABLE task\"}"));
        if (unknownField.status() == 200) {
            jdbc.update("delete from comment where comment_id=?", unknownField.data().path("commentId").asLong());
        }
        // 重复键
        R duplicateKey = callAs(a, post("/api/comments").contentType(MediaType.APPLICATION_JSON)
                .content("{\"targetType\":\"TASK\",\"targetType\":\"TASK\",\"targetId\":" + tid
                        + ",\"comment\":\"first\",\"comment\":\"second\"}"));
        if (duplicateKey.status() == 200) {
            jdbc.update("delete from comment where comment_id=?", duplicateKey.data().path("commentId").asLong());
        }
        // 超长字符串
        String longName = "A".repeat(201);
        R longTaskName = callAs(a, post("/api/tasks").contentType(MediaType.APPLICATION_JSON)
                .content(json.writeValueAsString(Map.of("name", longName, "detail", "x",
                        "startTime", "2031-06-01T00:00:00Z", "endTime", "2031-06-01T01:00:00Z",
                        "assigneeUserIds", List.of(a.id())))));
        String longComment = "B".repeat(70000);
        R huge = callAs(a, post("/api/comments").contentType(MediaType.APPLICATION_JSON)
                .content(json.writeValueAsString(Map.of("targetType", "TASK", "targetId", tid, "comment", longComment))));
        if (huge.status() == 200) {
            jdbc.update("delete from comment where comment_id=?", huge.data().path("commentId").asLong());
        }
        long tasksAfter = jdbc.queryForObject("select count(*) from task", Long.class);
        long commentsAfter = jdbc.queryForObject("select count(*) from comment", Long.class);
        long customersAfter = jdbc.queryForObject("select count(*) from customer", Long.class);
        List<Executable> checks = new ArrayList<>();
        for (R r : malformedResponses) {
            checks.add(() -> {
                assertThat(r.status()).isIn(400, 415);
                assertNoSqlDetails(r);
            });
        }
        checks.add(() -> assertThat(wrongType.status()).as(wrongType.text()).isIn(400, 415));
        checks.add(() -> assertNoSqlDetails(wrongType));
        checks.add(() -> assertThat(unknownField.status()).isIn(200, 400));
        checks.add(() -> assertNoSqlDetails(unknownField));
        checks.add(() -> assertThat(duplicateKey.status()).isIn(200, 400));
        checks.add(() -> assertNoSqlDetails(duplicateKey));
        checks.add(() -> assertThat(longTaskName.status()).isEqualTo(400));
        checks.add(() -> assertThat(huge.status()).isIn(200, 400, 413));
        checks.add(() -> assertThat(tasksAfter).isEqualTo(tasksBefore));
        checks.add(() -> assertThat(commentsAfter).isEqualTo(commentsBefore));
        checks.add(() -> assertThat(customersAfter).isEqualTo(customersBefore));
        checks.add(() -> assertThat(cid).isPositive());
        checks.add(() -> assertThat(tasksBefore).isPositive());
        assertAll(checks);
    }

}
