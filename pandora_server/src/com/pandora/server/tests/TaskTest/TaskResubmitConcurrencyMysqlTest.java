package com.pandora.server.tests.TaskTest;
import com.pandora.server.tests.shared.TestDatabaseFixtures;


import com.pandora.server.repositories.TaskRepository.TaskRepository;


import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.schema.Position;
import com.pandora.server.schema.User;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.Timeout;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;

import javax.sql.DataSource;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Timestamp;
import java.time.Duration;
import java.time.LocalDateTime;
import java.time.format.DateTimeFormatter;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;

import static org.assertj.core.api.Assertions.assertThat;

/**
 * 驳回重提的真实 HTTP + 真实 MySQL 并发回归。
 *
 * <p>两个请求各自经过 Web 层、事务、JPA 与 MySQL，不是进程内直接调用服务，也没有用
 * {@code TaskRepository} 替身。测试先用一条独立连接锁住任务行，让两个请求都到达数据库锁等待；
 * 等 {@code performance_schema.data_lock_waits} 中观察到两个独立事务后，才释放控制锁。
 * 因此“两个请求都先读到 REJECTED”是数据库状态证明出来的，不依赖 sleep 猜时序。
 *
 * <p>修复后行锁使后到者按已提交的新状态判定：恰好一个 200，另一个 409；数据库里的名称与详情
 * 必须等于 200 响应携带的成功者内容，不能被 409 请求覆盖。修复前，普通读取的两份旧 REJECTED
 * 会被实体 flush 先后写回，两个请求都会 200，本测试即失败（已在本任务隔离的 547f623 源码副本验证）。
 *
 * <p>库名按既有 MySQL 测试约定从 {@code TEST_DB_NAME}/{@code DB_NAME} 取，端口取
 * {@code DB_PORT}（缺省 3306）；只接受 {@code pandora_test*} 或 {@code pandora_ci*}，
 * 防止夹具误连业务库。本任务的验证命令显式指向自己的临时库。
 */
@SpringBootTest(
        webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT,
        properties = {
                "spring.config.import=",
                "pandora.ai.base-url=",
                "pandora.ai.api-key=",
                "pandora.ai.model="
        })
@ActiveProfiles("test")
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
public class TaskResubmitConcurrencyMysqlTest {

    private static final Duration LOCK_WAIT_TIMEOUT = Duration.ofSeconds(20);
    private static final Duration REQUEST_TIMEOUT = Duration.ofSeconds(30);
    private static final DateTimeFormatter BODY_TIME = DateTimeFormatter.ofPattern("uuuu-MM-dd'T'HH:mm:ss");

    @DynamicPropertySource
    static void database(DynamicPropertyRegistry registry) {
        String databaseName = testDatabaseName();
        String host = env("DB_HOST", "127.0.0.1");
        String dbPort = env("DB_PORT", "3306");
        String url = "jdbc:mysql://" + host + ":" + dbPort + "/" + databaseName
                + "?characterEncoding=UTF-8&connectionTimeZone=UTC&forceConnectionTimeZoneToSession=true"
                + "&sslMode=DISABLED&allowPublicKeyRetrieval=true";
        registry.add("spring.datasource.url", () -> url);
        registry.add("spring.datasource.username", () -> env("DB_USER", "root"));
        registry.add("spring.datasource.password", () -> env("DB_PASSWORD", ""));
    }

    private static String testDatabaseName() {
        String name = env("TEST_DB_NAME", env("DB_NAME", "pandora_test"));
        if (!name.startsWith("pandora_test") && !name.startsWith("pandora_ci")) {
            throw new IllegalStateException(
                    "测试库名必须是 pandora_test* 或 pandora_ci*，实际为：" + name);
        }
        return name;
    }

    @Autowired
    private JdbcTemplate jdbc;

    @Autowired
    private DataSource dataSource;

    @Autowired
    private ObjectMapper json;

    @Autowired
    private UserRepository users;

    @Autowired
    private PlatformTransactionManager transactions;

    @Value("${local.server.port}")
    private int port;

    private final HttpClient http = HttpClient.newBuilder()
            .connectTimeout(Duration.ofSeconds(5))
            .build();

    private String suffix;
    private long creatorId = -1;
    private long reviewerId = -1;
    private int departmentId = -1;
    private long taskId = -1;
    private String token;

