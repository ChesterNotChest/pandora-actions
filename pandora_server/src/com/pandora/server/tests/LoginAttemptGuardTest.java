package com.pandora.server.tests;

import com.pandora.server.services.LoginAttemptGuard;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.time.Duration;

import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 登录失败频控与防护。
 *
 * <p>重点不是「能不能挡住」，而是规格里那几条容易被做坏的边界：
 * 两个维度都要计数、防护期内正确凭据也不放行（由调用顺序保证）、
 * 到期自动恢复、重复触发延长但有上限。
 *
 * <p>用例里刻意<b>换着来源提交</b>或<b>换着账号提交</b>，好让每个断言只考
 * 一个维度；两个维度同时触发时，先到的那一个会把另一个的效果盖住。
 */
class LoginAttemptGuardTest {

    private final MutableClock clock = new MutableClock();

    /** 账号维度 3 次、来源维度 3 次；窗口 60 秒、单次防护 30 秒、总上限 60 秒。 */
    private LoginAttemptGuard guard;

    @BeforeEach
    void setUp() {
        guard = new LoginAttemptGuard(clock, 3, 3, 60, 30, 60);
    }

    @Test
    @DisplayName("未达阈值不进入防护")
    void belowThresholdIsOpen() {
        guard.recordFailure("alice", "10.0.0.1");
        guard.recordFailure("alice", "10.0.0.2");

        assertFalse(guard.guardFor("alice", "10.0.0.3").isPresent());
    }

    @Test
    @DisplayName("账号维度达到阈值即进入防护：只影响这个账号")
    void accountThresholdTriggersGuard() {
        guard.recordFailure("alice", "10.0.0.1");
        guard.recordFailure("alice", "10.0.0.2");
        guard.recordFailure("alice", "10.0.0.3");

        assertTrue(guard.guardFor("alice", "10.0.0.4").isPresent());
        // 其他账号不受牵连。
        assertFalse(guard.guardFor("bob", "10.0.0.4").isPresent());
    }

    @Test
    @DisplayName("来源维度独立计数：一个来源横扫多个账号也会被挡")
    void sourceThresholdTriggersGuard() {
        guard.recordFailure("alice", "203.0.113.5");
        guard.recordFailure("bob", "203.0.113.5");
        guard.recordFailure("carol", "203.0.113.5");

        // 换一个从未失败过的账号，仍被该来源的防护挡住。
        assertTrue(guard.guardFor("dave", "203.0.113.5").isPresent());
        // 同一账号换来源则不受影响。
        assertFalse(guard.guardFor("dave", "198.51.100.7").isPresent());
    }

    @Test
    @DisplayName("防护有明确有效期：到期自动恢复，无需改库")
    void guardExpiresAutomatically() {
        guard.recordFailure("alice", "10.0.0.1");
        guard.recordFailure("alice", "10.0.0.2");
        guard.recordFailure("alice", "10.0.0.3");
        assertTrue(guard.guardFor("alice", "10.0.0.4").isPresent());

        clock.advance(Duration.ofSeconds(31));

        assertFalse(guard.guardFor("alice", "10.0.0.4").isPresent());
    }

    @Test
    @DisplayName("重复触发可延长，但不超过上限：不会滑向永久锁死")
    void repeatedTriggersAreCapped() {
        guard.recordFailure("alice", "10.0.0.1");
        guard.recordFailure("alice", "10.0.0.2");
        guard.recordFailure("alice", "10.0.0.3");
        assertTrue(guard.guardFor("alice", "10.0.0.4").isPresent());

        // 防护期内持续触发：每次都只想再延 30 秒。
        clock.advance(Duration.ofSeconds(10));
        guard.recordFailure("alice", "10.0.0.5");
        clock.advance(Duration.ofSeconds(10));
        guard.recordFailure("alice", "10.0.0.6");

        // 上限是首次进入防护后 60 秒，到点必须恢复。
        clock.advance(Duration.ofSeconds(41));
        assertFalse(guard.guardFor("alice", "10.0.0.7").isPresent());
    }

    @Test
    @DisplayName("成功登录清掉该账号的失败余数")
    void successClearsAccountCounter() {
        guard.recordFailure("alice", "10.0.0.1");
        guard.recordFailure("alice", "10.0.0.2");

        guard.recordSuccess("alice");
        guard.recordFailure("alice", "10.0.0.3");

        assertFalse(guard.guardFor("alice", "10.0.0.4").isPresent());
    }

    @Test
    @DisplayName("成功登录不清来源维度的计数：否则一个可用账号就能重置防线")
    void successDoesNotClearSourceCounter() {
        guard.recordFailure("alice", "203.0.113.5");
        guard.recordFailure("bob", "203.0.113.5");
        guard.recordFailure("carol", "203.0.113.5");

        guard.recordSuccess("alice");

        assertTrue(guard.guardFor("dave", "203.0.113.5").isPresent());
    }

    @Test
    @DisplayName("被挡下的尝试也计入失败：一直撞不能把窗口续在「没到阈值」")
    void rejectedAttemptsCountAsFailures() {
        guard.recordRejected("alice", "10.0.0.1");
        guard.recordRejected("alice", "10.0.0.2");
        guard.recordRejected("alice", "10.0.0.3");

        assertTrue(guard.guardFor("alice", "10.0.0.4").isPresent());
    }
}
