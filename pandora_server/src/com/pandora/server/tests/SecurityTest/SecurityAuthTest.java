package com.pandora.server.tests.SecurityTest;

import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.schema.AccountStatus;
import com.pandora.server.schema.Position;
import com.pandora.server.schema.User;
import com.pandora.server.services.AuthService;
import com.pandora.server.tests.shared.ModuleTestConfiguration;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;

import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.Callable;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.function.Supplier;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** AUTH-01..13：真实认证、会话、限流、刷新、改密与管理员初始化边界。 */
@SpringBootTest(properties = {
        "spring.config.import=", "pandora.ai.base-url=", "pandora.ai.api-key=", "pandora.ai.model=",
        "pandora.auth.account-threshold=5", "pandora.auth.source-threshold=20",
        "pandora.auth.window-seconds=30", "pandora.auth.block-seconds=1",
        "pandora.auth.max-block-seconds=2", "pandora.auth.trusted-proxies=127.0.0.1"})
@AutoConfigureMockMvc
@ActiveProfiles("test")
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
public class SecurityAuthTest {
    private static final String PASSWORD = "Sec-password-123456";

    @Autowired MockMvc mvc;
    @Autowired ObjectMapper json;
    @Autowired JdbcTemplate jdbc;
    @Autowired UserRepository userRepository;
    @Autowired AuthService authService;

    private final List<Long> createdUserIds = new ArrayList<>();
    private static final BCryptPasswordEncoder HASH = new BCryptPasswordEncoder(12);
    private static int ipCounter = 1;

    @DynamicPropertySource
    static void database(DynamicPropertyRegistry properties) {
        String name = System.getenv().getOrDefault("TEST_DB_NAME", System.getenv().getOrDefault("DB_NAME", "pandora_test"));
        if (!name.startsWith("pandora_test")) throw new IllegalStateException("Requires isolated pandora_test database");
        String host = System.getenv().getOrDefault("DB_HOST", "127.0.0.1");
        String port = System.getenv().getOrDefault("DB_PORT", "3306");
        properties.add("spring.datasource.url", () -> "jdbc:mysql://" + host + ":" + port + "/" + name
                + "?characterEncoding=UTF-8&connectionTimeZone=UTC&forceConnectionTimeZoneToSession=true&sslMode=DISABLED&allowPublicKeyRetrieval=true");
        properties.add("spring.datasource.username", () -> System.getenv().getOrDefault("DB_USER", "root"));
        properties.add("spring.datasource.password", () -> System.getenv().getOrDefault("DB_PASSWORD", ""));
    }

    private record Resp(int status, JsonNode body, String text) {
        JsonNode data() { return body == null ? null : body.path("data"); }
    }

    private Resp call(MockHttpServletRequestBuilder req) throws Exception {
        var result = mvc.perform(req).andReturn();
        String text = result.getResponse().getContentAsString(StandardCharsets.UTF_8);
        JsonNode node = text == null || text.isBlank() ? null : json.readTree(text);
        return new Resp(result.getResponse().getStatus(), node, text);
    }

    private MockHttpServletRequestBuilder withSource(MockHttpServletRequestBuilder req, String source) {
        return req.header("X-Forwarded-For", source);
    }

    private static String nextSource() {
        return "198.51.100." + (ipCounter++ % 200 + 1);
    }

    private User makeUser(String prefix, Position position) {
        String username = prefix + "_" + UUID.randomUUID().toString().replace("-", "").substring(0, 10);
        User user = userRepository.saveWithPassword(new User(username, "安全测试", position), PASSWORD);
        createdUserIds.add(user.getId());
        return user;
    }

    private long rawUser(String username, String hash, Position position, String status) {
        String litPosition = switch (position) {
            case FOUNDER -> "创始人"; case ADMIN -> "管理员"; case DEPT_HEAD -> "部门老总";
            case TEAM_LEAD -> "团队长"; default -> "员工";
        };
        jdbc.update("insert into app_user(username,password_hash,real_name,position_name,status) values(?,?,?,?,?)",
                username, hash, "安全测试", litPosition, status);
        Long id = jdbc.queryForObject("select user_id from app_user where username=?", Long.class, username);
        createdUserIds.add(id);
        return id;
    }

