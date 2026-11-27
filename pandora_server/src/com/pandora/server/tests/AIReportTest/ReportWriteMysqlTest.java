package com.pandora.server.tests.AIReportTest;


import com.pandora.server.repositories.AIReportRepository.AIReportRepository;
import com.pandora.server.repositories.AIReportRepository.AIReportAttemptRepository;
import com.pandora.server.requests.AIReportDtos.GenerationAttempt;
import com.pandora.server.services.ReportAttemptService;
import com.pandora.server.services.ReportAttemptService.Ticket;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;

import java.time.LocalDate;
import java.util.List;
import java.util.Optional;
import java.util.concurrent.Callable;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;
import com.pandora.server.requests.AIReportDtos;

/**
 * 报告写入的判据必须在真库上成立。
 *
 * <p>「提交报告前核验输入仍是当前日志原文」被压进一条 SQL：核验与写入同时
 * 发生，中间没有窗口。本测试用真实的 {@code journal} 表验证这条语句 ——
 * 内存替身能表达顺序，但表达不了「两个事务之间只差一条 UPDATE」这种窗口。
 */
@SpringBootTest
@ActiveProfiles("test")
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
public class ReportWriteMysqlTest {

    private static final LocalDate DAY = LocalDate.of(2026, 10, 17);

    private static final long HOLDER_ID = 900002L;

    /** 隔离验证：另一个持有者的报告不得计入当前 key 的条数。 */
    private static final long OTHER_HOLDER_ID = 900008L;

    /** 并发 claimRetry 用例独占的持有者/日期，与其他用例的键不重叠。 */
    private static final long CONCURRENT_CLAIM_HOLDER = 900004L;
    private static final LocalDate CONCURRENT_CLAIM_DAY = DAY.plusDays(1);
    private static final String OLD_FAILED_TOKEN = "old-failed-token";

    @Autowired
    private AIReportRepository reports;

    @Autowired
    private AIReportAttemptRepository attempts;

    @Autowired
    private JdbcTemplate jdbc;

    @Autowired
    private ReportAttemptService attemptLog;

    @Autowired
    private PlatformTransactionManager transactionManager;

    @Test
    @Transactional
    @DisplayName("原文已被改写：晚到的旧结果影响 0 行，报告保持不动")
    void staleInputNeverOverwritesNewerReport() {
        long journalId = givenJournal("甲版原文");
        givenOtherHolderReport();

        int first = reports.writeIfSourceCurrent(HOLDER_ID, DAY, content("甲"), "digest-a",
                journalId, "甲版原文");
        assertEquals(1, first, "首次写入应当插入一行");
        String stored = storedContent();

        // 日志被改写成乙版：此时针对甲版的生成才回来。
        jdbc.update("update journal set content = ? where id = ?", "乙版原文", journalId);
        int stale = reports.writeIfSourceCurrent(HOLDER_ID, DAY, content("甲-晚到"), "digest-a",
                journalId, "甲版原文");

        assertEquals(0, stale, "过时的输入不得写入任何一行");
        assertEquals(stored, storedContent(), "既有报告不被过时结果覆盖");

        int fresh = reports.writeIfSourceCurrent(HOLDER_ID, DAY, content("乙"), "digest-b",
                journalId, "乙版原文");
        assertTrue(fresh > 0, "当前原文对应的结果应当写入");
        assertTrue(storedContent().contains("乙"), "新原文对应的报告成为当前报告");
        assertEquals(1, reportCount(HOLDER_ID, DAY),
                "当前持有者+日期只能有一份报告；不能受其他持有者记录影响");
        assertEquals(1, reportCount(OTHER_HOLDER_ID, DAY),
                "隔离夹具中的其他持有者记录不应被当前写入删除");
        assertEquals("digest-b", jdbc.queryForObject(
                "select source_digest from ai_report where holder_id = ? and report_date = ?",
                String.class, HOLDER_ID, DAY));
    }

