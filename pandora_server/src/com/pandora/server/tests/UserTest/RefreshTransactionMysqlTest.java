package com.pandora.server.tests.UserTest;


import com.pandora.server.tests.shared.TestDatabaseFixtures;
import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.schema.AuthChannel;
import com.pandora.server.schema.Position;
import com.pandora.server.schema.User;
import com.pandora.server.services.AuthService;
import com.pandora.server.services.AuthSessionService;
import com.pandora.server.services.shared.BusinessException;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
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

import java.sql.Timestamp;
import java.time.Clock;
import java.time.Instant;
import java.time.ZoneOffset;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;
import com.pandora.server.services.UserService;

/** No test-level transaction: assertions observe committed state after service proxies return. */
@SpringBootTest(properties = {"spring.config.import=", "pandora.auth.session-seconds=60",
        "pandora.ai.base-url=", "pandora.ai.api-key=", "pandora.ai.model="})
@ActiveProfiles("test")
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
@Import(RefreshTransactionMysqlTest.FixedClock.class)
public class RefreshTransactionMysqlTest {
    private static final Instant NOW = Instant.parse("2026-11-17T00:00:00Z");
    @Autowired AuthService auth;
    @Autowired AuthSessionService sessions;
    @Autowired UserRepository users;
    @Autowired JdbcTemplate jdbc;
    private Long userId;

    @TestConfiguration(proxyBeanMethods = false)
    static class FixedClock {
        @Bean @Primary Clock refreshContractClock() { return Clock.fixed(NOW, ZoneOffset.UTC); }
    }

    @BeforeEach void setup() {
        TestDatabaseFixtures.requireIsolatedDatabase(jdbc);
        User user = new User("refresh_contract_" + UUID.randomUUID(), "Refresh contract", Position.STAFF);
        userId = users.saveWithPassword(user, "valid-password-8").getId();
    }

    @AfterEach void cleanup() {
        if (userId != null) {
            jdbc.update("delete from auth_session where user_id=?", userId);
            jdbc.update("delete from app_user where user_id=?", userId);
        }
    }

    @Test void normalRefreshPersistsFamilyAcrossTransactions() {
        var original = sessions.issue(userId, AuthChannel.FIELD);
        var refreshed = auth.refresh("Bearer " + original.refreshToken());
        assertNotEquals(original.token(), refreshed.token());
        assertEquals(original.refreshToken(), refreshed.refreshToken());
        assertEquals(userId, refreshed.user().userId());
        assertEquals(2L, jdbc.queryForObject("select count(*) from auth_session where user_id=?", Long.class, userId));
        assertEquals(1L, jdbc.queryForObject("select count(distinct refresh_digest) from auth_session where user_id=?", Long.class, userId));
        assertTrue(sessions.resolve("Bearer " + refreshed.token()).isPresent());
        assertEquals(0L, jdbc.queryForObject("select count(*) from auth_session where user_id=? and (token_digest=? or refresh_digest=?)",
                Long.class, userId, refreshed.token(), refreshed.refreshToken()));
    }

    @Test void expiredAccessStillRefreshesAtBoundary() {
        var original = sessions.issue(userId, AuthChannel.FIELD);
        String digest = AuthSessionService.digest(original.token());
        jdbc.update("update auth_session set expires_at=? where token_digest=?", Timestamp.from(NOW), digest);
        assertTrue(sessions.resolve("Bearer " + original.token()).isEmpty());
        var refreshed = auth.refresh("Bearer " + original.refreshToken());
        assertEquals(NOW.plusSeconds(60), refreshed.expiresAt());
        assertTrue(sessions.resolve("Bearer " + refreshed.token()).isPresent());
        assertTrue(sessions.resolve("Bearer " + original.token()).isEmpty());
        assertEquals(NOW, jdbc.queryForObject("select expires_at from auth_session where token_digest=?", Timestamp.class, digest).toInstant());
    }

    @Test void disabledRefreshRevokesFamilyPersistently() {
        var original = sessions.issue(userId, AuthChannel.FIELD);
        long otherUserId = users.saveWithPassword(
                new User("refresh_witness_" + UUID.randomUUID(), "Refresh witness", Position.STAFF),
                "valid-password-8").getId();
        try {
            var witness = sessions.issue(otherUserId, AuthChannel.FIELD);

            // Deliberately test refresh's defensive contract, not UserService.disable's separate cleanup.
            jdbc.update("update app_user set status='DISABLED' where user_id=?", userId);
            BusinessException failure = assertThrows(BusinessException.class,
                    () -> auth.refresh("Bearer " + original.refreshToken()));
            assertEquals("UNAUTHENTICATED", failure.code());
            assertEquals(401, failure.status());
            assertEquals(0L, jdbc.queryForObject("select count(*) from auth_session where user_id=? and revoked=false", Long.class, userId),
                    "refresh promises to revoke a disabled account's sessions; revocation must survive the rejected request transaction");
            assertTrue(sessions.resolve("Bearer " + witness.token()).isPresent(),
                    "defensive revocation must not affect unrelated users");
            assertTrue(sessions.resolve("Bearer " + original.token()).isEmpty());

            // Re-enabling the account must not revive the rejected refresh family.
            jdbc.update("update app_user set status='ENABLED' where user_id=?", userId);
            BusinessException repeated = assertThrows(BusinessException.class,
                    () -> auth.refresh("Bearer " + original.refreshToken()));
            assertEquals("UNAUTHENTICATED", repeated.code());
            assertEquals(401, repeated.status());
            assertEquals(0L, jdbc.queryForObject(
                    "select count(*) from auth_session where user_id=? and revoked=false",
                    Long.class, userId));
        } finally {
            jdbc.update("delete from auth_session where user_id=?", otherUserId);
            jdbc.update("delete from app_user where user_id=?", otherUserId);
        }
    }
}