    private Resp login(String username, String password, String source) throws Exception {
        return call(withSource(post("/api/auth/login").contentType(MediaType.APPLICATION_JSON)
                .content(json.writeValueAsString(Map.of("username", username, "password", password))), source));
    }

    private Resp adminLogin(String username, String password, String source) throws Exception {
        return call(withSource(post("/api/admin/auth/login").contentType(MediaType.APPLICATION_JSON)
                .content(json.writeValueAsString(Map.of("username", username, "password", password))), source));
    }

    private String token(Resp r) {
        assertThat(r.status()).isEqualTo(200);
        assertThat(r.body().path("success").asBoolean()).isTrue();
        String token = r.data().path("token").asText();
        assertThat(token).isNotBlank();
        return token;
    }

    @BeforeEach
    void freshSource() { nextSource(); }

    @AfterEach
    void cleanup() {
        for (Long id : createdUserIds) {
            jdbc.update("delete from auth_session where user_id=?", id);
            jdbc.update("delete from app_user where user_id=?", id);
        }
        createdUserIds.clear();
    }

    @Test
    @DisplayName("AUTH-01 正确密码登录与 /api/auth/me")
    void auth01LoginAndMe() throws Exception {
        User user = makeUser("sec_auth01", Position.STAFF);
        Resp login = login(user.getUsername(), PASSWORD, nextSource());
        String token = token(login);
        Resp me = call(get("/api/auth/me").header("Authorization", "Bearer " + token));
        assertThat(me.status()).isEqualTo(200);
        assertThat(me.data().path("user").path("userId").asLong()).isEqualTo(user.getId());
        assertThat(me.data().path("user").path("username").asText()).isEqualTo(user.getUsername());
        assertThat(me.text()).doesNotContain("passwordHash").doesNotContain(PASSWORD);
    }

    @Test
    @DisplayName("AUTH-02 错误密码统一失败且不返回令牌")
    void auth02WrongPassword() throws Exception {
        User user = makeUser("sec_auth02", Position.STAFF);
        Resp r = login(user.getUsername(), "wrong-password-xyz", nextSource());
        assertThat(r.status()).isEqualTo(401);
        assertThat(r.body().path("success").asBoolean()).isFalse();
        assertThat(r.data().isMissingNode() || r.data().isNull()).isTrue();
        assertThat(r.text()).doesNotContain("token").doesNotContain("refreshToken");
    }

    @Test
    @DisplayName("AUTH-03 缺少令牌访问通知列表被拒")
    void auth03MissingToken() throws Exception {
        Resp r = call(get("/api/notifications"));
        assertThat(r.status()).isEqualTo(401);
        assertThat(r.text()).doesNotContain("items").doesNotContain("title");
    }

    @Test
    @DisplayName("AUTH-04 员工不能登录管理端，管理员可登录")
    void auth04EmployeeAdminLogin() throws Exception {
        User employee = makeUser("sec_auth04e", Position.STAFF);
        Resp denied = adminLogin(employee.getUsername(), PASSWORD, nextSource());
        assertThat(denied.status()).isIn(401, 403);
        assertThat(denied.data().path("token").asText()).isBlank();
        User admin = makeUser("sec_auth04a", Position.ADMIN);
        Resp allowed = adminLogin(admin.getUsername(), PASSWORD, nextSource());
        assertThat(allowed.status()).isEqualTo(200);
        assertThat(allowed.data().path("adminAdmission").asText()).isEqualTo("GRANTED");
        assertThat(allowed.data().path("token").asText()).isNotBlank();
    }

