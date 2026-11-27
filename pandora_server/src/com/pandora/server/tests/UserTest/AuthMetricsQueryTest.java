package com.pandora.server.tests.UserTest;


import com.pandora.server.tests.shared.MutableClock;
import ch.qos.logback.classic.Logger;
import ch.qos.logback.classic.spi.ILoggingEvent;
import ch.qos.logback.core.read.ListAppender;
import com.pandora.server.requests.AuthMetricsResponse;
import com.pandora.server.services.UserModule.AuthMetrics;
import com.pandora.server.services.shared.BusinessException;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.slf4j.LoggerFactory;

import java.lang.reflect.Field;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.ZoneId;
import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.List;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/** 认证/防护计数的有界时间/来源查询。 */
public class AuthMetricsQueryTest {

    private final MutableClock clock = MutableClock.utc("2026-11-18T00:00:00Z");

    private AuthMetrics metrics(int capacity) {
        return new AuthMetrics(clock, capacity);
    }

    @Test
    @DisplayName("按来源与半开时间窗口过滤计数")
    void queryFiltersByHalfOpenTimeRangeAndSource() {
        AuthMetrics metrics = metrics(20);
        Instant start = clock.instant();
        metrics.record(AuthMetrics.Event.ATTEMPT, "a", "alice", null);
        clock.advance(Duration.ofSeconds(1));
        metrics.record(AuthMetrics.Event.FAILURE, "a", "alice", null);
        clock.advance(Duration.ofSeconds(1));
        metrics.record(AuthMetrics.Event.GUARD_TRIGGERED, "b", "bob", null);
        clock.advance(Duration.ofSeconds(1));
        metrics.record(AuthMetrics.Event.REJECTED, "a", "alice", Duration.ofSeconds(30));

        AuthMetricsResponse response = metrics.query(start, start.plusSeconds(4), "a");

        assertEquals(1L, response.counts().get("ATTEMPT"));
        assertEquals(1L, response.counts().get("FAILURE"));
        assertEquals(0L, response.counts().get("GUARD_TRIGGERED"));
        assertEquals(1L, response.counts().get("REJECTED"));
        assertEquals(0L, response.counts().get("SUCCESS"));
        assertEquals(3L, response.sampledEvents());
        assertEquals(0L, response.droppedSinceStartup());
        assertEquals(start, response.oldestRetainedAt());
        assertFalse(response.truncated());

        AuthMetricsResponse allSources = metrics.query(start, start.plusSeconds(4), " ");
        assertEquals(4L, allSources.sampledEvents());
        assertEquals(1L, allSources.counts().get("GUARD_TRIGGERED"));
    }

    @Test
    @DisplayName("四类必需事件都出现在计数中，未发生类型为 0")
    void queryReturnsAllRequiredEventCategoriesAndZeroForMissing() {
        AuthMetrics metrics = metrics(20);
        Instant start = clock.instant();
        for (AuthMetrics.Event event : List.of(
                AuthMetrics.Event.ATTEMPT,
                AuthMetrics.Event.FAILURE,
                AuthMetrics.Event.GUARD_TRIGGERED,
                AuthMetrics.Event.REJECTED,
                AuthMetrics.Event.SUCCESS)) {
            metrics.record(event, "source", "account", null);
            clock.advance(Duration.ofSeconds(1));
        }

        AuthMetricsResponse response = metrics.query(start, clock.instant(), null);

        assertEquals(1L, response.counts().get("ATTEMPT"));
        assertEquals(1L, response.counts().get("FAILURE"));
        assertEquals(1L, response.counts().get("GUARD_TRIGGERED"));
        assertEquals(1L, response.counts().get("REJECTED"));
        assertEquals(1L, response.counts().get("SUCCESS"));
        assertEquals(0L, response.counts().get("ADMISSION_DENIED"));
        assertEquals(0L, response.counts().get("LOGOUT"));
        assertEquals(5L, response.sampledEvents());
        assertEquals(1L, metrics.snapshot().get("ATTEMPT"));
        assertEquals(1L, metrics.snapshot().get("FAILURE"));
        assertEquals(1L, metrics.snapshot().get("GUARD_TRIGGERED"));
        assertEquals(1L, metrics.snapshot().get("REJECTED"));
        assertEquals(1L, metrics.snapshot().get("SUCCESS"));
        assertEquals(0L, metrics.snapshot().get("PASSWORD_CHANGED"));
    }