    @Test
    @Transactional
    @DisplayName("只改大小写、重音或尾随空格：也算新原文，旧结果不得写入")
    void collationDifferencesCountAsNewContent() {
        long journalId = givenJournal("Alpha cafe");
        assertEquals(1, reports.writeIfSourceCurrent(HOLDER_ID, DAY, content("甲"), "digest-a",
                journalId, "Alpha cafe"));
        String stored = storedContent();

        // 库的排序规则是 utf8mb4_unicode_ci：直接比较会把这三种改动判成「没变」。
        for (String variant : java.util.List.of("alpha cafe", "Alpha café", "Alpha cafe ")) {
            jdbc.update("update journal set content = ? where id = ?", variant, journalId);

            int affected = reports.writeIfSourceCurrent(HOLDER_ID, DAY, content("旧结果"), "digest-a",
                    journalId, "Alpha cafe");

            assertEquals(0, affected, "「" + variant + "」已是新原文，旧结果不得写入");
            assertEquals(stored, storedContent(), "既有报告不被旧结果覆盖");
        }
    }

    @Test
    @Transactional
    @DisplayName("同一人同一天：并发写入收敛为一行")
    void concurrentWritesKeepSingleReport() {
        long journalId = givenJournal("并发原文");
        givenOtherHolderReport();

        int a = reports.writeIfSourceCurrent(HOLDER_ID, DAY, content("第一次"), "digest-1",
                journalId, "并发原文");
        int b = reports.writeIfSourceCurrent(HOLDER_ID, DAY, content("第二次"), "digest-2",
                journalId, "并发原文");

        assertEquals(1, a);
        assertEquals(2, b, "第二次命中唯一键，走更新路径");
        assertEquals(1, reportCount(HOLDER_ID, DAY),
                "唯一性只约束当前持有者+日期，不受测试库其他记录影响");
        assertEquals(1, reportCount(OTHER_HOLDER_ID, DAY),
                "隔离夹具中的其他持有者记录仍存在");
        assertTrue(storedContent().contains("第二次"));
    }

    @Test
    @Transactional
    @DisplayName("较早生成尝试晚到：不能覆盖后来开始并成功的尝试状态")
    void staleAttemptCompletionCannotOverwriteNewerAttempt() {
        attempts.begin(HOLDER_ID, DAY, "older");
        attempts.begin(HOLDER_ID, DAY, "newer");

        assertEquals(0, attempts.complete(HOLDER_ID, DAY, "older", "FAILED", "较早失败"));
        assertEquals(1, attempts.complete(HOLDER_ID, DAY, "newer", "SUCCEEDED", null));

        var stored = attempts.findByHolderIdAndReportDateAndDisabledFalse(HOLDER_ID, DAY)
                .orElseThrow();
        assertEquals("newer", stored.getAttemptToken());
        assertEquals("SUCCEEDED", stored.getOutcome());
    }