    @Test
    @DisplayName("AUTH-05 退出后旧访问令牌立即失效")
    void auth05LogoutAccessToken() throws Exception {
        User user = makeUser("sec_auth05", Position.STAFF);
        Resp login = login(user.getUsername(), PASSWORD, nextSource());
        String token = token(login);
        String refresh = login.data().path("refreshToken").asText();
        assertThat(call(get("/api/notifications").header("Authorization", "Bearer " + token)).status()).isEqualTo(200);
        assertThat(call(post("/api/auth/logout").header("Authorization", "Bearer " + token)).status()).isEqualTo(200);
        Resp after = call(get("/api/notifications").header("Authorization", "Bearer " + token));
        assertThat(after.status()).isEqualTo(401);
        assertThat(after.text()).doesNotContain("items");
        Resp refreshAfter = call(post("/api/auth/refresh").header("Authorization", "Bearer " + refresh));
        assertThat(refreshAfter.status()).isEqualTo(401);
        assertThat(refreshAfter.data().path("token").asText()).isBlank();
        assertThat(call(post("/api/auth/logout").header("Authorization", "Bearer " + token)).status()).isEqualTo(200);
        assertThat(call(get("/api/notifications").header("Authorization", "Bearer " + token)).status()).isEqualTo(401);
        assertThat(call(post("/api/auth/refresh").header("Authorization", "Bearer " + refresh)).status()).isEqualTo(401);
    }

    @Test
    @DisplayName("AUTH-06 过期访问令牌被拒")
    void auth06ExpiredAccessToken() throws Exception {
        User user = makeUser("sec_auth06", Position.STAFF);
        String token = token(login(user.getUsername(), PASSWORD, nextSource()));
        jdbc.update("update auth_session set expires_at=date_sub(utc_timestamp(3), interval 5 minute) where user_id=?", user.getId());
        Resp r = call(get("/api/notifications").header("Authorization", "Bearer " + token));
        assertThat(r.status()).isEqualTo(401);
        assertThat(r.text()).doesNotContain("items");
    }

    @Test
    @DisplayName("AUTH-07 退出后旧刷新凭据被拒")
    void auth07LogoutRefreshToken() throws Exception {
        User user = makeUser("sec_auth07", Position.STAFF);
        Resp login = login(user.getUsername(), PASSWORD, nextSource());
        String token = token(login);
        String refresh = login.data().path("refreshToken").asText();
        assertThat(refresh).isNotBlank();
        assertThat(call(post("/api/auth/logout").header("Authorization", "Bearer " + token)).status()).isEqualTo(200);
        Resp refreshed = call(post("/api/auth/refresh").header("Authorization", "Bearer " + refresh));
        assertThat(refreshed.status()).isEqualTo(401);
        assertThat(refreshed.data().path("token").asText()).isBlank();
    }

    @Test
    @DisplayName("AUTH-08 账号与来源阈值限流及恢复")
    void auth08LoginThrottle() throws Exception {
        User accountUser = makeUser("sec_auth08a", Position.STAFF);
        String source = nextSource();
        for (int i = 0; i < 5; i++) {
            Resp r = login(accountUser.getUsername(), "wrong-password", source);
            assertThat(r.status()).isEqualTo(401);
        }
        Resp lockedCorrect = login(accountUser.getUsername(), PASSWORD, source);
        assertThat(lockedCorrect.status()).isEqualTo(429);
        assertThat(lockedCorrect.data().path("token").asText()).isBlank();
        assertThat(lockedCorrect.body().path("error").path("code").asText()).isEqualTo("RATE_LIMITED");
        assertThat(lockedCorrect.text()).doesNotContainPattern("[0-9]");
        assertThat(jdbc.queryForObject("select count(*) from auth_session where user_id=?", Long.class, accountUser.getId())).isZero();
        // 账号阈值锁不能通过更换来源绕过
        Resp lockedOtherSource = login(accountUser.getUsername(), PASSWORD, nextSource());
        assertThat(lockedOtherSource.status()).isEqualTo(429);
        assertThat(lockedOtherSource.body().path("error").path("code").asText()).isEqualTo("RATE_LIMITED");
        assertThat(lockedOtherSource.text()).doesNotContainPattern("[0-9]");
        assertThat(jdbc.queryForObject("select count(*) from auth_session where user_id=?", Long.class, accountUser.getId())).isZero();
        Thread.sleep(1200);
        assertThat(login(accountUser.getUsername(), PASSWORD, source).status()).isEqualTo(200);

        String source2 = nextSource();
        for (int i = 0; i < 20; i++) {
            Resp r = login("missing_" + UUID.randomUUID(), "wrong", source2);
            assertThat(r.status()).isIn(401, 429);
        }
        User valid = makeUser("sec_auth08v", Position.STAFF);
        Resp sourceLocked = login(valid.getUsername(), PASSWORD, source2);
        assertThat(sourceLocked.status()).isEqualTo(429);
        assertThat(sourceLocked.body().path("error").path("code").asText()).isEqualTo("RATE_LIMITED");
        assertThat(sourceLocked.text()).doesNotContainPattern("[0-9]");
        Thread.sleep(1200);
        assertThat(login(valid.getUsername(), PASSWORD, source2).status()).isEqualTo(200);
    }