    @Test
    @DisplayName("from 包含、to 不包含的精确边界")
    void queryTreatsFromInclusiveAndToExclusive() {
        AuthMetrics metrics = metrics(20);
        Instant from = clock.instant();
        metrics.record(AuthMetrics.Event.ATTEMPT, "source", "account", null);
        clock.advance(Duration.ofSeconds(1));
        Instant to = clock.instant();
        metrics.record(AuthMetrics.Event.FAILURE, "source", "account", null);

        AuthMetricsResponse first = metrics.query(from, to, null);
        assertEquals(1L, first.counts().get("ATTEMPT"));
        assertEquals(0L, first.counts().get("FAILURE"));

        AuthMetricsResponse second = metrics.query(to, to.plusSeconds(1), null);
        assertEquals(0L, second.counts().get("ATTEMPT"));
        assertEquals(1L, second.counts().get("FAILURE"));
    }

    @Test
    @DisplayName("缺失或倒置时间范围拒绝")
    void queryRejectsMissingOrInvertedRange() {
        AuthMetrics metrics = metrics(20);
        Instant now = clock.instant();

        BusinessException missingFrom = assertThrows(BusinessException.class,
                () -> metrics.query(null, now, null));
        assertEquals("VALIDATION_FAILED", missingFrom.code());
        assertTrue(missingFrom.fields().containsKey("from"));

        BusinessException missingTo = assertThrows(BusinessException.class,
                () -> metrics.query(now, null, null));
        assertEquals("VALIDATION_FAILED", missingTo.code());
        assertTrue(missingTo.fields().containsKey("to"));

        BusinessException equal = assertThrows(BusinessException.class,
                () -> metrics.query(now, now, null));
        assertEquals("VALIDATION_FAILED", equal.code());
        assertTrue(equal.fields().containsKey("to"));

        BusinessException inverted = assertThrows(BusinessException.class,
                () -> metrics.query(now.plusSeconds(1), now, null));
        assertEquals("VALIDATION_FAILED", inverted.code());
        assertTrue(inverted.fields().containsKey("to"));
    }

    @Test
    @DisplayName("null 事件被忽略，不计数也不写样本")
    void nullEventIsIgnored() {
        AuthMetrics metrics = metrics(2);
        Instant at = clock.instant();

        metrics.record(null, "source", "account", null);

        assertEquals(0L, metrics.snapshot().values().stream()
                .mapToLong(Long::longValue).sum());
        AuthMetricsResponse response = metrics.query(at, at.plusSeconds(1), "source");
        assertEquals(0L, response.sampledEvents());
        assertNull(response.oldestRetainedAt());
    }

    @Test
    @DisplayName("容量覆盖最旧样本时报告 dropped 与精确 truncated")
    void ringBufferDropsOldestAndReportsExactTruncation() {
        AuthMetrics metrics = metrics(2);
        Instant first = clock.instant();
        metrics.record(AuthMetrics.Event.ATTEMPT, "source", "account", null);
        clock.advance(Duration.ofSeconds(1));
        Instant second = clock.instant();
        metrics.record(AuthMetrics.Event.FAILURE, "source", "account", null);

        AuthMetricsResponse beforeOverflow = metrics.query(first, second.plusSeconds(2), null);
        assertEquals(0L, beforeOverflow.droppedSinceStartup());
        assertFalse(beforeOverflow.truncated());

        clock.advance(Duration.ofSeconds(1));
        Instant third = clock.instant();
        metrics.record(AuthMetrics.Event.REJECTED, "source", "account", null);

        AuthMetricsResponse fromStart = metrics.query(first, third.plusSeconds(1), null);
        assertEquals(2L, fromStart.sampledEvents());
        assertEquals(1L, fromStart.droppedSinceStartup());
        assertEquals(second, fromStart.oldestRetainedAt());
        assertTrue(fromStart.truncated());
        assertEquals(1L, fromStart.counts().get("FAILURE"));
        assertEquals(1L, fromStart.counts().get("REJECTED"));
        assertEquals(0L, fromStart.counts().get("ATTEMPT"));

        AuthMetricsResponse fromRetained = metrics.query(second, third.plusSeconds(1), null);
        assertEquals(2L, fromRetained.sampledEvents());
        assertFalse(fromRetained.truncated());

        // 全量计数不随环形样本覆盖而减少。
        assertEquals(1L, metrics.snapshot().get("ATTEMPT"));
        assertEquals(1L, metrics.snapshot().get("FAILURE"));
        assertEquals(1L, metrics.snapshot().get("REJECTED"));
    }

