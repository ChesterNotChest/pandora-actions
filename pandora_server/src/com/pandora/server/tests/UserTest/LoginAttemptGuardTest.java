package com.pandora.server.tests.UserTest;


import com.pandora.server.tests.shared.MutableClock;
import com.pandora.server.services.UserModule.LoginAttemptGuard;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.time.Duration;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

/** 登录频控：账号/来源双维度、有效期、恢复上限与成功清理边界。 */
public class LoginAttemptGuardTest {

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

        clock.advance(Duration.ofMillis(9_999));
        assertEquals(Duration.ofMillis(1), guard.guardFor("alice", "198.51.100.1").orElseThrow());
        clock.advance(Duration.ofMillis(1));
        assertTrue(guard.guardFor("alice", "198.51.100.1").isEmpty());
        clock.advance(Duration.ofMillis(1));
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
    @DisplayName("空账号或空来源不匹配任何防护桶")
    void blankKeysNeverReportAGuard() {
        LoginAttemptGuard guard = new LoginAttemptGuard(clock, 2, 2, 60, 10, 30);

        guard.recordFailure("alice", "203.0.113.90");
        guard.recordFailure("alice", "203.0.113.90");

        assertTrue(guard.guardFor("", "203.0.113.90").isPresent(), "空账号仍应看到来源锁");
        assertTrue(guard.guardFor(null, "203.0.113.90").isPresent(), "null 账号仍应看到来源锁");
        assertTrue(guard.guardFor("alice", " ").isPresent(), "空来源仍应看到账号锁");
        assertTrue(guard.guardFor("alice", null).isPresent(), "null 来源仍应看到账号锁");
        assertFalse(guard.guardFor("", " ").isPresent(), "两个空键都不命中任何桶");
        assertFalse(guard.guardFor(null, null).isPresent(), "两个 null 键都不命中任何桶");
    }

    @Test
    @DisplayName("成功清理传 null 账号是空操作，不清除其他账号的防护")
    void nullSuccessDoesNotClearAnyAccountBucket() {
        LoginAttemptGuard guard = new LoginAttemptGuard(clock, 2, 10, 60, 10, 30);

        guard.recordFailure("alice", "198.51.100.31");
        guard.recordFailure("alice", "198.51.100.31");
        guard.recordSuccess(null);
        guard.recordSuccess(" ");

        assertTrue(guard.guardFor("alice", "198.51.100.31").isPresent(),
                "null/空白账号不能清除 alice 的账号锁");
    }

    @Test
    @DisplayName("被拒绝的尝试继续计数并延长防护，但不超过恢复上限")
    void rejectedAttemptsKeepCountingAndExtendUntilRecoveryCap() {
        LoginAttemptGuard guard = new LoginAttemptGuard(clock, 1, 10, 60, 10, 30);

        guard.recordRejected("alice", "source");
        assertTrue(guard.guardFor("alice", "source").isPresent());
        assertEquals(Duration.ofSeconds(10), guard.guardFor("alice", "source").orElseThrow());

        clock.advance(Duration.ofSeconds(8));
        guard.recordRejected("alice", "source");
        assertEquals(Duration.ofSeconds(10), guard.guardFor("alice", "source").orElseThrow(),
                "再次被拒绝应重新计数并把防护延到当前 + 锁定时长");

        clock.advance(Duration.ofSeconds(12));
        assertTrue(guard.guardFor("alice", "source").isEmpty(),
                "延长后仍应在锁定时长结束、上限未到之前恢复");

        guard.recordRejected("alice", "source");
        clock.advance(Duration.ofSeconds(31));
        assertTrue(guard.guardFor("alice", "source").isEmpty(),
                "恢复上限之后不再延长");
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
