package com.pandora.server.tests;

import com.pandora.server.schema.AuthChannel;
import com.pandora.server.services.AuthSessionService;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.time.Duration;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

/** 会话签发、摘要落库、绝对过期与撤销/全撤销。 */
class AuthSessionServiceTest {

    private final InMemoryAuthSessionRepository repository = new InMemoryAuthSessionRepository();
    private final MutableClock clock = MutableClock.utc("2026-10-18T00:00:00Z");
    private final AuthSessionService sessions = new AuthSessionService(repository, clock, 60);

    @Test
    @DisplayName("签发只存摘要；toString 不输出令牌")
    void issueStoresOnlyDigestAndRedacts() {
        AuthSessionService.IssuedSession issued = sessions.issue(7, AuthChannel.FIELD);

        assertEquals(43, issued.token().length());
        assertEquals(AuthSessionService.digest(issued.token()), issued.session().getTokenDigest());
        assertFalse(repository.findById(issued.token()).isPresent());
        assertTrue(repository.findById(AuthSessionService.digest(issued.token())).isPresent());
        assertFalse(issued.toString().contains(issued.token()));
        assertTrue(issued.toString().contains("redacted"));
    }

    @Test
    @DisplayName("解析只接受 Bearer 且未过期、未撤销")
    void resolveChecksBearerExpiryAndRevocation() {
        AuthSessionService.IssuedSession issued = sessions.issue(7, AuthChannel.ADMIN);
        String header = "Bearer " + issued.token();

        assertTrue(sessions.resolve(header).isPresent());
        assertTrue(sessions.resolve(issued.token()).isEmpty());
        assertTrue(sessions.resolve("Basic " + issued.token()).isEmpty());

        clock.advance(Duration.ofSeconds(61));
        assertTrue(sessions.resolve(header).isEmpty());

        AuthSessionService.IssuedSession fresh = sessions.issue(7, AuthChannel.FIELD);
        assertTrue(sessions.revoke("Bearer " + fresh.token()));
        assertTrue(sessions.resolve("Bearer " + fresh.token()).isEmpty());
        assertFalse(sessions.revoke("Bearer " + fresh.token()));
    }

    @Test
    @DisplayName("按用户撤销全部会话，不影响其他用户")
    void revokeAllOfOnlyTargetUser() {
        AuthSessionService.IssuedSession first = sessions.issue(1, AuthChannel.FIELD);
        AuthSessionService.IssuedSession second = sessions.issue(1, AuthChannel.ADMIN);
        AuthSessionService.IssuedSession other = sessions.issue(2, AuthChannel.FIELD);

        sessions.revokeAllOf(1);

        assertTrue(sessions.resolve("Bearer " + first.token()).isEmpty());
        assertTrue(sessions.resolve("Bearer " + second.token()).isEmpty());
        assertTrue(sessions.resolve("Bearer " + other.token()).isPresent());
    }
}
