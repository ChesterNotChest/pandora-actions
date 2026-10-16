package com.pandora.server.services;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Component;

import java.time.Duration;
import java.time.Instant;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.ConcurrentMap;
import java.util.concurrent.atomic.LongAdder;

/**
 * 认证与防护的可观测计数。
 *
 * <p>记四个「至少要有」的量：尝试、失败、触发防护、被拒绝。目的很具体 ——
 * 一波高频失败打过来时，能看出失败量与触发防护的次数，而不是只看到一个
 * 「登录不了」的抱怨。
 *
 * <h2>日志里没有凭据</h2>
 *
 * <p>每条记录只带<b>事件类型、来源、时刻、剩余防护时长</b>。
 * 登录名只在需要按来源过滤时出现，且这里是安全日志、不是请求日志：
 * <b>明文口令、口令散列、令牌、一次性交付值一律不写</b>。
 * 一次性交付的值尤其不能写 —— 写进去就等于它一直有效。
 */
@Component
public class AuthMetrics {

    /** 认证与防护的事件类型。 */
    public enum Event {

        /** 收到一次登录尝试。 */
        ATTEMPT,

        /** 凭据校验失败。 */
        FAILURE,

        /** 达到阈值，进入防护。 */
        GUARD_TRIGGERED,

        /** 防护期内被拒绝。 */
        REJECTED,

        /** 退出登录。 */
        LOGOUT,

        /** 本人改密成功。 */
        PASSWORD_CHANGED,

        /** 管理员重置他人密码成功。 */
        PASSWORD_RESET
    }

    private static final Logger log = LoggerFactory.getLogger("pandora.auth");

    private final ConcurrentMap<Event, LongAdder> counters = new ConcurrentHashMap<>();

    /**
     * 记一次事件。
     *
     * @param event           事件类型
     * @param source          来源标识；按来源过滤靠它
     * @param account         账号维度的键（一般是登录名）；可为空
     * @param retryAfter      被拒绝时的剩余防护时长；其余情形为空
     */
    public void record(Event event, String source, String account, Duration retryAfter) {
        if (event == null) {
            return;
        }
        counters.computeIfAbsent(event, ignored -> new LongAdder()).increment();
        log.info("auth event={} source={} account={} at={} retryAfterSeconds={}",
                event, source == null ? "-" : source,
                account == null ? "-" : account,
                Instant.now(),
                retryAfter == null ? "-" : retryAfter.toSeconds());
    }

    /**
     * 当前计数快照。
     *
     * <p>四类计数即使为 0 也出现在结果里：缺失与 0 在排障时含义不同，
     * 一个「没有 ATTEMPT 却有很多 FAILURE」的图景本身就是线索。
     */
    public Map<String, Long> snapshot() {
        Map<String, Long> snapshot = new LinkedHashMap<>();
        for (Event event : Event.values()) {
            LongAdder adder = counters.get(event);
            snapshot.put(event.name(), adder == null ? 0L : adder.sum());
        }
        return snapshot;
    }
}
