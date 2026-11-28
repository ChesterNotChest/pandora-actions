package com.pandora.server.tests.UserTest;


import com.pandora.server.tests.shared.MutableClock;
import com.pandora.server.schema.AuthChannel;
import com.pandora.server.schema.AuthSession;
import com.pandora.server.services.AuthSessionService;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.time.Duration;
import java.util.Optional;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/** 会话签发、摘要落库、绝对过期、刷新与撤销/全撤销。 */
public class AuthSessionServiceTest {

    private final InMemoryAuthSessionRepository repository = new InMemoryAuthSessionRepository();
    private final MutableClock clock = MutableClock.utc("2026-10-18T00:00:00Z");
    private final AuthSessionService sessions = new AuthSessionService(repository, clock, 60);

    @Test
    @DisplayName("最短有效 TTL 为一秒，签发沿用配置并保持用户与通道")
    void issueWithOneSecondAccessTtl() {
        AuthSessionService shortLived = new AuthSessionService(repository, clock, 1);
        var issued = shortLived.issue(8, AuthChannel.ADMIN);

        assertEquals(8L, issued.session().getUserId());
        assertEquals(AuthChannel.ADMIN, issued.session().getChannel());
        assertEquals(clock.instant().plusSeconds(1), issued.session().getExpiresAt());
        assertNull(issued.refreshToken());
        assertEquals(1, repository.size());
    }

    @Test
    @DisplayName("签发只存摘要；toString 不输出令牌")
    void issueStoresOnlyDigestAndRedacts() {
        AuthSessionService.IssuedSession issued = sessions.issue(7, AuthChannel.FIELD);

        assertEquals(43, issued.token().length());
        assertEquals(43, issued.refreshToken().length());
        assertNotEquals(issued.token(), issued.refreshToken());
        assertEquals(AuthSessionService.digest(issued.token()), issued.session().getTokenDigest());
        assertEquals(AuthSessionService.digest(issued.refreshToken()),
                issued.session().getRefreshDigest());
        assertFalse(repository.findById(issued.token()).isPresent());
        assertFalse(repository.findById(issued.refreshToken()).isPresent());
        assertTrue(repository.findById(AuthSessionService.digest(issued.token())).isPresent());
        assertFalse(issued.toString().contains(issued.token()));
        assertFalse(issued.toString().contains(issued.refreshToken()));
        assertTrue(issued.toString().contains("redacted"));
    }

    @Test
    @DisplayName("员工端访问凭据过期后可用刷新凭据换取新访问凭据")
    void refreshAfterExpiryIssuesNewAccessAndKeepsRefreshCredential() {
        AuthSessionService.IssuedSession initial = sessions.issue(7, AuthChannel.FIELD);
        String oldAccess = "Bearer " + initial.token();
        String refresh = "Bearer " + initial.refreshToken();
        assertTrue(sessions.resolve(oldAccess).isPresent());

        clock.advance(Duration.ofSeconds(61));
        assertTrue(sessions.resolve(oldAccess).isEmpty());

        AuthSessionService.IssuedSession refreshed = sessions.refresh(refresh).orElseThrow();
        assertNotEquals(initial.token(), refreshed.token());
        assertEquals(initial.refreshToken(), refreshed.refreshToken());
        assertEquals(AuthChannel.FIELD, refreshed.session().getChannel());
        assertEquals(initial.session().getRefreshDigest(),
                refreshed.session().getRefreshDigest());
        assertTrue(sessions.resolve("Bearer " + refreshed.token()).isPresent());
        assertFalse(repository.findById(refreshed.token()).isPresent());
        assertTrue(repository.findById(
                AuthSessionService.digest(refreshed.token())).isPresent());
        assertTrue(sessions.resolve(oldAccess).isEmpty(), "刷新不得复活旧访问凭据");
        assertTrue(sessions.resolve(refresh).isEmpty(), "刷新凭据不是访问凭据");
    }

