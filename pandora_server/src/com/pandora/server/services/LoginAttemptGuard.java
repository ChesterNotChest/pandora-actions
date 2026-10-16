package com.pandora.server.services;

import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

import java.time.Clock;
import java.time.Duration;
import java.util.Locale;
import java.util.Optional;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.ConcurrentMap;

/**
 * 登录失败频控与防护。
 *
 * <h2>两个维度一起算</h2>
 *
 * <p>只按账号计数挡不住「一个来源打很多账号」：每个账号只错一两次，
 * 谁都不到阈值。故同时按<b>账号</b>与<b>来源</b>各自计数，任一维度达到
 * 阈值即进入防护。
 *
 * <h2>防护不是锁账号</h2>
 *
 * <p>进入防护只意味着「这个来源 / 这个账号的尝试先停下来」，<b>账号状态
 * 与口令一动不动</b>。防护有明确有效期，到期自动恢复，不需要改库也不需要
 * 删数据。重复触发可以延长，但延长有上限（{@code max-lockout-seconds}），
 * 到上限后到期即恢复，不会滑向永久锁死。
 *
 * <h2>阈值不由调用方给</h2>
 *
 * <p>全部参数来自部署配置。请求体里没有任何一项能影响它们 —— 否则攻击者
 * 只要把阈值设成无穷大就绕过了防护。
 *
 * <p>计数在进程内：它是「最近短时间内发生了什么」的瞬时事实，本来就随
 * 重启归零，不需要落库；落库反而会让防护在多实例下需要协调。
 */
@Component
public class LoginAttemptGuard {

    /** 一个维度的失败计数与防护状态。 */
    private static final class Failures {

        /** 当前计数窗口的起点。 */
        private long windowStartMillis;

        /** 窗口内的失败次数。 */
        private int count;

        /** 防护截止时刻；未进入防护时等于窗口起点。 */
        private long lockedUntilMillis;

        /** 本轮第一次进入防护的时刻，用于给延长封顶；未进入过时为 0。 */
        private long firstLockedAtMillis;
    }

    private final ConcurrentMap<String, Failures> accountAttempts = new ConcurrentHashMap<>();
    private final ConcurrentMap<String, Failures> sourceAttempts = new ConcurrentHashMap<>();
    private final Clock clock;

    private final int maxFailuresPerAccount;
    private final int maxFailuresPerSource;
    private final Duration window;
    private final Duration lockout;
    private final Duration maxLockout;

    @Autowired
    public LoginAttemptGuard(
            @Value("${pandora.login-guard.max-failures-per-account:5}") int maxFailuresPerAccount,
            @Value("${pandora.login-guard.max-failures-per-source:20}") int maxFailuresPerSource,
            @Value("${pandora.login-guard.window-seconds:900}") long windowSeconds,
            @Value("${pandora.login-guard.lockout-seconds:900}") long lockoutSeconds,
            @Value("${pandora.login-guard.max-lockout-seconds:3600}") long maxLockoutSeconds) {
        this(Clock.systemDefaultZone(), maxFailuresPerAccount, maxFailuresPerSource,
                windowSeconds, lockoutSeconds, maxLockoutSeconds);
    }

    /**
     * 指定时间源的构造器。
     *
     * <p>公开是<b>有意</b>的：防护的「到期自动恢复」与「延长有上限」两条
     * 都要跨越分钟级的时间，测试不能靠 sleep 去等。
     *
     * @param clock                 时间源
     * @param maxFailuresPerAccount 账号维度阈值
     * @param maxFailuresPerSource  来源维度阈值
     * @param windowSeconds         计数窗口
     * @param lockoutSeconds        单次防护时长
     * @param maxLockoutSeconds     防护延长的总上限
     */
    public LoginAttemptGuard(Clock clock, int maxFailuresPerAccount, int maxFailuresPerSource,
                             long windowSeconds, long lockoutSeconds, long maxLockoutSeconds) {
        if (maxFailuresPerAccount <= 0 || maxFailuresPerSource <= 0) {
            throw new IllegalStateException("登录失败阈值必须为正数");
        }
        if (windowSeconds <= 0 || lockoutSeconds <= 0 || maxLockoutSeconds < lockoutSeconds) {
            throw new IllegalStateException("频控窗口与防护时长配置不合法");
        }
        this.clock = clock;
        this.maxFailuresPerAccount = maxFailuresPerAccount;
        this.maxFailuresPerSource = maxFailuresPerSource;
        this.window = Duration.ofSeconds(windowSeconds);
        this.lockout = Duration.ofSeconds(lockoutSeconds);
        this.maxLockout = Duration.ofSeconds(maxLockoutSeconds);
    }

