package com.pandora.server.loadtest;

import com.pandora.server.services.NotificationModule.NotificationPushMessage;
import com.pandora.server.services.NotificationModule.NotificationPushPort;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardOpenOption;
import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicInteger;

/**
 * Local-only load-test push substitute. It replaces only NotificationPushPort;
 * the production scheduler, bounded queue, single retry and after-commit hook stay active.
 * No network calls and no cloud credentials are used.
 */
public class LocalPushRecorder implements NotificationPushPort {

    private final Path sink;
    private final String dbUrl;
    private final String dbUser;
    private final String dbPassword;
    private final Map<String, AtomicInteger> attempts = new ConcurrentHashMap<>();
    private final Map<String, AtomicInteger> results = new ConcurrentHashMap<>();
    private volatile String mode = "success";
    private volatile CountDownLatch slowGate = new CountDownLatch(1);
    private final AtomicInteger blocked = new AtomicInteger();
    private final AtomicInteger slowReady = new AtomicInteger();
    private final AtomicInteger rejected = new AtomicInteger();
    private final AtomicInteger total = new AtomicInteger();
    private volatile boolean lastCommitted;

    public LocalPushRecorder(Path sink, String dbUrl, String dbUser, String dbPassword) throws IOException {
        this.sink = sink;
        this.dbUrl = dbUrl;
        this.dbUser = dbUser;
        this.dbPassword = dbPassword;
        Path parent = sink.toAbsolutePath().getParent();
        if (parent != null) Files.createDirectories(parent);
        if (!Files.exists(sink)) Files.createFile(sink);
    }

    public String mode() { return mode; }
    public int blocked() { return blocked.get(); }
    public int slowReady() { return slowReady.get(); }
    public int total() { return total.get(); }
    public boolean lastCommitted() { return lastCommitted; }
    public String sinkPath() { return sink.toString(); }

    public synchronized void reset() {
        attempts.clear();
        results.clear();
        blocked.set(0);
        slowReady.set(0);
        rejected.set(0);
        total.set(0);
        mode = "success";
        slowGate = new CountDownLatch(1);
        try {
            Files.writeString(sink, "", StandardCharsets.UTF_8,
                    StandardOpenOption.TRUNCATE_EXISTING, StandardOpenOption.WRITE);
        } catch (IOException error) {
            throw new IllegalStateException("cannot reset push sink", error);
        }
    }

    public synchronized void setMode(String next) {
        if (!(next.equals("success") || next.equals("slow") || next.equals("first-failure"))) {
            throw new IllegalArgumentException("unsupported push mode: " + next);
        }
        mode = next;
        attempts.clear();
        blocked.set(0);
        slowReady.set(0);
        if (next.equals("slow")) {
            slowGate = new CountDownLatch(1);
        }
    }

    public void release() {
        slowGate.countDown();
    }

    public Map<String, Object> stats() {
        Map<String, Object> data = new LinkedHashMap<>();
        data.put("mode", mode);
        data.put("total", total.get());
        data.put("blocked", blocked.get());
        data.put("slowReady", slowReady.get());
        data.put("rejected", rejected.get());
        data.put("lastCommitted", lastCommitted);
        data.put("attempts", attempts.size());
        data.put("sink", sink.toString());
        Map<String, Integer> outcome = new LinkedHashMap<>();
        results.forEach((key, value) -> outcome.put(key, value.get()));
        data.put("outcomes", outcome);
        return data;
    }