    @Test
    @DisplayName("管理端没有刷新凭据，历史无刷新摘要会话可读但不可刷新")
    void adminAndLegacySessionsCannotRefresh() {
        AuthSessionService.IssuedSession admin = sessions.issue(7, AuthChannel.ADMIN);
        assertNull(admin.refreshToken());
        assertTrue(sessions.refresh("Bearer " + admin.token()).isEmpty());

        // 改造前签发的 FIELD 行：仍按原访问凭据到期时间可用，但没有刷新摘要。
        String legacyToken = "legacy-token-" + "x".repeat(30);
        AuthSession legacy = new AuthSession(
                AuthSessionService.digest(legacyToken), 8L, AuthChannel.FIELD,
                clock.instant(), clock.instant().plusSeconds(60));
        repository.save(legacy);
        assertTrue(sessions.resolve("Bearer " + legacyToken).isPresent());
        assertTrue(sessions.refresh("Bearer " + legacyToken).isEmpty());

        clock.advance(Duration.ofSeconds(61));
        assertTrue(sessions.resolve("Bearer " + legacyToken).isEmpty());
    }

    @Test
    @DisplayName("退出或全撤销后同族刷新凭据被拒")
    void revokedFamilyCannotRefresh() {
        AuthSessionService.IssuedSession first = sessions.issue(7, AuthChannel.FIELD);
        AuthSessionService.IssuedSession refreshed =
                sessions.refresh("Bearer " + first.refreshToken()).orElseThrow();
        assertTrue(sessions.revoke("Bearer " + refreshed.token()));
        assertTrue(sessions.refresh("Bearer " + first.refreshToken()).isEmpty());

        AuthSessionService.IssuedSession second = sessions.issue(8, AuthChannel.FIELD);
        sessions.revokeAllOf(8);
        assertTrue(sessions.refresh("Bearer " + second.refreshToken()).isEmpty());
    }

    @Test
    @DisplayName("刷新保存期间发生撤销：不返回可用凭据并补偿新记录")
    void revokeDuringRefreshDoesNotIssueUsableCredential() throws Exception {
        BlockingRepository blocking = new BlockingRepository();
        AuthSessionService service = new AuthSessionService(blocking, clock, 60);
        AuthSessionService.IssuedSession initial = service.issue(7, AuthChannel.FIELD);
        blocking.blockNextRefreshSave = true;
        ExecutorService pool = Executors.newSingleThreadExecutor();
        try {
            Future<Optional<AuthSessionService.IssuedSession>> refreshing = pool.submit(
                    () -> service.refresh("Bearer " + initial.refreshToken()));
            assertTrue(blocking.refreshSaveStarted.await(10, TimeUnit.SECONDS));
            assertTrue(service.revoke("Bearer " + initial.token()));
            blocking.allowRefreshSave.countDown();

            assertTrue(refreshing.get(10, TimeUnit.SECONDS).isEmpty());
            assertNotNull(blocking.lastSavedDigest);
            assertTrue(blocking.findById(blocking.lastSavedDigest).orElseThrow().isRevoked(),
                    "复查发现撤销后，刚签发的访问记录必须被撤回");
        } finally {
            blocking.allowRefreshSave.countDown();
            pool.shutdownNow();
        }
    }

    private static final class BlockingRepository extends InMemoryAuthSessionRepository {
        private volatile boolean blockNextRefreshSave;
        private final CountDownLatch refreshSaveStarted = new CountDownLatch(1);
        private final CountDownLatch allowRefreshSave = new CountDownLatch(1);
        private volatile String lastSavedDigest;

        @Override
        public AuthSession save(AuthSession session) {
            if (blockNextRefreshSave) {
                blockNextRefreshSave = false;
                lastSavedDigest = session.getTokenDigest();
                refreshSaveStarted.countDown();
                try {
                    if (!allowRefreshSave.await(10, TimeUnit.SECONDS)) {
                        throw new AssertionError("等待并发撤销超时");
                    }
                } catch (InterruptedException ex) {
                    Thread.currentThread().interrupt();
                    throw new AssertionError("等待并发撤销被中断", ex);
                }
            }
            return super.save(session);
        }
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