    @BeforeEach
    void setUp() throws Exception {
        TestDatabaseFixtures.requireIsolatedDatabase(jdbc);

        suffix = UUID.randomUUID().toString().replace("-", "").substring(0, 10);
        String username = "resubmit_creator_" + suffix;
        String password = "Test-" + UUID.randomUUID();
        User created = new TransactionTemplate(transactions).execute(status ->
                users.saveWithPassword(new User(username, "Resubmit Creator", Position.STAFF), password));
        assertThat(created).as("创建真实在岗员工").isNotNull();
        creatorId = created.getId();

        // 当前任务必须有固定部门与真实负责人；部门有效、负责人同部门才可重提。
        departmentId = jdbc.queryForObject(
                "select coalesce(max(dept_id), 0) + 1 from department", Integer.class);
        jdbc.update("insert into department(dept_id, dept_name, status, created_at, updated_at) "
                        + "values (?, ?, 'ENABLED', current_timestamp(3), current_timestamp(3))",
                departmentId, "resubmit-dept-" + suffix);
        jdbc.update("update app_user set department_id=?, team_id=NULL where user_id=?",
                departmentId, creatorId);
        // 重提成功后必须进入待审核；当前唯一审核人由统一组织事实解析，
        // 因此需要一个非本人的真实创始人作为审核人。
        User reviewer = new TransactionTemplate(transactions).execute(status ->
                users.saveWithPassword(new User("resubmit_reviewer_" + suffix,
                        "Resubmit Reviewer", Position.FOUNDER), password));
        assertThat(reviewer).as("创建真实创始人审核人").isNotNull();
        reviewerId = reviewer.getId();

        LocalDateTime createdTime = LocalDateTime.of(2026, 1, 1, 8, 0);
        jdbc.update("""
                        INSERT INTO task (name, detail, creator_id, department_id, responsible_user_id,
                                          start_time, end_time, completed_time, status, all_day,
                                          effective_end_time, notification_revision, created_time)
                        VALUES (?, ?, ?, ?, ?, ?, ?, NULL, 'REJECTED', FALSE, ?, 0, ?)
                        """,
                "initial-" + suffix, "initial detail", creatorId, departmentId, creatorId,
                Timestamp.valueOf(createdTime.plusHours(1)),
                Timestamp.valueOf(createdTime.plusHours(2)),
                Timestamp.valueOf(createdTime.plusHours(2)),
                Timestamp.valueOf(createdTime));
        taskId = jdbc.queryForObject(
                "SELECT MAX(id) FROM task WHERE creator_id = ?", Long.class, creatorId);
        assertThat(taskId).as("创建已驳回任务").isPositive();

        // 真实会话登录：后续两个重提请求走真实的 Authorization 解析，不替换身份端口。
        token = login(username, password);
    }

    @AfterEach
    void cleanUp() {
        TestDatabaseFixtures.requireIsolatedDatabase(jdbc);
        if (creatorId > 0) {
            jdbc.update("DELETE FROM auth_session WHERE user_id = ?", creatorId);
        }
        if (taskId > 0) {
            jdbc.update("DELETE FROM task_user WHERE task_id = ?", taskId);
            jdbc.update("DELETE FROM task WHERE id = ?", taskId);
        }
        if (reviewerId > 0) {
            jdbc.update("DELETE FROM app_user WHERE user_id = ?", reviewerId);
        }
        if (creatorId > 0) {
            jdbc.update("DELETE FROM app_user WHERE user_id = ?", creatorId);
        }
        if (departmentId > 0) {
            jdbc.update("DELETE FROM department WHERE dept_id = ?", departmentId);
        }
    }

    @Test
    @Timeout(90)
    @DisplayName("真实 HTTP 并发重提：一个 200、一个 409，内容只保留成功者")
    void concurrentResubmitHasExactlyOneWinner() throws Exception {
        Submission first = new Submission(
                "winner-first-" + suffix, "first detail", at(1), at(2));
        Submission second = new Submission(
                "winner-second-" + suffix, "second detail", at(3), at(4));

        ExecutorService pool = Executors.newFixedThreadPool(2);
        Connection control = null;
        List<Future<HttpResponse<String>>> futures = new ArrayList<>();
        try {
            // 控制事务先持有任务行锁：普通 SELECT 不被阻塞，两边的写入/加锁读都会被挡在这里。
            control = dataSource.getConnection();
            control.setAutoCommit(false);
            try (PreparedStatement lock = control.prepareStatement(
                    "SELECT id FROM task WHERE id = ? FOR UPDATE")) {
                lock.setLong(1, taskId);
                try (ResultSet result = lock.executeQuery()) {
                    assertThat(result.next()).as("控制事务必须锁住目标任务行").isTrue();
                }
            }

            CountDownLatch start = new CountDownLatch(1);
            futures.add(pool.submit(() -> {
                start.await();
                return post("/api/tasks/" + taskId + "/resubmit", token, submissionBody(first));
            }));
            futures.add(pool.submit(() -> {
                start.await();
                return post("/api/tasks/" + taskId + "/resubmit", token, submissionBody(second));
            }));
            start.countDown();

            int waiters = awaitLockWaiters(2, LOCK_WAIT_TIMEOUT);
            assertThat(waiters)
                    .as("两个独立 HTTP 事务都已在 MySQL 的相关用户/任务锁链上等待（数据库状态，非 sleep 猜时序）")
                    .isEqualTo(2);

            release(control);
            control = null;

            List<HttpResponse<String>> responses = new ArrayList<>();
            for (Future<HttpResponse<String>> future : futures) {
                responses.add(future.get(REQUEST_TIMEOUT.toSeconds(), TimeUnit.SECONDS));
            }

            List<Integer> statuses = responses.stream().map(HttpResponse::statusCode).sorted().toList();
            assertThat(statuses)
                    .as("并发重提只能有一个 200，另一个必须是 409")
                    .containsExactly(200, 409);

            HttpResponse<String> success = responses.stream()
                    .filter(response -> response.statusCode() == 200)
                    .findFirst()
                    .orElseThrow();
            HttpResponse<String> conflict = responses.stream()
                    .filter(response -> response.statusCode() == 409)
                    .findFirst()
                    .orElseThrow();

            JsonNode winner = json.readTree(success.body()).path("data").path("task");
            JsonNode error = json.readTree(conflict.body()).path("error");
            assertThat(error.path("code").asText()).isEqualTo("STATE_CONFLICT");
            assertThat(winner.path("status").asText()).isEqualTo("PENDING_REVIEW");
            assertThat(winner.path("name").asText()).isIn(first.name(), second.name());

            Map<String, Object> stored = jdbc.queryForMap(
                    "SELECT name, detail, status FROM task WHERE id = ?", taskId);
            assertThat(stored.get("status")).isEqualTo("PENDING_REVIEW");
            assertThat(stored.get("name"))
                    .as("数据库内容必须等于 200 响应携带的成功者内容")
                    .isEqualTo(winner.path("name").asText());
            assertThat(stored.get("detail")).isEqualTo(winner.path("detail").asText());

            Submission loser = winner.path("name").asText().equals(first.name()) ? second : first;
            assertThat(stored.get("name"))
                    .as("失败请求的内容不得覆盖成功者")
                    .isNotEqualTo(loser.name());
            assertThat(stored.get("detail")).isNotEqualTo(loser.detail());
        } finally {
            if (control != null) {
                try {
                    control.rollback();
                } finally {
                    control.close();
                }
            }
            for (Future<HttpResponse<String>> future : futures) {
                future.cancel(true);
            }
            pool.shutdownNow();
        }
    }