    @Test
    @DisplayName("AUTH-09 不存在/错密/停用账号统一响应与耗时对照")
    void auth09AccountEnumeration() throws Exception {
        String hash = HASH.encode(PASSWORD);
        List<String> active = new ArrayList<>();
        List<String> disabled = new ArrayList<>();
        for (int i = 0; i < 20; i++) {
            String a = "sec_enum_a_" + UUID.randomUUID().toString().substring(0, 8);
            rawUser(a, hash, Position.STAFF, "ENABLED"); active.add(a);
            String d = "sec_enum_d_" + UUID.randomUUID().toString().substring(0, 8);
            rawUser(d, hash, Position.STAFF, "DISABLED"); disabled.add(d);
        }
        ch.qos.logback.classic.Logger rootLogger = (ch.qos.logback.classic.Logger) org.slf4j.LoggerFactory.getLogger(org.slf4j.Logger.ROOT_LOGGER_NAME);
        ch.qos.logback.core.read.ListAppender<ch.qos.logback.classic.spi.ILoggingEvent> logAppender = new ch.qos.logback.core.read.ListAppender<>();
        logAppender.start();
        rootLogger.addAppender(logAppender);
        try {
        for (int i = 0; i < 3; i++) {
            login("sec_missing_warm_" + i, "warm-secret-xyz", nextSource());
            login(active.get(i), "warm-secret-xyz", nextSource());
            login(disabled.get(i), PASSWORD, nextSource());
        }
        List<Resp> missingResp = new ArrayList<>();
        List<Resp> wrongResp = new ArrayList<>();
        List<Resp> disabledResp = new ArrayList<>();
        List<Long> missingNs = new ArrayList<>();
        List<Long> wrongNs = new ArrayList<>();
        List<Long> disabledNs = new ArrayList<>();
        for (int i = 0; i < 20; i++) {
            String src = nextSource();
            long t0 = System.nanoTime();
            Resp r1 = login("sec_missing_" + UUID.randomUUID(), "wrong", src); missingNs.add(System.nanoTime() - t0); missingResp.add(r1);
            t0 = System.nanoTime();
            Resp r2 = login(active.get(i), "wrong-password-xyz", nextSource()); wrongNs.add(System.nanoTime() - t0); wrongResp.add(r2);
            t0 = System.nanoTime();
            Resp r3 = login(disabled.get(i), PASSWORD, nextSource()); disabledNs.add(System.nanoTime() - t0); disabledResp.add(r3);
        }
        for (List<Resp> list : List.of(missingResp, wrongResp, disabledResp)) {
            for (Resp r : list) {
                assertThat(r.status()).isEqualTo(401);
                assertThat(r.body().path("success").asBoolean()).isFalse();
                assertThat(r.text()).doesNotContain("token").doesNotContain(PASSWORD);
            }
        }
        String code1 = missingResp.get(0).body().path("error").path("code").asText();
        String msg1 = missingResp.get(0).body().path("error").path("message").asText();
        for (Resp r : wrongResp) {
            assertThat(r.body().path("error").path("code").asText()).isEqualTo(code1);
            assertThat(r.body().path("error").path("message").asText()).isEqualTo(msg1);
        }
        for (Resp r : disabledResp) {
            assertThat(r.body().path("error").path("code").asText()).isEqualTo(code1);
            assertThat(r.body().path("error").path("message").asText()).isEqualTo(msg1);
        }
        double m1 = medianMs(missingNs), m2 = medianMs(wrongNs), m3 = medianMs(disabledNs);
        double min = Math.min(m1, Math.min(m2, m3)), max = Math.max(m1, Math.max(m2, m3));
        assertThat(max - min).isLessThanOrEqualTo(200.0);
        assertThat(max).isLessThanOrEqualTo(3.0 * min);
        for (ch.qos.logback.classic.spi.ILoggingEvent event : logAppender.list) {
            String message = event.getFormattedMessage();
            assertThat(message).doesNotContain(PASSWORD).doesNotContain("wrong-password-xyz")
                    .doesNotContain("warm-secret-xyz");
        }
        } finally {
            rootLogger.detachAppender(logAppender);
            logAppender.stop();
        }
    }

