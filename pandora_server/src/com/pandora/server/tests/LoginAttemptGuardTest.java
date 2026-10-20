package com.pandora.server.tests;

import com.pandora.server.services.LoginAttemptGuard;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.time.Duration;

import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

/** 登录频控：账号/来源双维度、有效期、恢复上限与成功清理边界。 */
class LoginAttemptGuardTest {

    private final MutableClock clock = MutableClock.utc("2026-10-18T00:00:00Z");

    @Test
    @DisplayName("账号阈值触发防护，到期自动恢复")
    void accountLockExpires() {
        LoginAttemptGuard guard = new LoginAttemptGuard(clock, 2, 10, 60, 10, 30);

        assertFalse(guard.recordFailure("alice", "198.51.100.1"));
        assertTrue(guard.recordFailure("alice", "198.51.100.1"));
        assertTrue(guard.guardFor("alice", "198.51.100.1").isPresent());
        // 已在防护中也计入失败，但不重复报告「首次触发」。
        assertFalse(guard.recordFailure("alice", "198.51.100.1"));

        clock.advance(Duration.ofSeconds(11));
        assertTrue(guard.guardFor("alice", "198.51.100.1").isEmpty());
    }

    @Test
    @DisplayName("来源维度跨账号生效，且成功登录不清来源计数")
    void sourceLockAcrossAccountsAndSuccessDoesNotClearIt() {
        LoginAttemptGuard guard = new LoginAttemptGuard(clock, 10, 2, 60, 10, 30);

        guard.recordFailure("alice", "203.0.113.7");
        guard.recordFailure("bob", "203.0.113.7");
        assertTrue(guard.guardFor("alice", "203.0.113.7").isPresent());

        guard.recordSuccess("alice");
        // 账号计数被清，但来源维度仍处于防护。
        assertTrue(guard.guardFor("alice", "203.0.113.7").isPresent());
        assertTrue(guard.guardFor("bob", "203.0.113.7").isPresent());
    }

    @Test
    @DisplayName("重复触发延长防护但有上限，到点恢复")
    void repeatedTriggersHaveRecoveryCap() {
        LoginAttemptGuard guard = new LoginAttemptGuard(clock, 1, 10, 600, 10, 15);
        guard.recordFailure("alice", "source");
        assertTrue(guard.guardFor("alice", "source").isPresent());

        // 第一次防护尚未到期时再次失败：最多延长到首次触发后 15 秒。
        clock.advance(Duration.ofSeconds(8));
        guard.recordFailure("alice", "source");
        clock.advance(Duration.ofSeconds(8));
        assertTrue(guard.guardFor("alice", "source").isEmpty());
    }

    @Test
    @DisplayName("账号维度区分大小写：Admin 的失败不锁 admin")
    void accountBucketsAreCaseSensitive() {
        LoginAttemptGuard guard = new LoginAttemptGuard(clock, 2, 50, 60, 10, 30);

        guard.recordFailure("Admin", "198.51.100.20");
        guard.recordFailure("Admin", "198.51.100.20");

        assertTrue(guard.guardFor("Admin", "198.51.100.20").isPresent());
        assertFalse(guard.guardFor("admin", "198.51.100.20").isPresent());
    }

    @Test
    @DisplayName("成功只清原字符账号桶，不清另一个大小写账号")
    void successClearsOnlyExactCaseAccountBucket() {
        LoginAttemptGuard guard = new LoginAttemptGuard(clock, 2, 50, 60, 10, 30);

        guard.recordFailure("Admin", "198.51.100.21");
        guard.recordFailure("admin", "198.51.100.21");
        guard.recordSuccess("Admin");
        guard.recordFailure("admin", "198.51.100.21");

        assertTrue(guard.guardFor("admin", "198.51.100.21").isPresent());
        assertFalse(guard.guardFor("Admin", "198.51.100.21").isPresent());
    }

    @Test
    @DisplayName("来源维度仍共享：Admin/admin 的失败按同一来源累计")
    void sourceBucketIsStillSharedAcrossCaseVariants() {
        LoginAttemptGuard guard = new LoginAttemptGuard(clock, 50, 2, 60, 10, 30);

        guard.recordFailure("Admin", "203.0.113.77");
        guard.recordFailure("admin", "203.0.113.77");

        assertTrue(guard.guardFor("Admin", "203.0.113.77").isPresent());
        assertTrue(guard.guardFor("admin", "203.0.113.77").isPresent());
    }
}