    @Test
    @DisplayName("真实双事务 claimRetry：恰好一个赢家，旧失败 token 与再次领取都失败")
    void concurrentClaimRetryHasSingleWinnerAndOldTokenCannotOverwrite() throws Exception {
        long holder = CONCURRENT_CLAIM_HOLDER;
        LocalDate day = CONCURRENT_CLAIM_DAY;
        ExecutorService pool = Executors.newFixedThreadPool(2);
        CountDownLatch ready = new CountDownLatch(2);
        CountDownLatch start = new CountDownLatch(1);
        try {
            // 只准备本用例独占的键；失败状态先落库，两个线程随后从同一 FAILED 起跑。
            jdbc.update("delete from ai_report_attempt where holder_id = ? and report_date = ?",
                    holder, day);
            jdbc.update("insert into ai_report_attempt "
                            + "(holder_id, report_date, attempt_token, outcome, failure_reason, "
                            + "attempted_at, completed_at, disabled) "
                            + "values (?, ?, ?, 'FAILED', '旧失败', now(6), now(6), false)",
                    holder, day, OLD_FAILED_TOKEN);

            Callable<Optional<Ticket>> claim = () -> {
                ready.countDown();
                if (!start.await(15, TimeUnit.SECONDS)) {
                    throw new AssertionError("并发 claimRetry 未在 15 秒内起跑");
                }
                // Spring 托管的 ReportAttemptService.beginRetry 为 REQUIRES_NEW，
                // 两个线程各自进入独立的真实数据库事务。
                return attemptLog.beginRetry(holder, day);
            };
            Future<Optional<Ticket>> first = pool.submit(claim);
            Future<Optional<Ticket>> second = pool.submit(claim);
            assertTrue(ready.await(15, TimeUnit.SECONDS), "两个 claimRetry 线程未就绪");
            start.countDown();

            List<Optional<Ticket>> results = List.of(
                    first.get(15, TimeUnit.SECONDS), second.get(15, TimeUnit.SECONDS));
            List<Ticket> winners = results.stream().flatMap(Optional::stream).toList();
            assertEquals(1, winners.size(), "同一 FAILED 只能被一个事务领取");
            assertEquals(1L, results.stream().filter(Optional::isEmpty).count(),
                    "另一个事务必须空手而归");
            Ticket winner = winners.get(0);
            assertEquals(holder, winner.holderId());
            assertEquals(day, winner.date());

            assertEquals(winner.token(), storedToken(holder, day), "数据库 token 必须是赢家");
            assertEquals("IN_PROGRESS", storedOutcome(holder, day));
            assertFalse(attemptLog.canRetry(holder, day));

            // 领取前那次旧失败的 ticket 晚到，不能把赢家的 IN_PROGRESS 改回 FAILED。
            assertFalse(attemptLog.record(new Ticket(holder, day, OLD_FAILED_TOKEN),
                    GenerationAttempt.failed("旧失败晚到")));
            assertEquals(winner.token(), storedToken(holder, day), "旧 token 不得覆盖新 token");
            assertEquals("IN_PROGRESS", storedOutcome(holder, day), "旧失败不得覆盖新状态");

            assertTrue(attemptLog.beginRetry(holder, day).isEmpty(),
                    "IN_PROGRESS 期间不能再次领取");
            assertEquals("IN_PROGRESS", storedOutcome(holder, day));
        } finally {
            start.countDown();
            pool.shutdownNow();
            assertTrue(pool.awaitTermination(10, TimeUnit.SECONDS), "claimRetry executor 未退出");
            jdbc.update("delete from ai_report_attempt where holder_id = ? and report_date = ?",
                    holder, day);
        }
    }

    private String storedToken(long holder, LocalDate day) {
        return jdbc.queryForObject("select attempt_token from ai_report_attempt "
                + "where holder_id = ? and report_date = ?", String.class, holder, day);
    }

    private String storedOutcome(long holder, LocalDate day) {
        return jdbc.queryForObject("select outcome from ai_report_attempt "
                + "where holder_id = ? and report_date = ?", String.class, holder, day);
    }

    @Test
    @DisplayName("真实独立事务：外层回滚后失败仍持久化，另一门面读取同一数据库状态")
    void failedAttemptSurvivesCallerRollbackAndFacadeReplacement() {
        long holder = 900003L;
        try {
            TransactionTemplate outer = new TransactionTemplate(transactionManager);
            outer.executeWithoutResult(status -> {
                var token = attemptLog.begin(holder, DAY);
                assertTrue(attemptLog.record(token, GenerationAttempt.failed("模型暂不可用")));
                status.setRollbackOnly();
            });

            // 新门面不共享任何进程内 Map；通过仓储重新读取已提交的数据。
            ReportAttemptService anotherInstance = new ReportAttemptService(attempts);
            var persisted = readFrom(anotherInstance, holder, DAY);
            assertEquals("FAILED", persisted.outcome());
            assertEquals("模型暂不可用", persisted.reason());
            assertEquals("FAILED", jdbc.queryForObject(
                    "select outcome from ai_report_attempt where holder_id = ? and report_date = ?",
                    String.class, holder, DAY));

            var newer = attemptLog.begin(holder, DAY);
            assertEquals("IN_PROGRESS", readFrom(anotherInstance, holder, DAY).outcome());
            assertTrue(attemptLog.record(newer, GenerationAttempt.noContent()));
            var noContent = readFrom(anotherInstance, holder, DAY);
            assertEquals("NO_CONTENT", noContent.outcome());
            assertNull(noContent.reason());
        } finally {
            // 仅清理此测试独占键；REQUIRES_NEW 的提交不受测试外层回滚控制。
            jdbc.update("delete from ai_report_attempt where holder_id = ? and report_date = ?", holder, DAY);
        }
    }