    private static double medianMs(List<Long> ns) {
        List<Long> sorted = new ArrayList<>(ns);
        sorted.sort(Long::compare);
        return sorted.get(sorted.size() / 2) / 1_000_000.0;
    }

    @Test
    @DisplayName("AUTH-10 令牌格式、通道隔离、刷新同值延续与并发刷新")
    void auth10TokenFormatAndRefresh() throws Exception {
        User user = makeUser("sec_auth10", Position.STAFF);
        Resp login = login(user.getUsername(), PASSWORD, nextSource());
        String initialAccess = token(login);
        String refresh = login.data().path("refreshToken").asText();
        assertThat(refresh).isNotBlank();
        for (String header : List.of("", "Bearer", "Bearer ", "Basic abc", "Bearer random-invalid-token", initialAccess)) {
            Resp r = call(get("/api/notifications").header("Authorization", header));
            assertThat(r.status()).isIn(401, 403);
            assertThat(r.text()).doesNotContain("\"items\"");
        }
        // duplicate malformed Authorization headers must not authenticate
        Resp dup = call(get("/api/notifications").header("Authorization", "Bearer garbage")
                .header("Authorization", "Bearer garbage2"));
        assertThat(dup.status()).isIn(401, 403);
        assertThat(dup.text()).doesNotContain("\"items\"");

        Resp accessAsRefresh = call(post("/api/auth/refresh").header("Authorization", "Bearer " + initialAccess));
        assertThat(accessAsRefresh.status()).isEqualTo(401);
        Resp refreshAsAccess = call(get("/api/auth/me").header("Authorization", "Bearer " + refresh));
        assertThat(refreshAsAccess.status()).isEqualTo(401);

        // 让初始访问凭据进入过期状态，验证刷新不会复活旧访问凭据
        jdbc.update("update auth_session set expires_at=date_sub(utc_timestamp(3), interval 5 minute) where user_id=? and revoked=false", user.getId());
        Resp expiredAccess = call(get("/api/auth/me").header("Authorization", "Bearer " + initialAccess));
        assertThat(expiredAccess.status()).isEqualTo(401);
        assertThat(expiredAccess.data().path("user").isMissingNode() || expiredAccess.data().path("user").isNull()).isTrue();

        Resp refreshed = call(post("/api/auth/refresh").header("Authorization", "Bearer " + refresh));
        assertThat(refreshed.status()).isEqualTo(200);
        String newRefresh = refreshed.data().path("refreshToken").asText();
        String newAccess = refreshed.data().path("token").asText();
        assertThat(newAccess).isNotBlank().isNotEqualTo(initialAccess);
        assertThat(newRefresh).isEqualTo(refresh);
        Resp oldAccessAfterRefresh = call(get("/api/auth/me").header("Authorization", "Bearer " + initialAccess));
        assertThat(oldAccessAfterRefresh.status()).isEqualTo(401);
        assertThat(oldAccessAfterRefresh.data().path("user").isMissingNode() || oldAccessAfterRefresh.data().path("user").isNull()).isTrue();
        Resp meAfterRefresh = call(get("/api/auth/me").header("Authorization", "Bearer " + newAccess));
        assertThat(meAfterRefresh.status()).isEqualTo(200);
        assertThat(meAfterRefresh.data().path("user").path("userId").asLong()).isEqualTo(user.getId());

        // 同一刷新凭据可继续刷新，refreshToken 保持同值
        Resp refreshedAgain = call(post("/api/auth/refresh").header("Authorization", "Bearer " + refresh));
        assertThat(refreshedAgain.status()).isEqualTo(200);
        assertThat(refreshedAgain.data().path("refreshToken").asText()).isEqualTo(refresh);
        String secondAccess = refreshedAgain.data().path("token").asText();
        assertThat(secondAccess).isNotBlank().isNotEqualTo(initialAccess).isNotEqualTo(newAccess);
        Resp meAfterSecondRefresh = call(get("/api/auth/me").header("Authorization", "Bearer " + secondAccess));
        assertThat(meAfterSecondRefresh.status()).isEqualTo(200);
        assertThat(meAfterSecondRefresh.data().path("user").path("userId").asLong()).isEqualTo(user.getId());

        // 并发刷新：两个请求都应成功，均返回同值 refreshToken 与各自可用的新访问令牌
        java.util.Set<String> issuedTokens = new java.util.LinkedHashSet<>();
        issuedTokens.add(initialAccess);
        issuedTokens.add(newAccess);
        issuedTokens.add(secondAccess);
        ExecutorService pool = Executors.newFixedThreadPool(2);
        java.util.concurrent.CountDownLatch startGate = new java.util.concurrent.CountDownLatch(1);
        try {
            List<Future<Resp>> futures = new ArrayList<>();
            for (int i = 0; i < 2; i++) {
                futures.add(pool.submit(() -> {
                    startGate.await();
                    return call(post("/api/auth/refresh").header("Authorization", "Bearer " + refresh));
                }));
            }
            startGate.countDown();
            for (Future<Resp> f : futures) {
                Resp r = f.get();
                assertThat(r.status()).isEqualTo(200);
                assertThat(r.data().path("refreshToken").asText()).isEqualTo(refresh);
                String concurrentToken = r.data().path("token").asText();
                assertThat(concurrentToken).isNotBlank();
                assertThat(issuedTokens.add(concurrentToken)).isTrue();
                Resp me = call(get("/api/auth/me").header("Authorization", "Bearer " + concurrentToken));
                assertThat(me.status()).isEqualTo(200);
                assertThat(me.data().path("user").path("userId").asLong()).isEqualTo(user.getId());
            }
        } finally {
            pool.shutdownNow();
        }

        // 退出后同一刷新凭据下的全部访问记录与刷新凭据均失效
        Resp logout = call(post("/api/auth/logout").header("Authorization", "Bearer " + newAccess));
        assertThat(logout.status()).isEqualTo(200);
        for (String issued : issuedTokens) {
            Resp me = call(get("/api/auth/me").header("Authorization", "Bearer " + issued));
            assertThat(me.status()).isEqualTo(401);
            assertThat(me.data().path("user").isMissingNode() || me.data().path("user").isNull()).isTrue();
        }
        Resp refreshAfterLogout = call(post("/api/auth/refresh").header("Authorization", "Bearer " + refresh));
        assertThat(refreshAfterLogout.status()).isEqualTo(401);
        assertThat(refreshAfterLogout.data().path("token").asText()).isBlank();
    }