    private Map<String, Object> submissionBody(Submission submission) {
        return Map.of(
                "name", submission.name(),
                "detail", submission.detail(),
                "startTime", submission.startTime().format(BODY_TIME) + "+08:00",
                "endTime", submission.endTime().format(BODY_TIME) + "+08:00");
    }

    private String login(String username, String password) throws Exception {
        HttpResponse<String> response = post("/api/auth/login", null,
                Map.of("username", username, "password", password));
        assertThat(response.statusCode()).as("登录失败：%s", response.body()).isEqualTo(200);
        JsonNode body = json.readTree(response.body());
        assertThat(body.path("success").asBoolean()).isTrue();
        String issued = body.path("data").path("token").asText();
        assertThat(issued).isNotBlank();
        return "Bearer " + issued;
    }

    private HttpResponse<String> post(String path, String authorization, Object body) throws Exception {
        HttpRequest.Builder builder = HttpRequest.newBuilder()
                .uri(URI.create("http://127.0.0.1:" + port + path))
                .timeout(REQUEST_TIMEOUT)
                .header("Content-Type", "application/json")
                .POST(HttpRequest.BodyPublishers.ofString(
                        json.writeValueAsString(body), StandardCharsets.UTF_8));
        if (authorization != null) {
            builder.header("Authorization", authorization);
        }
        return http.send(builder.build(), HttpResponse.BodyHandlers.ofString(StandardCharsets.UTF_8));
    }

    /**
     * 轮询数据库事实直到两个事务都进入锁等待；sleep 只是轮询间隔，判定依据是 MySQL 的
     * {@code data_lock_waits}，不是“等得够久所以两个请求应该都读过了”。
     */
    private int awaitLockWaiters(int expected, Duration timeout) throws InterruptedException {
        long deadline = System.nanoTime() + timeout.toNanos();
        int observed = 0;
        while (System.nanoTime() < deadline) {
            observed = lockWaiters();
            if (observed >= expected) {
                return observed;
            }
            Thread.sleep(20);
        }
        return observed;
    }

    private int lockWaiters() {
        Integer count = jdbc.queryForObject("""
                SELECT COUNT(DISTINCT w.REQUESTING_ENGINE_TRANSACTION_ID)
                FROM performance_schema.data_lock_waits w
                JOIN performance_schema.data_locks l
                  ON l.ENGINE_LOCK_ID = w.REQUESTING_ENGINE_LOCK_ID
                WHERE l.OBJECT_SCHEMA = DATABASE()
                  AND l.OBJECT_NAME IN ('task', 'organization_write_guard', 'app_user')
                """, Integer.class);
        return count == null ? 0 : count;
    }

    private static void release(Connection connection) throws SQLException {
        try {
            connection.rollback();
        } finally {
            connection.close();
        }
    }

    private static LocalDateTime at(int hour) {
        return LocalDateTime.of(2026, 2, 1, hour, 0);
    }

    private static String env(String key, String fallback) {
        String value = System.getenv(key);
        return value == null || value.isBlank() ? fallback : value;
    }

    private record Submission(String name,
                              String detail,
                              LocalDateTime startTime,
                              LocalDateTime endTime) {
    }
}
