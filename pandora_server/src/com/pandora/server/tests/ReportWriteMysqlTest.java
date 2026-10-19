package com.pandora.server.tests;

import com.pandora.server.repositories.AIReportRepository;
import com.pandora.server.repositories.AIReportAttemptRepository;
import com.pandora.server.services.ReportAttemptLog;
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

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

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
class ReportWriteMysqlTest {

    private static final LocalDate DAY = LocalDate.of(2026, 10, 17);

    private static final long HOLDER_ID = 900002L;

    @Autowired
    private AIReportRepository reports;

    @Autowired
    private AIReportAttemptRepository attempts;

    @Autowired
    private JdbcTemplate jdbc;

    @Autowired
    private ReportAttemptLog attemptLog;

    @Autowired
    private PlatformTransactionManager transactionManager;

    @Test
    @Transactional
    @DisplayName("原文已被改写：晚到的旧结果影响 0 行，报告保持不动")
    void staleInputNeverOverwritesNewerReport() {
        long journalId = givenJournal("甲版原文");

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
        assertEquals(1, reports.count());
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

        int a = reports.writeIfSourceCurrent(HOLDER_ID, DAY, content("第一次"), "digest-1",
                journalId, "并发原文");
        int b = reports.writeIfSourceCurrent(HOLDER_ID, DAY, content("第二次"), "digest-2",
                journalId, "并发原文");

        assertEquals(1, a);
        assertEquals(2, b, "第二次命中唯一键，走更新路径");
        assertEquals(1, reports.count());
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
    @DisplayName("真实独立事务：外层回滚后失败仍持久化，另一门面读取同一数据库状态")
    void failedAttemptSurvivesCallerRollbackAndFacadeReplacement() {
        long holder = 900003L;
        try {
            TransactionTemplate outer = new TransactionTemplate(transactionManager);
            outer.executeWithoutResult(status -> {
                String token = attemptLog.begin(holder, DAY);
                attemptLog.failed(holder, DAY, token, "模型暂不可用");
                status.setRollbackOnly();
            });

            // 新门面不共享任何进程内 Map；通过仓储重新读取已提交的数据。
            ReportAttemptLog anotherInstance = new ReportAttemptLog(attempts);
            var persisted = anotherInstance.last(holder, DAY).orElseThrow();
            assertEquals("FAILED", persisted.outcome());
            assertEquals("模型暂不可用", persisted.reason());
            assertEquals("FAILED", jdbc.queryForObject(
                    "select outcome from ai_report_attempt where holder_id = ? and report_date = ?",
                    String.class, holder, DAY));

            String newer = attemptLog.begin(holder, DAY);
            assertEquals("IN_PROGRESS", anotherInstance.last(holder, DAY).orElseThrow().outcome());
            attemptLog.noContent(holder, DAY, newer);
            var noContent = anotherInstance.last(holder, DAY).orElseThrow();
            assertEquals("NO_CONTENT", noContent.outcome());
            assertEquals(null, noContent.reason());
        } finally {
            // 仅清理此测试独占键；REQUIRES_NEW 的提交不受测试外层回滚控制。
            jdbc.update("delete from ai_report_attempt where holder_id = ? and report_date = ?", holder, DAY);
        }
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