    @Override
    public void push(NotificationPushMessage message) {
        total.incrementAndGet();
        String key = message.notificationId() + ":" + message.recipientUserId();
        AtomicInteger attemptCounter = attempts.computeIfAbsent(key, ignored -> new AtomicInteger());
        int attempt = attemptCounter.incrementAndGet();
        long startedMs = System.currentTimeMillis();
        long threadId = Thread.currentThread().getId();
        String currentMode = mode;
        if (currentMode.equals("slow")) {
            boolean committed = verifyCommitted(message);
            lastCommitted = committed;
            blocked.incrementAndGet();
            slowReady.incrementAndGet();
            log("entry", message, key, attempt, startedMs, null, null, committed, threadId);
            try {
                slowGate.await(70, TimeUnit.SECONDS);
            } catch (InterruptedException interrupted) {
                Thread.currentThread().interrupt();
                blocked.decrementAndGet();
                record(message, key, attempt, "slow-interrupted", "interrupted", startedMs, committed, threadId);
                throw new RuntimeException("slow push interrupted");
            }
            blocked.decrementAndGet();
            record(message, key, attempt, "success", null, startedMs, committed, threadId);
            return;
        }
        if (currentMode.equals("first-failure")) {
            log("entry", message, key, attempt, startedMs, null, null, null, threadId);
            if (attempt == 1) {
                record(message, key, attempt, "fail", "loadtest-first-failure", startedMs, null, threadId);
                throw new RuntimeException("loadtest first failure");
            }
            record(message, key, attempt, "success", null, startedMs, null, threadId);
            return;
        }
        log("entry", message, key, attempt, startedMs, null, null, null, threadId);
        record(message, key, attempt, "success", null, startedMs, null, threadId);
    }

    private boolean verifyCommitted(NotificationPushMessage message) {
        if (dbUrl == null || dbUrl.isBlank()) return false;
        try (Connection connection = DriverManager.getConnection(dbUrl, dbUser, dbPassword);
             PreparedStatement event = connection.prepareStatement(
                     "select count(*) from notification where id=? and target_type='CUSTOMER_LIAISON'");
             PreparedStatement relation = connection.prepareStatement(
                     "select count(*) from notification_user where notification_id=? and user_id=?")) {
            event.setLong(1, message.notificationId());
            boolean hasEvent;
            try (ResultSet rows = event.executeQuery()) {
                rows.next();
                hasEvent = rows.getInt(1) > 0;
            }
            relation.setLong(1, message.notificationId());
            relation.setLong(2, message.recipientUserId());
            boolean hasRelation;
            try (ResultSet rows = relation.executeQuery()) {
                rows.next();
                hasRelation = rows.getInt(1) > 0;
            }
            return hasEvent && hasRelation;
        } catch (Exception error) {
            return false;
        }
    }

    private void record(NotificationPushMessage message, String key, int attempt, String outcome,
                        String error, long startedMs, Boolean committed, long threadId) {
        results.computeIfAbsent(outcome, ignored -> new AtomicInteger()).incrementAndGet();
        log("result", message, key, attempt, startedMs, outcome, error, committed, threadId);
    }

    private synchronized void log(String kind, NotificationPushMessage message, String key, int attempt,
                                 long startedMs, String outcome, String error, Boolean committed,
                                 long threadId) {
        long now = System.currentTimeMillis();
        StringBuilder line = new StringBuilder();
        line.append('{')
                .append("\"kind\":\"").append(kind).append('"')
                .append(",\"atMs\":").append(now)
                .append(",\"startedMs\":").append(startedMs)
                .append(",\"notificationId\":").append(message.notificationId())
                .append(",\"recipientUserId\":").append(message.recipientUserId())
                .append(",\"attempt\":").append(attempt)
                .append(",\"token\":\"").append(message.idempotentToken()).append('"');
        if (outcome != null) line.append(",\"outcome\":\"").append(outcome).append('"');
        if (error != null) line.append(",\"error\":\"").append(error).append('"');
        if (committed != null) line.append(",\"committed\":").append(committed);
        line.append(",\"threadId\":").append(threadId).append("}\n");
        try {
            Files.writeString(sink, line.toString(), StandardCharsets.UTF_8,
                    StandardOpenOption.CREATE, StandardOpenOption.APPEND, StandardOpenOption.WRITE);
        } catch (IOException ignored) {
            // Evidence sink failure must not alter the scheduler contract.
        }
    }
}
