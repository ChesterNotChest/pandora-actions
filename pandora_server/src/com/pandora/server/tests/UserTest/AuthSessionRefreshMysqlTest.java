package com.pandora.server.tests.UserTest;
import com.pandora.server.repositories.UserRepository.AuthSessionRepository;
import com.pandora.server.repositories.UserRepository.UserRepository;



import com.pandora.server.tests.shared.MutableClock;

import com.pandora.server.schema.AuthChannel;
import com.pandora.server.schema.AuthSession;
import com.pandora.server.services.AuthSessionService;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.context.annotation.Primary;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;

import java.time.Clock;
import java.time.Duration;
import java.util.ArrayList;
import java.util.List;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/** 生产刷新仓储与真实事务路径：刷新、家族撤销与历史会话。 */
@SpringBootTest(properties = "pandora.auth.session-seconds=60")
@ActiveProfiles("test")
@Import(AuthSessionRefreshMysqlTest.ClockConfig.class)
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
public class AuthSessionRefreshMysqlTest {

    private static final MutableClock CLOCK =
            MutableClock.utc("2026-11-17T00:00:00Z");

    @TestConfiguration(proxyBeanMethods = false)
    static class ClockConfig {
        @Bean
        @Primary
        Clock testClock() {
            return CLOCK;
        }
    }

    @Autowired
    private AuthSessionService sessions;
    @Autowired
    private AuthSessionRepository sessionRepository;
    @Autowired
    private JdbcTemplate jdbc;

    private final List<Long> userIds = new ArrayList<>();

    @AfterEach
    void removeSessions() {
        for (long userId : userIds) {
            jdbc.update("delete from auth_session where user_id=?", userId);
        }
    }

    private long nextUserId() {
        long userId = jdbc.queryForObject(
                "select coalesce(max(user_id),0)+1 from auth_session", Long.class);
        userIds.add(userId);
        return userId;
    }

    @Test
    @DisplayName("真实刷新仓储：访问凭据过期后刷新成功，撤销后整族不可刷新")
    void refreshUsesDatabaseRefreshIndexAndRevokesFamily() {
        long userId = nextUserId();
        AuthSessionService.IssuedSession initial = sessions.issue(userId, AuthChannel.FIELD);
        assertNotNull(initial.refreshToken());
        String oldAccess = "Bearer " + initial.token();
        String refresh = "Bearer " + initial.refreshToken();
        assertTrue(sessions.resolve(oldAccess).isPresent());

        CLOCK.advance(Duration.ofSeconds(61));
        assertTrue(sessions.resolve(oldAccess).isEmpty());

        AuthSessionService.IssuedSession refreshed = sessions.refresh(refresh).orElseThrow();
        assertNotEquals(initial.token(), refreshed.token());
        assertEquals(initial.refreshToken(), refreshed.refreshToken());
        assertTrue(sessions.resolve("Bearer " + refreshed.token()).isPresent());
        assertTrue(sessions.resolve(oldAccess).isEmpty(), "刷新不得复活旧访问凭据");

        assertEquals(2, jdbc.queryForObject(
                "select count(*) from auth_session where user_id=?", Integer.class, userId));
        assertEquals(1, jdbc.queryForObject(
                "select count(distinct refresh_digest) from auth_session where user_id=?",
                Integer.class, userId));

        assertTrue(sessions.revoke("Bearer " + refreshed.token()));
        assertTrue(sessions.refresh(refresh).isEmpty());
        assertEquals(0, jdbc.queryForObject(
                "select count(*) from auth_session where user_id=? and revoked=false",
                Integer.class, userId));
    }

    @Test
    @DisplayName("真实刷新仓储：按用户撤销全部会话后刷新被拒")
    void revokeAllOfUsesDatabaseAndRejectsRefresh() {
        long userId = nextUserId();
        AuthSessionService.IssuedSession initial = sessions.issue(userId, AuthChannel.FIELD);

        sessions.revokeAllOf(userId);

        assertTrue(sessions.refresh("Bearer " + initial.refreshToken()).isEmpty());
        assertEquals(0, jdbc.queryForObject(
                "select count(*) from auth_session where user_id=? and revoked=false",
                Integer.class, userId));
    }

    @Test
    @DisplayName("真实刷新仓储：管理端与历史无刷新摘要会话不可刷新")
    void adminAndLegacySessionsCannotRefresh() {
        long adminId = nextUserId();
        AuthSessionService.IssuedSession admin = sessions.issue(adminId, AuthChannel.ADMIN);
        assertNull(admin.refreshToken());
        assertTrue(sessions.refresh("Bearer " + admin.token()).isEmpty());

        long legacyId = nextUserId();
        String legacyToken = "legacy-refresh-" + "z".repeat(28);
        AuthSession legacy = new AuthSession(
                AuthSessionService.digest(legacyToken), legacyId, AuthChannel.FIELD,
                CLOCK.instant(), CLOCK.instant().plusSeconds(60));
        sessionRepository.save(legacy);
        assertTrue(sessions.resolve("Bearer " + legacyToken).isPresent());
        assertTrue(sessions.refresh("Bearer " + legacyToken).isEmpty());

        CLOCK.advance(Duration.ofSeconds(61));
        assertTrue(sessions.resolve("Bearer " + legacyToken).isEmpty());
    }
}