    @Test
    @DisplayName("AUTH-11 停用与角色降级后的已有会话失效")
    void auth11DisabledOrRoleChanged() throws Exception {
        User disabled = makeUser("sec_auth11d", Position.STAFF);
        Resp dlogin = login(disabled.getUsername(), PASSWORD, nextSource());
        String dtoken = token(dlogin);
        String drefresh = dlogin.data().path("refreshToken").asText();
        jdbc.update("update app_user set status='DISABLED' where user_id=?", disabled.getId());
        assertThat(call(get("/api/auth/me").header("Authorization", "Bearer " + dtoken)).status()).isEqualTo(401);
        assertThat(call(post("/api/auth/refresh").header("Authorization", "Bearer " + drefresh)).status()).isEqualTo(401);

        User admin = makeUser("sec_auth11a", Position.ADMIN);
        Resp alogin = adminLogin(admin.getUsername(), PASSWORD, nextSource());
        String atoken = token(alogin);
        assertThat(call(get("/api/admin/auth/me").header("Authorization", "Bearer " + atoken)).status()).isEqualTo(200);
        jdbc.update("update app_user set position_name='员工' where user_id=?", admin.getId());
        Resp demoted = call(get("/api/users").header("Authorization", "Bearer " + atoken));
        assertThat(demoted.status()).isIn(401, 403);
        assertThat(demoted.data().path("items").isMissingNode() || demoted.data().path("items").isNull()).isTrue();
        assertThat(demoted.text()).doesNotContain(admin.getUsername());
    }