    /**
     * 询问此刻是否处于防护中。
     *
     * <p><b>必须在比对凭据之前调用</b>：防护期内即使口令正确也不放行。
     * 放到凭据比对之后，就变成「正确的凭据可以穿防护」，防护形同虚设。
     *
     * @param username 登录名
     * @param source   来源标识（调用方传入客户端地址）
     * @return 处于防护中时返回剩余时长
     */
    public Optional<Duration> guardFor(String username, String source) {
        long now = clock.millis();
        long accountUntil = lockedUntil(accountAttempts, username == null ? null : accountKey(username));
        long sourceUntil = lockedUntil(sourceAttempts, source == null ? null : sourceKey(source));
        long until = Math.max(accountUntil, sourceUntil);
        if (until > now) {
            return Optional.of(Duration.ofMillis(until - now));
        }
        return Optional.empty();
    }

    /**
     * 记一次失败。
     *
     * @param username 登录名
     * @param source   来源标识
     */
    public void recordFailure(String username, String source) {
        long now = clock.millis();
        if (username != null && !username.isBlank()) {
            countFailure(accountAttempts, accountKey(username), now, maxFailuresPerAccount);
        }
        if (source != null && !source.isBlank()) {
            countFailure(sourceAttempts, sourceKey(source), now, maxFailuresPerSource);
        }
    }

    /**
     * 记一次成功。
     *
     * <p>清掉<b>该账号</b>的失败计数：本人已经证明自己是谁，没有理由让他
     * 挨着上一次的余数过日子。来源维度<b>不</b>清 —— 来源维度防的是「一个
     * 来源横扫多个账号」，攻击者只要能登进任何一个自己控制的账号，就能把
     * 来源计数清零，那道防线就白设了。
     *
     * @param username 登录名
     */
    public void recordSuccess(String username) {
        if (username != null && !username.isBlank()) {
            accountAttempts.remove(accountKey(username));
        }
    }

    /**
     * 记一次「被防护挡下」的尝试。
     *
     * <p>被挡下的尝试同时计入失败：否则攻击者只要一直撞，就能把窗口
     * 一直续在「还没到阈值」的状态里。
     *
     * @param username 登录名
     * @param source   来源标识
     */
    public void recordRejected(String username, String source) {
        recordFailure(username, source);
    }

    private static long lockedUntil(ConcurrentMap<String, Failures> attempts, String key) {
        if (key == null) {
            return 0L;
        }
        Failures failures = attempts.get(key);
        return failures == null ? 0L : failures.lockedUntilMillis;
    }

    private void countFailure(ConcurrentMap<String, Failures> attempts, String key, long now, int threshold) {
        attempts.compute(key, (ignored, existing) -> {
            Failures failures = existing == null ? new Failures() : existing;

            // 窗口已过且防护已过：整轮重新开始，连延长的起点一起清掉，
            // 这样下一次触发可以重新获得完整的防护时长。
            boolean windowOver = now - failures.windowStartMillis > window.toMillis();
            if (windowOver && now >= failures.lockedUntilMillis) {
                failures = new Failures();
            }
            if (failures.windowStartMillis == 0L) {
                failures.windowStartMillis = now;
            }

            failures.count++;
            if (failures.count >= threshold) {
                lock(failures, now);
            }
            return failures;
        });
    }

    /**
     * 进入或延长防护。
     *
     * <p>延长封顶在「本轮第一次进入防护的时刻 + 上限」：一直撞也不会无限
     * 往后推，到点自动恢复。
     */
    private void lock(Failures failures, long now) {
        if (failures.firstLockedAtMillis == 0L) {
            failures.firstLockedAtMillis = now;
        }
        long cap = failures.firstLockedAtMillis + maxLockout.toMillis();
        long proposed = now + lockout.toMillis();
        failures.lockedUntilMillis = Math.max(failures.lockedUntilMillis, Math.min(proposed, cap));
    }

    private static String accountKey(String username) {
        return "acct:" + username.trim().toLowerCase(Locale.ROOT);
    }

    private static String sourceKey(String source) {
        return "src:" + source.trim();
    }
}