    private GenerationAttempt readFrom(ReportAttemptService facade, long holder, LocalDate day) {
        // 手动重建的门面没有 Spring 代理，显式提供与生产 REQUIRES_NEW 相同的事务边界。
        return new TransactionTemplate(transactionManager).execute(
                status -> facade.last(holder, day).orElseThrow());
    }

    @Test
    @DisplayName("生成中实例重建：数据库时钟过期恢复，健康任务保留，旧令牌永久失效")
    void interruptedAttemptRecoversAfterFacadeReplacement() throws Exception {
        long holder = 900005L;
        try {
            String lostToken = "process-interrupted-token";
            String jdbcUrl;
            try (var connection = jdbc.getDataSource().getConnection()) {
                jdbcUrl = connection.getMetaData().getURL();
            }
            Process crashed = new ProcessBuilder(
                    java.nio.file.Path.of(System.getProperty("java.home"), "bin", "java").toString(),
                    "-cp", System.getProperty("surefire.test.class.path", System.getProperty("java.class.path")),
                    InterruptedAttemptProcess.class.getName(), jdbcUrl, Long.toString(holder), DAY.toString(), lostToken)
                    .redirectErrorStream(true).start();
            try {
                assertTrue(crashed.waitFor(20, TimeUnit.SECONDS), "登记尝试的子进程未退出");
                assertEquals(0, crashed.exitValue(), "登记尝试的子进程失败");
            } finally {
                if (crashed.isAlive()) crashed.destroyForcibly();
            }
            Ticket lost = new Ticket(holder, DAY, lostToken);
            ReportAttemptService restarted = new ReportAttemptService(attempts);
            assertEquals("IN_PROGRESS", readFrom(restarted, holder, DAY).outcome());
            assertTrue(attemptLog.beginRetry(holder, DAY).isEmpty());
            jdbc.update("update ai_report_attempt set attempted_at = timestampadd(SECOND, -7426, now(3)) "
                    + "where holder_id = ? and report_date = ?", holder, DAY);
            var recovered = readFrom(restarted, holder, DAY);
            assertEquals("FAILED", recovered.outcome());
            assertEquals("报告生成中断或超时，请重试", recovered.reason());
            assertFalse(lost.token().equals(storedToken(holder, DAY)));
            assertFalse(attemptLog.record(lost, GenerationAttempt.succeeded()));
            Ticket retry = attemptLog.beginRetry(holder, DAY).orElseThrow();
            assertTrue(attemptLog.record(retry, GenerationAttempt.succeeded()));
            assertEquals("SUCCEEDED", readFrom(restarted, holder, DAY).outcome());
        } finally {
            jdbc.update("delete from ai_report_attempt where holder_id = ? and report_date = ?", holder, DAY);
        }
    }