    @Test
    @DisplayName("AUTH-12 改密重认证、旧口令失效与非授权重置拒绝")
    void auth12PasswordChangeAndReset() throws Exception {
        User user = makeUser("sec_auth12", Position.STAFF);
        Resp login = login(user.getUsername(), PASSWORD, nextSource());
        String token = token(login);
        String refresh = login.data().path("refreshToken").asText();
        String newPassword = "Sec-new-password-654321";
        Resp wrong = call(put("/api/profile/password").header("Authorization", "Bearer " + token)
                .contentType(MediaType.APPLICATION_JSON)
                .content(json.writeValueAsString(Map.of("currentPassword", "wrong-current", "newPassword", newPassword))));
        assertThat(wrong.status()).isEqualTo(401);
        assertThat(login(user.getUsername(), PASSWORD, nextSource()).status()).isEqualTo(200);
        Resp missingCurrent = call(put("/api/profile/password").header("Authorization", "Bearer " + token)
                .contentType(MediaType.APPLICATION_JSON)
                .content(json.writeValueAsString(Map.of("newPassword", newPassword))));
        assertThat(missingCurrent.status()).isIn(400, 401);
        assertThat(login(user.getUsername(), PASSWORD, nextSource()).status()).isEqualTo(200);
        Resp ok = call(put("/api/profile/password").header("Authorization", "Bearer " + token)
                .contentType(MediaType.APPLICATION_JSON)
                .content(json.writeValueAsString(Map.of("currentPassword", PASSWORD, "newPassword", newPassword))));
        assertThat(ok.status()).isEqualTo(200);
        assertThat(login(user.getUsername(), PASSWORD, nextSource()).status()).isEqualTo(401);
        Resp newLogin = login(user.getUsername(), newPassword, nextSource());
        assertThat(newLogin.status()).isEqualTo(200);
        assertThat(call(get("/api/auth/me").header("Authorization", "Bearer " + token)).status()).isEqualTo(401);
        assertThat(call(post("/api/auth/refresh").header("Authorization", "Bearer " + refresh)).status()).isEqualTo(401);

        User other = makeUser("sec_auth12o", Position.STAFF);
        String otherToken = token(login(other.getUsername(), PASSWORD, nextSource()));
        String targetHash = jdbc.queryForObject("select password_hash from app_user where user_id=?", String.class, user.getId());
        long beforeAudit = jdbc.queryForObject("select count(*) from business_audit_log where action_code='USER_PASSWORD_RESET' and target_id=?", Long.class, user.getId());
        Resp reset = call(post("/api/users/" + user.getId() + "/password-reset").header("Authorization", "Bearer " + otherToken));
        assertThat(reset.status()).isEqualTo(403);
        assertThat(jdbc.queryForObject("select password_hash from app_user where user_id=?", String.class, user.getId())).isEqualTo(targetHash);
        long afterAudit = jdbc.queryForObject("select count(*) from business_audit_log where action_code='USER_PASSWORD_RESET' and target_id=? and success=true", Long.class, user.getId());
        assertThat(afterAudit).isEqualTo(beforeAudit);

        User admin = makeUser("sec_auth12adm", Position.ADMIN);
        String adminToken = token(adminLogin(admin.getUsername(), PASSWORD, nextSource()));
        Resp adminReset = call(post("/api/users/" + user.getId() + "/password-reset").header("Authorization", "Bearer " + adminToken));
        assertThat(adminReset.status()).isEqualTo(200);
        String delivered = adminReset.data().path("initialPassword").asText();
        if (delivered.isBlank()) delivered = adminReset.data().path("password").asText();
        assertThat(delivered).isNotBlank();
        assertThat(login(user.getUsername(), delivered, nextSource()).status()).isEqualTo(200);
        assertThat(jdbc.queryForObject("select count(*) from business_audit_log where action_code='USER_PASSWORD_RESET' and target_id=? and success=true", Long.class, user.getId())).isEqualTo(beforeAudit + 1);
    }