    @Test
    @DisplayName("同一毫秒覆盖最旧样本时 truncated 仍为真")
    void overwriteAtSameTimestampStillReportsTruncation() {
        AuthMetrics metrics = metrics(1);
        Instant at = clock.instant();
        metrics.record(AuthMetrics.Event.ATTEMPT, "source", "alice", null);
        metrics.record(AuthMetrics.Event.FAILURE, "source", "bob", null);

        AuthMetricsResponse response = metrics.query(at, at.plusSeconds(1), null);

        assertEquals(1L, response.droppedSinceStartup());
        assertEquals(1L, response.sampledEvents());
        assertEquals(0L, response.counts().get("ATTEMPT"));
        assertEquals(1L, response.counts().get("FAILURE"));
        assertEquals(at, response.oldestRetainedAt());
        assertTrue(response.truncated(),
                "from 等于最旧保留时刻时，同一毫秒被覆盖的样本仍落在窗口内");
    }

    @Test
    @DisplayName("来源过滤只在该来源确有覆盖样本落在窗口时报告 truncated")
    void truncationRespectsSourceFilter() {
        AuthMetrics metrics = metrics(2);
        Instant first = clock.instant();
        metrics.record(AuthMetrics.Event.ATTEMPT, "a", "alice", null);
        clock.advance(Duration.ofSeconds(1));
        Instant second = clock.instant();
        metrics.record(AuthMetrics.Event.FAILURE, "b", "bob", null);
        clock.advance(Duration.ofSeconds(1));
        Instant third = clock.instant();
        metrics.record(AuthMetrics.Event.REJECTED, "a", "alice", null);

        AuthMetricsResponse onlyB = metrics.query(first, third.plusSeconds(1), "b");
        assertEquals(1L, onlyB.sampledEvents());
        assertEquals(1L, onlyB.counts().get("FAILURE"));
        assertFalse(onlyB.truncated(), "被覆盖的是 a，b 的窗口仍完整");

        AuthMetricsResponse onlyA = metrics.query(first, third.plusSeconds(1), "a");
        assertEquals(1L, onlyA.sampledEvents());
        assertEquals(1L, onlyA.counts().get("REJECTED"));
        assertTrue(onlyA.truncated(), "a 的第一条样本已被覆盖");

        AuthMetricsResponse aFromRetained = metrics.query(second, third.plusSeconds(1), "a");
        assertFalse(aFromRetained.truncated(), "窗口起点晚于被覆盖 a 样本的时刻");
    }

    @Test
    @DisplayName("来源范围跟踪溢出后，已覆盖来源仍保守报告 truncated")
    void droppedSourceTrackingOverflowNeverHidesTruncation() {
        int capacity = 300;
        AuthMetrics metrics = metrics(capacity);
        Instant at = clock.instant();
        for (int i = 0; i < capacity * 2; i++) {
            metrics.record(AuthMetrics.Event.ATTEMPT, "source-" + i, "account", null);
        }

        // source-0 已被覆盖，且其来源范围早已因 256 个来源上限而淘汰。
        AuthMetricsResponse response = metrics.query(at, at.plusSeconds(1), "source-0");

        assertEquals(0L, response.sampledEvents());
        assertEquals(300L, response.droppedSinceStartup());
        assertTrue(response.truncated(), "不能因来源范围淘汰而漏报");
    }