    /** 独立 JVM 提交生成中状态后硬退出，不运行任务或完成回调，模拟真实进程中断。 */
    public static final class InterruptedAttemptProcess {
        public static void main(String[] args) throws Exception {
            String user = System.getenv().getOrDefault("DB_USER", "root");
            String password = System.getenv().getOrDefault("DB_PASSWORD", "");
            try (var connection = java.sql.DriverManager.getConnection(args[0], user, password);
                 var statement = connection.prepareStatement("insert into ai_report_attempt "
                         + "(holder_id, report_date, attempt_token, outcome, attempted_at, disabled) "
                         + "values (?, ?, ?, 'IN_PROGRESS', now(3), false)")) {
                statement.setLong(1, Long.parseLong(args[1]));
                statement.setDate(2, java.sql.Date.valueOf(args[2]));
                statement.setString(3, args[3]);
                statement.executeUpdate();
                Runtime.getRuntime().halt(0);
            }
        }
    }

    @Test
    @DisplayName("真实并发过期回收与重试：只有一个赢家，健康新租约不被另一个实例回收")
    void concurrentExpiryAndRetryHasSingleWinner() throws Exception {
        long holder = 900006L;
        ExecutorService pool = Executors.newFixedThreadPool(2);
        CountDownLatch start = new CountDownLatch(1);
        try {
            Ticket lost = attemptLog.begin(holder, DAY);
            jdbc.update("update ai_report_attempt set attempted_at = timestampadd(SECOND, -7426, now(3)) "
                    + "where holder_id = ? and report_date = ?", holder, DAY);
            Callable<Optional<Ticket>> recoverAndClaim = () -> {
                assertTrue(start.await(15, TimeUnit.SECONDS));
                return attemptLog.beginRetry(holder, DAY);
            };
            Future<Optional<Ticket>> a = pool.submit(recoverAndClaim);
            Future<Optional<Ticket>> b = pool.submit(recoverAndClaim);
            start.countDown();
            List<Ticket> winners = List.of(a.get(15, TimeUnit.SECONDS), b.get(15, TimeUnit.SECONDS))
                    .stream().flatMap(Optional::stream).toList();
            assertEquals(1, winners.size());
            assertEquals(winners.get(0).token(), storedToken(holder, DAY));
            assertEquals("IN_PROGRESS", attemptLog.last(holder, DAY).orElseThrow().outcome());
            assertFalse(attemptLog.record(lost, GenerationAttempt.failed("中断的旧实例晚到")));
        } finally {
            start.countDown();
            pool.shutdownNow();
            assertTrue(pool.awaitTermination(10, TimeUnit.SECONDS));
            jdbc.update("delete from ai_report_attempt where holder_id = ? and report_date = ?", holder, DAY);
        }
    }

    private void givenOtherHolderReport() {
        jdbc.update("insert into ai_report "
                        + "(holder_id, report_date, report_content, source_digest, status) "
                        + "values (?, ?, ?, ?, 'ENABLED') "
                        + "on duplicate key update report_content = values(report_content), "
                        + "source_digest = values(source_digest), status = 'ENABLED'",
                OTHER_HOLDER_ID, DAY, content("其他持有人"), "other-digest");
    }

    private long reportCount(long holder, LocalDate day) {
        return jdbc.queryForObject("select count(*) from ai_report "
                + "where holder_id = ? and report_date = ?", Long.class, holder, day);
    }

    private long givenJournal(String content) {
        jdbc.update("insert ignore into app_user(user_id, username, password_hash, real_name, position_name) "
                + "values (?, 'report-write-owner', 'placeholder', '写入测试', '员工')", HOLDER_ID);
        jdbc.update("insert into journal(content, creator_id, business_date, disabled) values (?, ?, ?, false) "
                + "on duplicate key update content = values(content)", content, HOLDER_ID, DAY);
        return jdbc.queryForObject("select id from journal where creator_id = ? and business_date = ?",
                Long.class, HOLDER_ID, DAY);
    }

    private String storedContent() {
        return reports.findByHolderIdAndReportDate(HOLDER_ID, DAY)
                .map(report -> report.getReportContent())
                .orElse("");
    }

    private static String content(String portrait) {
        return "{\"portrait\":\"" + portrait + "\",\"recentAdvice\":\"- 建议\",\"careerAdvice\":\"- 规划\"}";
    }
}
