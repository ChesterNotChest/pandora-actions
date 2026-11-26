package com.pandora.server.services.UserModule;
import com.pandora.server.controller.ClientAddress;




import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.requests.AuthMetricsResponse;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.EnumMap;
import java.util.HexFormat;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.ConcurrentMap;
import java.util.concurrent.atomic.LongAdder;
import java.util.concurrent.locks.ReentrantLock;
import java.util.regex.Pattern;

/**
 * 认证与防护的可观测计数。
 *
 * <p>记录尝试、失败、触发防护、被拒绝、成功、退出与口令生命周期事件，
 * 供排障与安全观察使用。<b>日志只写事件、来源、账号与时刻</b>；
 * 明文口令、散列、令牌与一次性交付值一律不写。
 *
 * <p>全量计数用于既有 {@link #snapshot()}；另保留一个有界环形样本缓冲，支持
 * 按半开时间窗口和精确来源查询。缓冲容量固定，不随来源数量或时间无限增长。
 *
 * <p>来源值按传输安全规格只做首尾空白去除，不要求是合法 IP。保存/筛选统一使用
 * {@code h:} + 精确 trim 后来源的 SHA-256，长度固定且不含原文；日志同时输出该
 * 稳定键和限长、转义控制字符的 {@code sourceDisplay}。展示值只供人读，可能被
 * 截断或转义，不能反推完整来源；需要筛选时使用日志中的 {@code sourceKey}。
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
    private static final int DEFAULT_CAPACITY = 50_000;
    private static final int MAX_CAPACITY = 100_000;
    /** 被覆盖来源的时间范围只保留有限个键，防止来源基数撑大内存。 */
    private static final int MAX_TRACKED_DROPPED_SOURCES = 256;
    /** 日志中的来源/账号展示同样限长，避免任意长值灌大日志。 */
    private static final int MAX_LOG_VALUE_LENGTH = 128;
    private static final Pattern SOURCE_KEY = Pattern.compile("h:[0-9a-f]{64}");
    private static final char[] HEX = "0123456789abcdef".toCharArray();

    private final ConcurrentMap<Event, LongAdder> counters = new ConcurrentHashMap<>();
    private final Clock clock;
    private final EventSample[] samples;
    private final ReentrantLock sampleLock = new ReentrantLock();
    /**
     * 被覆盖样本的最早/最晚时刻。用时间范围而不是“最旧保留样本”判断截断，
     * 才能覆盖同一毫秒覆盖、时钟回拨和并发写入造成的乱序。
     */
    private final LinkedHashMap<String, DroppedRange> droppedBySource =
            new LinkedHashMap<>(16, 0.75f, true);
    private int nextSample;
    private long droppedSinceStartup;
    private Instant earliestDroppedAt;
    private Instant latestDroppedAt;
    /** 来源时间范围被淘汰后，未知来源只能保守回退到全局范围。 */
    private boolean droppedSourceTrackingIncomplete;

    /**
     * 既有直接构造测试兼容：使用系统时钟与默认容量。
     */
    public AuthMetrics() {
        this(Clock.systemUTC(), DEFAULT_CAPACITY);
    }

    /**
     * 生产与确定性测试入口。
     *
     * @param clock    事件时刻来源
     * @param capacity 环形样本容量；必须为 1..100000
     */
    @Autowired
    public AuthMetrics(Clock clock,
                       @Value("${pandora.auth.metrics.capacity:50000}") int capacity) {
        if (clock == null) {
            throw new IllegalArgumentException("认证指标时钟不能为空");
        }
        if (capacity <= 0 || capacity > MAX_CAPACITY) {
            throw new IllegalArgumentException("认证指标容量必须在 1.." + MAX_CAPACITY);
        }
        this.clock = clock;
        this.samples = new EventSample[capacity];
    }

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
        String storedSource = sourceKeyOf(source);
        LogSource sourceLog = logSource(source);
        String accountLog = logValue(account);
        Instant occurredAt;
        sampleLock.lock();
        try {
            // 在锁内取时并写入，避免“先取时、后抢锁”让覆盖样本的时刻越过
            // 仍保留样本，从而把 truncation 判成完整窗口。
            occurredAt = Instant.now(clock);
            EventSample evicted = samples[nextSample];
            if (evicted != null) {
                droppedSinceStartup++;
                rememberDropped(evicted);
            }
            samples[nextSample] = new EventSample(occurredAt, storedSource, event);
            nextSample = (nextSample + 1) % samples.length;
        } finally {
            sampleLock.unlock();
        }
        log.info("auth event={} sourceKey={} sourceDisplay={} sourceTruncated={} "
                        + "sourceEscaped={} account={} at={} retryAfterSeconds={}",
                event,
                storedSource,
                sourceLog.display(),
                sourceLog.truncated(),
                sourceLog.escaped(),
                accountLog,
                occurredAt,
                retryAfter == null ? "-" : retryAfter.toSeconds());
    }

    /**
     * 当前全量计数快照；四类核心事件即使为 0 也出现。
     *
     * <p>全量计数不因环形样本缓冲覆盖而减少，与 {@link #query} 的有界采样语义
     * 分开。
     */
    public Map<String, Long> snapshot() {
        Map<String, Long> snapshot = new LinkedHashMap<>();
        for (Event event : Event.values()) {
            LongAdder adder = counters.get(event);
            snapshot.put(event.name(), adder == null ? 0L : adder.sum());
        }
        return snapshot;
    }

    /**
     * 按原始来源精确查询；空白表示全部。
     */
    public AuthMetricsResponse query(Instant from, Instant to, String source) {
        return query(from, to, source, null);
    }

    /**
     * 按半开时间窗口 {@code [from,to)} 与可选来源查询有界样本。
     *
     * <p>没有存储账号或凭据；返回值只有计数、采样元数据与时间。来源为空表示
     * 不筛选；{@code source} 使用原始来源精确匹配，{@code sourceKey} 使用日志中
     * 的稳定 {@code h:} 键；两者不能同时提供。日志的 {@code sourceDisplay} 可能
     * 被截断或转义，不能作为筛选值。
     * {@code truncated} 为真表示请求窗口可能缺少已被容量覆盖的事件：按半开
     * 区间与覆盖范围是否相交判断，因此同一毫秒内的覆盖不会因边界相等而漏报；
     * 指定来源时优先只用该来源的覆盖范围。范围只保留 min/max，窗口落在两个
     * 覆盖时刻之间时可能保守多报；来源范围跟踪超出固定上限后，所有来源过滤
     * 回退到全局范围。
     *
     * @param from      起始时刻（含）
     * @param to        结束时刻（不含）
     * @param source    原始来源精确过滤；空白表示全部
     * @param sourceKey 日志中的稳定来源键；与 source 互斥
     */
    public AuthMetricsResponse query(Instant from, Instant to, String source, String sourceKey) {
        validateRange(from, to);
        String filter = resolveSourceFilter(source, sourceKey);
        Map<Event, Long> counts = new EnumMap<>(Event.class);
        for (Event event : Event.values()) {
            counts.put(event, 0L);
        }
        long sampled = 0;
        Instant oldest = null;
        sampleLock.lock();
        try {
            for (EventSample sample : samples) {
                if (sample == null) {
                    continue;
                }
                if (oldest == null || sample.occurredAt().isBefore(oldest)) {
                    oldest = sample.occurredAt();
                }
                if (sample.occurredAt().isBefore(from)
                        || !sample.occurredAt().isBefore(to)
                        || (filter != null && !filter.equals(sample.source()))) {
                    continue;
                }
                counts.merge(sample.event(), 1L, Long::sum);
                sampled++;
            }
            long dropped = droppedSinceStartup;
            DroppedRange droppedRange;
            if (filter == null || droppedSourceTrackingIncomplete) {
                // 来源范围淘汰后，某个来源可能只剩部分范围；统一回退到全局范围，
                // 宁可保守报告截断，也不能因残缺范围漏报。
                droppedRange = new DroppedRange(earliestDroppedAt, latestDroppedAt);
            } else {
                droppedRange = droppedBySource.get(filter);
            }
            boolean truncated = dropped > 0 && overlaps(droppedRange, from, to);
            Map<String, Long> named = new LinkedHashMap<>();
            counts.forEach((event, count) -> named.put(event.name(), count));
            return new AuthMetricsResponse(from, to, named, sampled, dropped, oldest, truncated);
        } finally {
            sampleLock.unlock();
        }
    }

    /** 仅由持锁写入路径调用；维护全局与按来源的被覆盖时间范围。 */
    private void rememberDropped(EventSample sample) {
        Instant at = sample.occurredAt();
        if (earliestDroppedAt == null || at.isBefore(earliestDroppedAt)) {
            earliestDroppedAt = at;
        }
        if (latestDroppedAt == null || at.isAfter(latestDroppedAt)) {
            latestDroppedAt = at;
        }
        DroppedRange previous = droppedBySource.get(sample.source());
        droppedBySource.put(sample.source(),
                previous == null ? new DroppedRange(at, at) : previous.include(at));
        if (droppedBySource.size() > MAX_TRACKED_DROPPED_SOURCES) {
            var iterator = droppedBySource.keySet().iterator();
            iterator.next();
            iterator.remove();
            droppedSourceTrackingIncomplete = true;
        }
    }

    /** 半开窗口 {@code [from,to)} 是否可能与覆盖样本的时间范围相交。 */
    private static boolean overlaps(DroppedRange range, Instant from, Instant to) {
        return range != null
                && range.earliest() != null
                && range.latest() != null
                && range.earliest().isBefore(to)
                && !range.latest().isBefore(from);
    }

    private static void validateRange(Instant from, Instant to) {
        if (from == null) {
            throw BusinessException.invalid("from", "起始时间不能为空");
        }
        if (to == null) {
            throw BusinessException.invalid("to", "结束时间不能为空");
        }
        if (!from.isBefore(to)) {
            throw BusinessException.invalid("to", "结束时间必须晚于起始时间");
        }
    }

    /**
     * 保存与筛选共用的稳定来源键：{@code h:} + 精确 trim 后来源的 SHA-256。
     *
     * <p>所有来源统一 66 字符，不含原始文本；不校验 IP 合法性，保持
     * ClientAddress 的既有来源口径。日志中的 {@code sourceKey} 可直接用于
     * {@code sourceKey} 查询。
     */
    private static String sourceKeyOf(String source) {
        return "h:" + sha256Hex(normalizeValue(source));
    }

    /** 原始来源与日志稳定键二选一；两者同时提供或键格式非法时拒绝。 */
    private static String resolveSourceFilter(String source, String sourceKey) {
        String key = sourceKey == null || sourceKey.isBlank() ? null : sourceKey.trim();
        if (key != null) {
            if (source != null && !source.isBlank()) {
                throw BusinessException.invalid("sourceKey", "source 与 sourceKey 只能使用一个");
            }
            if (!SOURCE_KEY.matcher(key).matches()) {
                throw BusinessException.invalid("sourceKey", "来源键格式无效");
            }
            return key;
        }
        return source == null || source.isBlank() ? null : sourceKeyOf(source);
    }

    /** 日志展示：限长并转义 ISO 控制字符，防止换行/终端控制序列注入日志。 */
    private static String logValue(String value) {
        return logSource(value).display();
    }

    /**
     * 日志来源分两部分：稳定 {@code sourceKey} 可筛选；{@code sourceDisplay}
     * 仅用于人读，可能截断或转义，不能当作完整原始值或筛选值。
     */
    private static LogSource logSource(String source) {
        String text = normalizeValue(source);
        boolean truncated = text.length() > MAX_LOG_VALUE_LENGTH;
        String bounded = truncated
                ? text.substring(0, MAX_LOG_VALUE_LENGTH) + "..."
                : text;
        boolean escaped = containsIsoControl(bounded);
        return new LogSource(escapeControls(bounded), truncated, escaped);
    }

    private static boolean containsIsoControl(String text) {
        for (int i = 0; i < text.length(); i++) {
            if (Character.isISOControl(text.charAt(i))) {
                return true;
            }
        }
        return false;
    }

    private static String normalizeValue(String value) {
        return value == null || value.isBlank() ? "-" : value.trim();
    }

    private static String sha256Hex(String text) {
        try {
            MessageDigest digest = MessageDigest.getInstance("SHA-256");
            return HexFormat.of().formatHex(digest.digest(text.getBytes(StandardCharsets.UTF_8)));
        } catch (NoSuchAlgorithmException impossible) {
            throw new IllegalStateException("JVM 缺少 SHA-256", impossible);
        }
    }

    private static String escapeControls(String text) {
        StringBuilder escaped = new StringBuilder(text.length());
        for (int i = 0; i < text.length(); i++) {
            char current = text.charAt(i);
            if (!Character.isISOControl(current)) {
                escaped.append(current);
                continue;
            }
            escaped.append("\\u");
            for (int shift = 12; shift >= 0; shift -= 4) {
                escaped.append(HEX[(current >> shift) & 0xF]);
            }
        }
        return escaped.toString();
    }

    private record EventSample(Instant occurredAt, String source, Event event) {
    }

    private record LogSource(String display, boolean truncated, boolean escaped) {
    }

    private record DroppedRange(Instant earliest, Instant latest) {
        DroppedRange include(Instant at) {
            return new DroppedRange(
                    earliest == null || at.isBefore(earliest) ? at : earliest,
                    latest == null || at.isAfter(latest) ? at : latest);
        }
    }
}