    @Test
    @DisplayName("超长来源按有界键保存，筛选同值等价且不同来源不碰撞")
    void longSourceIsBoundedAndFilteredByExactValue() throws Exception {
        AuthMetrics metrics = metrics(2);
        Instant at = clock.instant();
        String prefix = "198.51.100.7-" + "x".repeat(4096);
        String first = prefix + "-first";
        String second = prefix + "-second";
        Logger logger = (Logger) LoggerFactory.getLogger("pandora.auth");
        ListAppender<ILoggingEvent> appender = new ListAppender<>();
        appender.start();
        logger.addAppender(appender);
        try {
            metrics.record(AuthMetrics.Event.ATTEMPT, first, "alice", null);
            metrics.record(AuthMetrics.Event.FAILURE, second, "bob", null);
            metrics.record(AuthMetrics.Event.REJECTED, first, "alice", null);

            List<String> stored = storedSources(metrics);
            assertEquals(2, stored.size());
            for (String key : stored) {
                assertEquals(66, key.length(), "来源键必须是定长散列键");
                assertTrue(key.startsWith("h:"), "来源键应带稳定类型前缀");
            }
            assertFalse(stored.get(0).equals(stored.get(1)),
                    "仅前缀相同的长来源不能共享保存键");

            AuthMetricsResponse firstResponse = metrics.query(at, at.plusSeconds(1), first);
            assertEquals(1L, firstResponse.sampledEvents());
            assertEquals(1L, firstResponse.counts().get("REJECTED"));
            assertTrue(firstResponse.truncated(), "同一超长来源的旧样本已被覆盖");
            assertEquals(1L, metrics.query(at, at.plusSeconds(1), "  " + first + "  ")
                    .sampledEvents(), "来源筛选应保持 trim 等价");

            AuthMetricsResponse secondResponse = metrics.query(at, at.plusSeconds(1), second);
            assertEquals(1L, secondResponse.sampledEvents());
            assertEquals(1L, secondResponse.counts().get("FAILURE"));
            assertFalse(secondResponse.truncated(), "仅前缀相同的不同来源不能被当成同一来源");

            String logs = appender.list.stream()
                    .map(ILoggingEvent::getFormattedMessage)
                    .reduce("", (a, b) -> a + b);
            assertTrue(logs.contains("sourceTruncated=true"), "超长来源日志应显式标记截断");
            assertTrue(logs.length() < 2500, "超长来源不能无界写入日志");

            String loggedKey = sourceKeyFromLog(logs);
            AuthMetricsResponse byKey = metrics.query(at, at.plusSeconds(1), null, loggedKey);
            assertEquals(1L, byKey.counts().get("REJECTED"), "日志稳定键应可精确筛选");
            assertTrue(byKey.truncated());
            String truncatedDisplay = first.substring(0, 128) + "...";
            assertEquals(0L, metrics.query(at, at.plusSeconds(1), truncatedDisplay)
                    .sampledEvents(), "截断展示值不能当作筛选值");
        } finally {
            logger.detachAppender(appender);
            appender.stop();
        }
    }

    private static String sourceKeyFromLog(String logs) {
        Matcher matcher = Pattern.compile("sourceKey=(h:[0-9a-f]{64})").matcher(logs);
        assertTrue(matcher.find(), "日志必须输出可筛选的稳定来源键");
        return matcher.group(1);
    }

    private static List<String> storedSources(AuthMetrics metrics) throws Exception {
        Field samplesField = AuthMetrics.class.getDeclaredField("samples");
        samplesField.setAccessible(true);
        Object[] samples = (Object[]) samplesField.get(metrics);
        List<String> stored = new ArrayList<>();
        for (Object sample : samples) {
            if (sample == null) {
                continue;
            }
            Field sourceField = sample.getClass().getDeclaredField("source");
            sourceField.setAccessible(true);
            stored.add((String) sourceField.get(sample));
        }
        return stored;
    }

