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
 * <p>记录尝试、失败、触发防护、被拒绝、成功、退出与口令生命周期事件，
 * 供排障与安全观察使用。<b>日志只写事件、来源、账号与时刻</b>；
 * 明文口令、散列、令牌与一次性交付值一律不写。
 */
@Component
public class AuthMetrics {

    public enum Event {
        ATTEMPT,
        FAILURE,
        GUARD_TRIGGERED,
        REJECTED,
        SUCCESS,
        ADMISSION_DENIED,
        LOGOUT,
        PASSWORD_CHANGED,
        PASSWORD_RESET
    }

    private static final Logger log = LoggerFactory.getLogger("pandora.auth");

    private final ConcurrentMap<Event, LongAdder> counters = new ConcurrentHashMap<>();

    /**
     * 记一次事件。
     *
     * @param event      事件类型
     * @param source     来源标识；按来源过滤靠它
     * @param account    账号维度键；可为空
     * @param retryAfter 被拒绝时的剩余防护时长；其余情形为空
     */
    public void record(Event event, String source, String account, Duration retryAfter) {
        if (event == null) {
            return;
        }
        counters.computeIfAbsent(event, ignored -> new LongAdder()).increment();
        log.info("auth event={} source={} account={} at={} retryAfterSeconds={}",
                event,
                source == null || source.isBlank() ? "-" : source,
                account == null || account.isBlank() ? "-" : account,
                Instant.now(),
                retryAfter == null ? "-" : retryAfter.toSeconds());
    }

    /** 当前计数快照；四类核心事件即使为 0 也出现。 */
    public Map<String, Long> snapshot() {
        Map<String, Long> snapshot = new LinkedHashMap<>();
        for (Event event : Event.values()) {
            LongAdder adder = counters.get(event);
            snapshot.put(event.name(), adder == null ? 0L : adder.sum());
        }
        return snapshot;
    }
}