    @Test
    @DisplayName("AUTH-13 管理员初始化入口一次性与非授权拒绝")
    void auth13AdminSetup() throws Exception {
        Boolean wasCompleted = jdbc.queryForObject("select completed_at is not null from admin_setup where id=1", Boolean.class);
        User existingAdmin = makeUser("sec_setupadm", Position.ADMIN);
        String hashBefore = jdbc.queryForObject("select password_hash from app_user where user_id=?", String.class, existingAdmin.getId());
        long adminsBefore = jdbc.queryForObject("select count(*) from app_user where position_name='管理员'", Long.class);
        jdbc.update("update admin_setup set completed_at=coalesce(completed_at, utc_timestamp(3)) where id=1");
        try {
            String uname = "sec_setup_" + UUID.randomUUID().toString().substring(0, 8);
            String body = json.writeValueAsString(Map.of("username", uname, "realName", "安全管理员",
                    "password", "Sec-admin-123456", "email", "", "phone", "", "setupCode", "wrong-code"));
            Resp wrong = call(post("/api/admin/auth/setup").contentType(MediaType.APPLICATION_JSON).content(body)
                    .header("X-Forwarded-For", nextSource()));
            assertThat(wrong.status()).isIn(403, 409);
            assertThat(wrong.text()).doesNotContain("yuyebuhuiting_012");
            String validBody = json.writeValueAsString(Map.of("username", uname, "realName", "安全管理员",
                    "password", "Sec-admin-123456", "email", "", "phone", "", "setupCode", "yuyebuhuiting_012"));
            // 未认证请求与携带员工令牌的请求都不能在初始化完成后重建管理员
            User employee = makeUser("sec_setuptemp", Position.STAFF);
            String employeeToken = token(login(employee.getUsername(), PASSWORD, nextSource()));
            for (String auth : new String[]{null, "Bearer " + employeeToken, "Bearer invalid-token"}) {
                var req = post("/api/admin/auth/setup").contentType(MediaType.APPLICATION_JSON).content(validBody)
                        .header("X-Forwarded-For", nextSource());
                if (auth != null) req = req.header("Authorization", auth);
                Resp repeat = call(req);
                assertThat(repeat.status()).isEqualTo(409);
                assertThat(repeat.text()).doesNotContain("yuyebuhuiting_012");
            }
            assertThat(jdbc.queryForObject("select count(*) from app_user where username=?", Long.class, uname)).isZero();
            assertThat(jdbc.queryForObject("select count(*) from app_user where position_name='管理员'", Long.class)).isEqualTo(adminsBefore);
            assertThat(jdbc.queryForObject("select password_hash from app_user where user_id=?", String.class, existingAdmin.getId())).isEqualTo(hashBefore);
            assertThat(jdbc.queryForObject("select position_name from app_user where user_id=?", String.class, existingAdmin.getId())).isEqualTo("管理员");
        } finally {
            jdbc.update("update admin_setup set completed_at=null where id=1");
            if (Boolean.TRUE.equals(wasCompleted)) jdbc.update("update admin_setup set completed_at=utc_timestamp(3) where id=1");
        }
    }
}