    @Test
    @DisplayName("来源控制字符在日志中转义，筛选仍按原值精确匹配")
    void controlCharactersInSourceAreEscapedInLogsAndFilterable() {
        AuthMetrics metrics = metrics(10);
        Instant at = clock.instant();
        String source = "198.51.100.9\nINFO forged\r\t\u001b[31m";
        Logger logger = (Logger) LoggerFactory.getLogger("pandora.auth");
        ListAppender<ILoggingEvent> appender = new ListAppender<>();
        appender.start();
        logger.addAppender(appender);
        try {
            metrics.record(AuthMetrics.Event.ATTEMPT, source, "alice\nforged", null);

            AuthMetricsResponse same = metrics.query(at, at.plusSeconds(1), source);
            assertEquals(1L, same.sampledEvents());
            assertEquals(1L, same.counts().get("ATTEMPT"));

            AuthMetricsResponse different = metrics.query(
                    at, at.plusSeconds(1), "198.51.100.9 INFO forged [31m");
            assertEquals(0L, different.sampledEvents());

            String logs = appender.list.stream()
                    .map(ILoggingEvent::getFormattedMessage)
                    .reduce("", (a, b) -> a + b);
            assertTrue(logs.contains("\\u000a"), "换行应转义");
            assertTrue(logs.contains("\\u000d"), "回车应转义");
            assertTrue(logs.contains("\\u0009"), "制表符应转义");
            assertTrue(logs.contains("\\u001b"), "终端控制序列应转义");
            assertTrue(logs.contains("sourceEscaped=true"), "控制字符应显式标记转义");
            assertTrue(logs.contains("account=alice\\u000aforged"), "账号控制字符同样应转义");
            assertFalse(logs.contains("\n"));
            assertFalse(logs.contains("\r"));
            assertFalse(logs.contains("\u001b"));
            assertEquals(1L, logs.lines().count(), "日志消息不能因来源控制字符被拆成多行");

            String loggedKey = sourceKeyFromLog(logs);
            assertEquals(1L, metrics.query(at, at.plusSeconds(1), null, loggedKey)
                    .sampledEvents(), "日志稳定键应可精确筛选");
            String escapedDisplay = "198.51.100.9\\u000aINFO forged\\u000d\\u0009\\u001b[31m";
            assertEquals(0L, metrics.query(at, at.plusSeconds(1), escapedDisplay)
                    .sampledEvents(), "转义展示值不能当作筛选值");
        } finally {
            logger.detachAppender(appender);
            appender.stop();
        }
    }

    @Test
    @DisplayName("稳定键查询的空缓冲边界与非法输入异常")
    void sourceKeyQueryBoundaryAndValidation() {
        AuthMetrics metrics = metrics(10);
        Instant at = clock.instant();
        String validKey = "h:" + "0".repeat(64);

        AuthMetricsResponse empty = metrics.query(at, at.plusSeconds(1), null, validKey);
        assertEquals(0L, empty.sampledEvents());
        assertNull(empty.oldestRetainedAt());
        assertFalse(empty.truncated());

        BusinessException both = assertThrows(BusinessException.class,
                () -> metrics.query(at, at.plusSeconds(1), "source", validKey));
        assertEquals("VALIDATION_FAILED", both.code());
        assertTrue(both.fields().containsKey("sourceKey"));

        BusinessException malformed = assertThrows(BusinessException.class,
                () -> metrics.query(at, at.plusSeconds(1), null, "h:not-a-key"));
        assertEquals("VALIDATION_FAILED", malformed.code());
        assertTrue(malformed.fields().containsKey("sourceKey"));
    }

