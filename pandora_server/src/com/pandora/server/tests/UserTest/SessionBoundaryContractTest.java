package com.pandora.server.tests.UserTest;


import com.pandora.server.tests.shared.MutableClock;
import com.pandora.server.schema.AuthChannel;
import com.pandora.server.services.AuthSessionService;
import org.junit.jupiter.api.Test;

import java.time.Duration;

import static org.junit.jupiter.api.Assertions.*;

/** Real service and stateful repository; independent tests for exact expiry and revocation. */
public class SessionBoundaryContractTest {
    private final InMemoryAuthSessionRepository repository = new InMemoryAuthSessionRepository();
    private final MutableClock clock = MutableClock.utc("2026-11-17T00:00:00Z");
    private final AuthSessionService sessions = new AuthSessionService(repository, clock, 60);

    @Test void resolveNormal() {
        var issued = sessions.issue(7L, AuthChannel.ADMIN);
        assertEquals(7L, sessions.resolve("Bearer " + issued.token()).orElseThrow().getUserId());
    }

    @Test void resolveOneMillisecondBeforeExpiry() {
        var issued = sessions.issue(7L, AuthChannel.ADMIN);
        clock.advance(Duration.ofMillis(59_999));
        assertTrue(sessions.resolve("Bearer " + issued.token()).isPresent());
        assertEquals(issued.session().getExpiresAt(), clock.instant().plusMillis(1));
    }

    @Test void resolveExactlyAtExpiry() {
        var issued = sessions.issue(7L, AuthChannel.ADMIN);
        clock.advance(Duration.ofSeconds(60));
        assertTrue(sessions.resolve("Bearer " + issued.token()).isEmpty());
        clock.advance(Duration.ofMillis(1));
        assertTrue(sessions.resolve("Bearer " + issued.token()).isEmpty());
        assertFalse(issued.session().isRevoked(), "expiration must not mutate the stored session");
        assertEquals(1, repository.size());
    }

    @Test void resolveMalformedHeader() {
        var issued = sessions.issue(7L, AuthChannel.ADMIN);
        assertTrue(sessions.resolve("Basic " + issued.token()).isEmpty());
        assertTrue(sessions.resolve("Bearer " + "a".repeat(42)).isEmpty());
        assertTrue(sessions.resolve("Bearer " + "!".repeat(43)).isEmpty());
        assertTrue(sessions.resolve(null).isEmpty());
        assertEquals(1, repository.size());
    }

    @Test void refreshNormal() {
        var original = sessions.issue(7L, AuthChannel.FIELD);
        var refreshed = sessions.refresh("Bearer " + original.refreshToken()).orElseThrow();
        assertNotEquals(original.token(), refreshed.token());
        assertEquals(original.refreshToken(), refreshed.refreshToken());
        assertEquals(7L, refreshed.session().getUserId());
        assertTrue(sessions.resolve("Bearer " + refreshed.token()).isPresent());
    }

    @Test void refreshAfterAccessExpiry() {
        var original = sessions.issue(7L, AuthChannel.FIELD);
        var oldExpiry = original.session().getExpiresAt();
        clock.advance(Duration.ofSeconds(60));
        var refreshed = sessions.refresh("Bearer " + original.refreshToken()).orElseThrow();
        assertTrue(sessions.resolve("Bearer " + original.token()).isEmpty());
        assertTrue(sessions.resolve("Bearer " + refreshed.token()).isPresent());
        assertEquals(oldExpiry, original.session().getExpiresAt());
        assertEquals(clock.instant().plusSeconds(60), refreshed.session().getExpiresAt());
    }

    @Test void refreshRevokedFamily() {
        var original = sessions.issue(7L, AuthChannel.FIELD);
        var refreshed = sessions.refresh("Bearer " + original.refreshToken()).orElseThrow();
        assertTrue(sessions.revoke("Bearer " + refreshed.token()));
        assertTrue(sessions.refresh("Bearer " + original.refreshToken()).isEmpty());
        assertTrue(sessions.resolve("Bearer " + original.token()).isEmpty());
        assertTrue(sessions.resolve("Bearer " + refreshed.token()).isEmpty());
        assertEquals(2, repository.size(), "rejected refresh must not insert another access token");
    }

    @Test void revokeNormal() {
        var issued = sessions.issue(7L, AuthChannel.ADMIN);
        assertTrue(sessions.revoke("Bearer " + issued.token()));
        assertTrue(issued.session().isRevoked());
        assertTrue(sessions.resolve("Bearer " + issued.token()).isEmpty());
    }

    @Test void revokeRepeated() {
        var issued = sessions.issue(7L, AuthChannel.ADMIN);
        assertTrue(sessions.revoke("Bearer " + issued.token()));
        assertFalse(sessions.revoke("Bearer " + issued.token()));
        assertTrue(issued.session().isRevoked());
        assertEquals(1, repository.size());
    }

    @Test void revokeMalformed() {
        var issued = sessions.issue(7L, AuthChannel.ADMIN);
        assertFalse(sessions.revoke("Basic " + issued.token()));
        assertFalse(sessions.revoke(null));
        assertTrue(sessions.resolve("Bearer " + issued.token()).isPresent());
    }

    @Test void revokeAllNormal() {
        var field = sessions.issue(7L, AuthChannel.FIELD);
        var admin = sessions.issue(7L, AuthChannel.ADMIN);
        var other = sessions.issue(8L, AuthChannel.ADMIN);
        sessions.revokeAllOf(7L);
        assertTrue(sessions.resolve("Bearer " + field.token()).isEmpty());
        assertTrue(sessions.resolve("Bearer " + admin.token()).isEmpty());
        assertTrue(sessions.resolve("Bearer " + other.token()).isPresent());
    }

    @Test void revokeAllEmpty() {
        assertDoesNotThrow(() -> sessions.revokeAllOf(7L));
        assertEquals(0, repository.size());
    }

    @Test void revokeAllUnrelatedUser() {
        var issued = sessions.issue(7L, AuthChannel.FIELD);
        sessions.revokeAllOf(-1L);
        assertTrue(sessions.resolve("Bearer " + issued.token()).isPresent());
        assertFalse(issued.session().isRevoked());
        assertEquals(1, repository.size());
    }
}
