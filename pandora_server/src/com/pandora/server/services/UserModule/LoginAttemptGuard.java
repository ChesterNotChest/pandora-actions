package com.pandora.server.services.UserModule;

import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

import java.time.Clock;
import java.time.Duration;
import java.util.Optional;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.ConcurrentMap;

/**
 * 登录失败频控与防护。
 *
 * <h2>账号与来源两个维度</h2>
 *
 * <p>只按账号计数挡不住「一个来源打很多账号」：每个账号只错一两次，谁都
 * 不到阈值。故两个维度各自计数，任一维度达到阈值即进入防护。
 *
 * <h2>防护不是锁账号</h2>
 *
 * <p>进入防护只表示「这个账号 / 来源的尝试先停下来」，账号状态与口令一动不动。
 * 防护有明确有效期，到期自动恢复；重复触发可以延长，但延长封顶在
 * {@code max-block-seconds}，不会永久锁死。
 *
 * <h2>参数只来自部署配置</h2>
 *
 * <p>请求体里没有任何一项能影响阈值与窗口。计数在进程内，随重启归零；
 * 它是「最近短时间内发生了什么」的瞬时事实，落库反而需要跨实例协调。
 */
@Component
public class LoginAttemptGuard {

    /** 一个维度的失败计数与防护状态。 */
    private static final class Failures {

        private long windowStartMillis;
        private int count;
        private long lockedUntilMillis;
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
            Clock clock,
            @Value("${pandora.auth.account-threshold:5}") int maxFailuresPerAccount,
            @Value("${pandora.auth.source-threshold:20}") int maxFailuresPerSource,
            @Value("${pandora.auth.window-seconds:900}") long windowSeconds,
            @Value("${pandora.auth.block-seconds:900}") long blockSeconds,
            @Value("${pandora.auth.max-block-seconds:3600}") long maxBlockSeconds) {
        if (maxFailuresPerAccount <= 0 || maxFailuresPerSource <= 0) {
            throw new IllegalArgumentException("登录失败阈值必须为正数");
        }
        if (windowSeconds <= 0 || blockSeconds <= 0 || maxBlockSeconds < blockSeconds) {
            throw new IllegalArgumentException("频控窗口与防护时长配置不合法");
        }
        this.clock = clock;
        this.maxFailuresPerAccount = maxFailuresPerAccount;
        this.maxFailuresPerSource = maxFailuresPerSource;
        this.window = Duration.ofSeconds(windowSeconds);
        this.lockout = Duration.ofSeconds(blockSeconds);
        this.maxLockout = Duration.ofSeconds(maxBlockSeconds);
    }

    /**
     * 询问此刻是否处于防护中。
     *
     * <p><b>必须在比对凭据之前调用</b>：防护期内即使口令正确也不放行。
     *
     * @return 处于防护中时返回剩余时长
     */
    public Optional<Duration> guardFor(String username, String source) {
        long now = clock.millis();
        long accountUntil = lockedUntil(accountAttempts, accountKey(username));
        long sourceUntil = lockedUntil(sourceAttempts, sourceKey(source));
        long until = Math.max(accountUntil, sourceUntil);
        return until > now ? Optional.of(Duration.ofMillis(until - now)) : Optional.empty();
    }

    /**
     * 记一次失败。
     *
     * @return 本次调用是否让某个维度首次进入防护（供可观测计数）
     */
    public boolean recordFailure(String username, String source) {
        long now = clock.millis();
        boolean[] triggered = {false};
        if (username != null && !username.isBlank()) {
            countFailure(accountAttempts, accountKey(username), now,
                    maxFailuresPerAccount, triggered);
        }
        if (source != null && !source.isBlank()) {
            countFailure(sourceAttempts, sourceKey(source), now,
                    maxFailuresPerSource, triggered);
        }
        return triggered[0];
    }

    /**
     * 记一次成功。只清账号维度的计数；来源维度保留 —— 否则攻击者只要登进
     * 任意一个自己控制的账号，就能把「一个来源横扫多账号」的计数清零。
     */
    public void recordSuccess(String username) {
        String key = accountKey(username);
        if (key != null) {
            accountAttempts.remove(key);
        }
    }

    /**
     * 被防护挡下的尝试同样计入失败，避免攻击者用持续尝试把窗口一直续在
     * 「还没到阈值」的状态里。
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

    private void countFailure(ConcurrentMap<String, Failures> attempts, String key,
                              long now, int threshold, boolean[] triggered) {
        attempts.compute(key, (ignored, existing) -> {
            Failures failures = existing == null ? new Failures() : existing;

            // 窗口已过且防护已过：整轮重新开始，连延长起点一起清掉。
            boolean windowOver = now - failures.windowStartMillis > window.toMillis();
            if (windowOver && now >= failures.lockedUntilMillis) {
                failures = new Failures();
            }
            if (failures.windowStartMillis == 0L) {
                failures.windowStartMillis = now;
            }

            failures.count++;
            if (failures.count >= threshold) {
                if (failures.firstLockedAtMillis == 0L) {
                    failures.firstLockedAtMillis = now;
                }
                long cap = failures.firstLockedAtMillis + maxLockout.toMillis();
                long proposed = now + lockout.toMillis();
                long next = Math.max(failures.lockedUntilMillis, Math.min(proposed, cap));
                if (failures.lockedUntilMillis <= now && next > now) {
                    triggered[0] = true;
                }
                failures.lockedUntilMillis = next;
            }
            return failures;
        });
    }

    /**
     * 账号维度按登录名原字符区分大小写；只去掉两端空白。
     *
     * <p>数据库的 {@code app_user.username} 使用大小写敏感 collation，
     * 频控 key 必须与登录查询同口径，否则 {@code Admin} 的失败会错误地
     * 锁住另一个合法账号 {@code admin}。
     */
    private static String accountKey(String username) {
        return username == null || username.isBlank()
                ? null
                : "acct:" + username.trim();
    }

    private static String sourceKey(String source) {
        return source == null || source.isBlank() ? null : "src:" + source.trim();
    }
}