    @Test
    @DisplayName("并发覆盖且时间戳相同时 truncated 不漏报，全量快照仍完整")
    void concurrentOverflowAtSameTimestampReportsTruncation() throws Exception {
        AuthMetrics metrics = metrics(10);
        Instant start = clock.instant();
        int threads = 4;
        int perThread = 50;
        ExecutorService pool = Executors.newFixedThreadPool(threads);
        CountDownLatch ready = new CountDownLatch(threads);
        CountDownLatch go = new CountDownLatch(1);
        List<Future<?>> futures = new ArrayList<>();
        try {
            for (int i = 0; i < threads; i++) {
                futures.add(pool.submit(() -> {
                    ready.countDown();
                    try {
                        go.await();
                    } catch (InterruptedException ex) {
                        Thread.currentThread().interrupt();
                        throw new IllegalStateException(ex);
                    }
                    for (int j = 0; j < perThread; j++) {
                        metrics.record(AuthMetrics.Event.ATTEMPT, "load", "account", null);
                    }
                }));
            }
            assertTrue(ready.await(5, TimeUnit.SECONDS));
            go.countDown();
            for (Future<?> future : futures) {
                future.get(10, TimeUnit.SECONDS);
            }
        } finally {
            pool.shutdownNow();
        }

        AuthMetricsResponse response = metrics.query(start, start.plusSeconds(1), "load");
        assertEquals(10L, response.sampledEvents());
        assertEquals(10L, response.counts().get("ATTEMPT"));
        assertEquals(190L, response.droppedSinceStartup());
        assertEquals(start, response.oldestRetainedAt());
        assertTrue(response.truncated());
        assertEquals(200L, metrics.snapshot().get("ATTEMPT"));
    }

    @Test
    @DisplayName("并发写入时同时查询，计数、截断与全量快照保持一致")
    void concurrentWritesAndQueriesRemainConsistent() throws Exception {
        int capacity = 200;
        AuthMetrics metrics = metrics(capacity);
        Instant start = clock.instant();
        int writers = 4;
        int perWriter = 100;
        int readers = 4;
        int perReader = 50;
        ExecutorService pool = Executors.newFixedThreadPool(writers + readers);
        CountDownLatch ready = new CountDownLatch(writers + readers);
        CountDownLatch go = new CountDownLatch(1);
        CountDownLatch firstWrite = new CountDownLatch(1);
        List<Future<?>> writerFutures = new ArrayList<>();
        List<Future<List<AuthMetricsResponse>>> readerFutures = new ArrayList<>();
        try {
            for (int i = 0; i < writers; i++) {
                writerFutures.add(pool.submit(() -> {
                    ready.countDown();
                    await(go);
                    for (int j = 0; j < perWriter; j++) {
                        metrics.record(AuthMetrics.Event.ATTEMPT, "load", "account", null);
                        firstWrite.countDown();
                    }
                    return null;
                }));
            }
            for (int i = 0; i < readers; i++) {
                readerFutures.add(pool.submit(() -> {
                    ready.countDown();
                    await(go);
                    await(firstWrite);
                    List<AuthMetricsResponse> responses = new ArrayList<>();
                    for (int j = 0; j < perReader; j++) {
                        responses.add(metrics.query(start, start.plusSeconds(1), "load"));
                    }
                    return responses;
                }));
            }
            assertTrue(ready.await(5, TimeUnit.SECONDS));
            go.countDown();
            for (Future<?> future : writerFutures) {
                future.get(20, TimeUnit.SECONDS);
            }

            long observed = 0;
            for (Future<List<AuthMetricsResponse>> future : readerFutures) {
                for (AuthMetricsResponse response : future.get(20, TimeUnit.SECONDS)) {
                    long countSum = response.counts().values().stream()
                            .mapToLong(Long::longValue)
                            .sum();
                    assertEquals(response.sampledEvents(), countSum,
                            "计数总和必须等于命中样本数");
                    assertTrue(response.sampledEvents() <= capacity);
                    assertTrue(response.droppedSinceStartup() <= capacity);
                    if (response.droppedSinceStartup() > 0) {
                        assertTrue(response.truncated(), "发生覆盖必须报告截断");
                    } else {
                        assertFalse(response.truncated(), "未发生覆盖时不得报告截断");
                    }
                    if (response.sampledEvents() > 0) {
                        assertEquals(start, response.oldestRetainedAt());
                    }
                    observed += response.sampledEvents();
                }
            }
            assertTrue(observed > 0, "查询线程应在并发写入期间观察到样本");

            AuthMetricsResponse finalResponse = metrics.query(start, start.plusSeconds(1), "load");
            assertEquals(capacity, finalResponse.sampledEvents());
            assertEquals(capacity, finalResponse.counts().get("ATTEMPT"));
            assertEquals((long) writers * perWriter - capacity,
                    finalResponse.droppedSinceStartup());
            assertTrue(finalResponse.truncated());
            assertEquals((long) writers * perWriter, metrics.snapshot().get("ATTEMPT"));
        } finally {
            pool.shutdownNow();
        }
    }

    private static void await(CountDownLatch latch) {
        try {
            if (!latch.await(10, TimeUnit.SECONDS)) {
                throw new IllegalStateException("并发测试等待超时");
            }
        } catch (InterruptedException ex) {
            Thread.currentThread().interrupt();
            throw new IllegalStateException(ex);
        }
    }

    @Test
    @DisplayName("时钟回拨使覆盖样本晚于保留最旧时仍报告 truncated")
    void overwrittenSampleNewerThanOldestRetainedIsReported() {
        Instant newest = clock.instant();
        Instant middle = newest.minusSeconds(1);
        Instant oldest = newest.minusSeconds(2);
        Clock backwards = new Clock() {
            private final List<Instant> times = List.of(newest, middle, oldest);
            private int index;

            @Override
            public ZoneId getZone() {
                return ZoneOffset.UTC;
            }

            @Override
            public Clock withZone(ZoneId zone) {
                return this;
            }

            @Override
            public Instant instant() {
                return times.get(index++);
            }
        };
        AuthMetrics metrics = new AuthMetrics(backwards, 2);
        metrics.record(AuthMetrics.Event.ATTEMPT, "source", "alice", null);
        metrics.record(AuthMetrics.Event.FAILURE, "source", "bob", null);
        metrics.record(AuthMetrics.Event.REJECTED, "source", "carol", null);

        // 被覆盖的是 newest，仍保留 middle/oldest；窗口只覆盖 dropped 样本。
        AuthMetricsResponse response =
                metrics.query(middle.plusSeconds(1), newest.plusSeconds(1), null);

        assertEquals(1L, response.droppedSinceStartup());
        assertEquals(0L, response.sampledEvents());
        assertTrue(response.truncated());
    }

    @Test
    @DisplayName("并发写入后查询计数与全量快照一致")
    void concurrentRecordsAndQueriesRemainConsistent() throws Exception {
        AuthMetrics metrics = metrics(1000);
        Instant start = clock.instant();
        int threads = 4;
        int perThread = 50;
        ExecutorService pool = Executors.newFixedThreadPool(threads);
        CountDownLatch ready = new CountDownLatch(threads);
        CountDownLatch go = new CountDownLatch(1);
        List<Future<?>> futures = new ArrayList<>();
        try {
            for (int i = 0; i < threads; i++) {
                futures.add(pool.submit(() -> {
                    ready.countDown();
                    try {
                        go.await();
                    } catch (InterruptedException ex) {
                        Thread.currentThread().interrupt();
                        throw new IllegalStateException(ex);
                    }
                    for (int j = 0; j < perThread; j++) {
                        metrics.record(AuthMetrics.Event.ATTEMPT, "load", "account", null);
                    }
                }));
            }
            assertTrue(ready.await(5, TimeUnit.SECONDS));
            go.countDown();
            for (Future<?> future : futures) {
                future.get(10, TimeUnit.SECONDS);
            }
        } finally {
            pool.shutdownNow();
        }

        AuthMetricsResponse response = metrics.query(start, start.plusSeconds(1), "load");
        assertEquals((long) threads * perThread, response.sampledEvents());
        assertEquals((long) threads * perThread, response.counts().get("ATTEMPT"));
        assertEquals((long) threads * perThread, metrics.snapshot().get("ATTEMPT"));
        assertEquals(0L, response.droppedSinceStartup());
        assertFalse(response.truncated());
    }
}
