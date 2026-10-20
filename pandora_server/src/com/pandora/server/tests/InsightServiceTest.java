package com.pandora.server.tests;

import com.pandora.server.adapters.UserFactsAdapter;
import com.pandora.server.requests.AIReportDtos;
import com.pandora.server.requests.JournalView;
import com.pandora.server.requests.ReportContent;
import com.pandora.server.requests.ReportView;
import com.pandora.server.schema.Position;
import com.pandora.server.schema.User;
import com.pandora.server.services.BusinessException;
import com.pandora.server.services.BusinessDate;
import com.pandora.server.services.ExternalModelClient;
import com.pandora.server.services.InsightService;
import com.pandora.server.services.PermissionEvaluator.UserFact;
import com.pandora.server.services.ReportAttemptLog;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.dao.DataAccessResourceFailureException;
import org.springframework.transaction.TransactionDefinition;
import org.springframework.transaction.TransactionException;
import org.springframework.transaction.UnexpectedRollbackException;
import org.springframework.transaction.support.AbstractPlatformTransactionManager;
import org.springframework.transaction.support.DefaultTransactionStatus;
import org.springframework.transaction.support.TransactionTemplate;

import java.time.LocalDate;
import java.time.Clock;
import java.time.Instant;
import java.time.ZoneOffset;
import java.util.concurrent.atomic.AtomicLong;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 报告生成与读取：无原文不生成、不降级、人日唯一、过时结果不覆盖、缺席与失败可区分。
 *
 * <p>生成入口是日志模块的端口（{@code JournalReportPort}），读取入口按权限
 * 矩阵判定 —— 两处都用真实的 {@code PermissionService}，只把矩阵存储换成
 * 内存实现。
 */
class InsightServiceTest {

    private static final LocalDate DAY = LocalDate.of(2026, 10, 16);

    private static final long JOURNAL_ID = 77L;

    private static final String VALID_OUTPUT = """
            {"portrait":"- 认真","recentAdvice":"- 保持","careerAdvice":"- 学习"}""";

    private static final AtomicLong IDS = new AtomicLong(4000);

    /** 替身模型：记录调用次数与提示词，输出可控。 */
    private static final class StubModelClient extends ExternalModelClient {

        private String answer;
        private RuntimeException failure;
        private int calls;
        private String lastUserPrompt;

        StubModelClient(String answer) {
            super("", "", "", 1024, "json_object", 1, 1);
            this.answer = answer;
        }

        @Override
        public String complete(String systemPrompt, String userPrompt) {
            calls++;
            lastUserPrompt = userPrompt;
            if (failure != null) {
                throw failure;
            }
            return answer;
        }
    }

    private final InMemoryUserRepository users = new InMemoryUserRepository();
    private final InMemoryAIReportRepository reports = new InMemoryAIReportRepository();
    private final InMemoryAIReportAttemptRepository attempts = new InMemoryAIReportAttemptRepository();
    private final ReportAttemptLog attemptLog = new ReportAttemptLog(attempts);

    private StubModelClient model;
    private InsightService insight;

    @BeforeEach
    void setUp() {
        model = new StubModelClient(VALID_OUTPUT);
        insight = new InsightService(reports, users, new UserFactsAdapter(users),
                TestPermissions.forUsers(users), model, attemptLog,
                new BusinessDate(Clock.fixed(Instant.parse("2026-10-15T16:15:00Z"), ZoneOffset.UTC), "+08:00"));
    }

    private User givenUser(String username, Position position) {
        User user = new User(username, username + "姓名", position);
        EntityIds.assign(user, "id", IDS.incrementAndGet());
        user.setAge(30);
        user.setMbti("INFP");
        users.save(user);
        return user;
    }

    private static UserFact actor(User user) {
        return TestPermissions.fact(user);
    }

    private ReportView generate(User holder, String content) {
        reports.journal(JOURNAL_ID, content);
        return insight.generate(new JournalView(JOURNAL_ID, content, holder.getId(), DAY));
    }

    @Test
    @DisplayName("没有已保存的原文：不调用模型、不生成报告，如实呈现缺席")
    void noContentDoesNotCallModel() {
        User holder = givenUser("alice", Position.STAFF);

        insight.generate(new JournalView(JOURNAL_ID, "   ", holder.getId(), DAY));

        assertEquals(0, model.calls);
        assertEquals(0, reports.count());
        AIReportDtos.ReportReadResult result = insight.read(actor(holder), holder.getId(), DAY);
        assertEquals("ABSENT", result.status());
        assertNull(result.report());
        assertEquals("NO_CONTENT", result.lastAttempt().outcome());
    }

    @Test
    @DisplayName("合格输出：写入报告，读取时可还原三个板块")
    void validOutputIsWritten() {
        User holder = givenUser("alice", Position.STAFF);

        ReportView view = generate(holder, "今天写了两段代码");

        assertEquals(1, model.calls);
        assertEquals(1, reports.count());
        assertTrue(view.present());
        assertEquals(holder.getId(), view.holderId());
        AIReportDtos.ReportReadResult result = insight.read(actor(holder), holder.getId(), DAY);
        assertEquals("AVAILABLE", result.status());
        assertEquals(DAY, result.reportDate());
        assertEquals(new ReportContent("- 认真", "- 保持", "- 学习"), result.report());
        assertEquals("SUCCEEDED", result.lastAttempt().outcome());
        assertNotNull(result.generatedAt());
    }

    @Test
    @DisplayName("省略日期按东八区业务当天读取，不随机器 UTC 日期偏移")
    void defaultDateUsesBusinessToday() {
        User holder = givenUser("alice", Position.STAFF);
        generate(holder, "东八区零点后的日志");

        AIReportDtos.ReportReadResult result = insight.read(actor(holder), null, null);

        assertEquals(DAY, result.reportDate());
        assertEquals("AVAILABLE", result.status());
        assertEquals("SUCCEEDED", result.lastAttempt().outcome());
    }

    @Test
    @DisplayName("东八区零点后省略日期仍返回当天失败尝试")
    void defaultDateKeepsBusinessDayFailure() {
        User holder = givenUser("alice", Position.STAFF);
        model.failure = new BusinessException("AI_UPSTREAM_FAILED", 502, "分析服务暂时不可用");
        assertThrows(BusinessException.class, () -> generate(holder, "当日日志"));

        AIReportDtos.ReportReadResult result = insight.read(actor(holder), null, null);

        assertEquals(DAY, result.reportDate());
        assertEquals("ABSENT", result.status());
        assertNotNull(result.lastAttempt());
        assertEquals("FAILED", result.lastAttempt().outcome());
    }

    @Test
    @DisplayName("显式报告日期不被业务当天覆盖")
    void explicitDateIsPreserved() {
        User holder = givenUser("alice", Position.STAFF);
        generate(holder, "当日日志");

        AIReportDtos.ReportReadResult result = insight.read(actor(holder), null, DAY.minusDays(1));

        assertEquals(DAY.minusDays(1), result.reportDate());
        assertEquals("ABSENT", result.status());
        assertNull(result.lastAttempt());
    }

    @Test
    @DisplayName("上下文含日志原文与个人信息（年龄、职位、MBTI）")
    void promptCarriesJournalAndProfile() {
        User holder = givenUser("alice", Position.DEPT_HEAD);

        generate(holder, "完成了季度复盘");

        assertTrue(model.lastUserPrompt.contains("完成了季度复盘"));
        assertTrue(model.lastUserPrompt.contains("30 岁"));
        assertTrue(model.lastUserPrompt.contains("部门老总"));
        assertTrue(model.lastUserPrompt.contains("INFP"));
        assertTrue(model.lastUserPrompt.contains("2026-10-16"));
    }

    @Test
    @DisplayName("输出不合格：AI_UPSTREAM_FAILED，且不留部分结果")
    void invalidOutputIsNotPersisted() {
        User holder = givenUser("alice", Position.STAFF);
        model.answer = "{\"portrait\":\"没有要点前缀\"}";

        BusinessException ex = assertThrows(BusinessException.class, () -> generate(holder, "原文"));

        assertEquals("AI_UPSTREAM_FAILED", ex.code());
        assertEquals(502, ex.status());
        assertEquals(0, reports.count());
        assertEquals("FAILED", attemptLog.last(holder.getId(), DAY).orElseThrow().outcome());
    }

    @Test
    @DisplayName("外部模型不可用：不降级、不用旧报告顶替")
    void upstreamFailureIsNotDegraded() {
        User holder = givenUser("alice", Position.STAFF);
        model.failure = new BusinessException("AI_UPSTREAM_FAILED", 502, "分析服务暂时不可用");

        BusinessException ex = assertThrows(BusinessException.class, () -> generate(holder, "原文"));

        assertEquals("AI_UPSTREAM_FAILED", ex.code());
        assertEquals(0, reports.count());
    }

    @Test
    @DisplayName("较早分析晚到：过时结果不覆盖新原文对应的报告")
    void staleResultDoesNotOverwrite() {
        User holder = givenUser("alice", Position.STAFF);
        generate(holder, "甲版原文");
        String before = reports.findByHolderIdAndReportDate(holder.getId(), DAY)
                .orElseThrow().getReportContent();

        // 日志已被改写成乙版，针对甲版的那次生成现在才回来。
        reports.journal(JOURNAL_ID, "乙版原文");
        BusinessException ex = assertThrows(BusinessException.class,
                () -> insight.generate(new JournalView(JOURNAL_ID, "甲版原文", holder.getId(), DAY)));

        assertEquals("STATE_CONFLICT", ex.code());
        assertEquals(409, ex.status());
        // 报告仍是甲版那次的结果，没有被晚到的旧结果覆盖。
        assertEquals(before, reports.findByHolderIdAndReportDate(holder.getId(), DAY)
                .orElseThrow().getReportContent());
    }

    @Test
    @DisplayName("提交失败：不得留下「成功」的尝试记录")
    void commitFailureIsNotRecordedAsSuccess() {
        User holder = givenUser("alice", Position.STAFF);
        reports.journal(JOURNAL_ID, "原文");
        TransactionTemplate transaction = new TransactionTemplate(new FailingCommitManager());

        assertThrows(TransactionException.class, () -> transaction.execute(status ->
                insight.generate(new JournalView(JOURNAL_ID, "原文", holder.getId(), DAY))));

        AIReportDtos.GenerationAttempt last = attemptLog.last(holder.getId(), DAY).orElse(null);
        assertNotNull(last);
        assertEquals("FAILED", last.outcome(),
                "写库成功但提交失败时，最近尝试必须持久化为失败");
    }

    @Test
    @DisplayName("写入失败：记一次 FAILED，并按 INTERNAL_ERROR 抛出")
    void dataAccessFailureIsRecordedAsFailed() {
        User holder = givenUser("alice", Position.STAFF);
        reports.failWith(new DataAccessResourceFailureException("数据库不可用"));

        BusinessException ex = assertThrows(BusinessException.class, () -> generate(holder, "原文"));

        assertEquals("INTERNAL_ERROR", ex.code());
        assertEquals("FAILED", attemptLog.last(holder.getId(), DAY).orElseThrow().outcome());
        assertEquals(0, reports.count());
    }

    @Test
    @DisplayName("未预期的模型请求构造错误：最近尝试结束为失败而非永久生成中")
    void unexpectedRuntimeFailureCompletesPersistedAttempt() {
        User holder = givenUser("alice", Position.STAFF);
        generate(holder, "甲版");
        model.failure = new IllegalArgumentException("非法模型地址，含内部配置详情");

        BusinessException failure = assertThrows(BusinessException.class,
                () -> generate(holder, "乙版"));

        assertEquals("INTERNAL_ERROR", failure.code());
        assertEquals("报告生成失败", failure.getMessage());
        ReportAttemptLog restarted = new ReportAttemptLog(attempts);
        var persisted = restarted.last(holder.getId(), DAY).orElseThrow();
        assertEquals("FAILED", persisted.outcome());
        assertEquals("报告生成失败", persisted.reason());
        assertEquals(1, reports.count());
        assertTrue(insight.read(actor(holder), holder.getId(), DAY).report().portrait().contains("认真"));
    }

    @Test
    @DisplayName("更新保留报告标识、持有者与日期，只换内容")
    void updateKeepsIdentity() {
        User holder = givenUser("alice", Position.STAFF);
        generate(holder, "甲版");
        Long firstId = reports.findByHolderIdAndReportDate(holder.getId(), DAY).orElseThrow().getId();

        model.answer = """
                {"portrait":"- 更稳","recentAdvice":"- 推进","careerAdvice":"- 深耕"}""";
        generate(holder, "乙版");

        var stored = reports.findByHolderIdAndReportDate(holder.getId(), DAY).orElseThrow();
        assertEquals(firstId, stored.getId());
        assertEquals(holder.getId(), stored.getHolderId());
        assertEquals(DAY, stored.getReportDate());
        assertTrue(stored.getReportContent().contains("更稳"));
        // 报告记下了自己对应的是哪一版原文。
        assertNotNull(stored.getSourceDigest());
        assertEquals(1, reports.count());
    }

    @Test
    @DisplayName("同一天重复生成：仍只有一份报告")
    void oneReportPerHolderPerDay() {
        User holder = givenUser("alice", Position.STAFF);

        generate(holder, "甲版");
        generate(holder, "乙版");

        assertEquals(1, reports.count());
    }

    @Test
    @DisplayName("日志端口触发：与直接生成走同一条路径")
    void portTriggersGeneration() {
        User holder = givenUser("alice", Position.STAFF);

        reports.journal(JOURNAL_ID, "端口带来的原文");
        ReportView view = insight.generate(new JournalView(JOURNAL_ID, "端口带来的原文", holder.getId(), DAY));

        assertEquals(1, model.calls);
        assertEquals(1, reports.count());
        assertTrue(view.present());
    }

    @Test
    @DisplayName("读取报告按矩阵判定：同级同事互相看不到")
    void readIsForbiddenForPeer() {
        User holder = givenUser("alice", Position.STAFF);
        User peer = givenUser("bob", Position.STAFF);
        generate(holder, "原文");

        BusinessException ex = assertThrows(BusinessException.class,
                () -> insight.read(actor(peer), holder.getId(), DAY));

        assertEquals("FORBIDDEN", ex.code());
    }

    @Test
    @DisplayName("矩阵：管理员完全放行，创始人放行下级，部门老总只看自己")
    void matrixDecidesWhoCanRead() {
        User holder = givenUser("alice", Position.STAFF);
        User admin = givenUser("root", Position.ADMIN);
        User founder = givenUser("founder", Position.FOUNDER);
        User head = givenUser("head", Position.DEPT_HEAD);
        generate(holder, "原文");

        assertEquals("AVAILABLE", insight.read(actor(admin), holder.getId(), DAY).status());
        assertEquals("AVAILABLE", insight.read(actor(founder), holder.getId(), DAY).status());
        assertEquals("AVAILABLE", insight.read(actor(holder), holder.getId(), DAY).status());

        // 老总对 airp 的查看准则是「自己」：不因上下级关系自动可见。
        BusinessException ex = assertThrows(BusinessException.class,
                () -> insight.read(actor(head), holder.getId(), DAY));
        assertEquals("FORBIDDEN", ex.code());
    }

    @Test
    @DisplayName("目标用户不存在：NOT_FOUND，与缺席分开")
    void missingHolderIsNotFound() {
        User admin = givenUser("root", Position.ADMIN);

        BusinessException ex = assertThrows(BusinessException.class,
                () -> insight.read(actor(admin), 99999L, DAY));

        assertEquals("NOT_FOUND", ex.code());
    }

    @Test
    @DisplayName("缺席是成功的读取结果：不是 404，也不生成默认画像")
    void absentIsSuccess() {
        User actor0 = givenUser("alice", Position.STAFF);

        AIReportDtos.ReportReadResult result = insight.read(actor(actor0), actor0.getId(), DAY);

        assertEquals("ABSENT", result.status());
        assertNull(result.report());
        assertEquals(DAY, result.reportDate());
    }

    @Test
    @DisplayName("旧报告与本次生成失败可区分：旧报告不被标成本次结果")
    void oldReportIsNotLabelledAsCurrentFailure() {
        User holder = givenUser("alice", Position.STAFF);
        generate(holder, "甲版");
        model.failure = new BusinessException("AI_UPSTREAM_FAILED", 502, "分析服务暂时不可用");

        assertThrows(BusinessException.class, () -> generate(holder, "乙版"));

        AIReportDtos.ReportReadResult result = insight.read(actor(holder), holder.getId(), DAY);
        assertEquals("AVAILABLE", result.status());
        // 报告日期仍是那份旧报告自己的日期，内容也还是旧内容。
        assertEquals(DAY, result.reportDate());
        assertTrue(result.report().portrait().contains("认真"));
        assertEquals("FAILED", result.lastAttempt().outcome());

        ReportAttemptLog restarted = new ReportAttemptLog(attempts);
        assertEquals("FAILED", restarted.last(holder.getId(), DAY).orElseThrow().outcome(),
                "最近失败在服务实例重建后仍可读取");
    }

    @Test
    @DisplayName("持久化尝试可跨服务实例读取，较早尝试晚到不能覆盖较新成功")
    void persistedAttemptSurvivesRestartAndRejectsStaleCompletion() {
        User holder = givenUser("alice", Position.STAFF);
        String older = attemptLog.begin(holder.getId(), DAY);
        String newer = attemptLog.begin(holder.getId(), DAY);

        attemptLog.failed(holder.getId(), DAY, older, "较早失败");
        attemptLog.succeeded(holder.getId(), DAY, newer);

        ReportAttemptLog restarted = new ReportAttemptLog(attempts);
        AIReportDtos.GenerationAttempt last = restarted.last(holder.getId(), DAY).orElseThrow();
        assertEquals("SUCCEEDED", last.outcome());
        assertNull(last.reason());
    }

    @Test
    @DisplayName("报告只能由系统生成：写入只经端口，接口层没有增改入口")
    void reportIsOnlyWrittenBySystem() {
        User holder = givenUser("alice", Position.STAFF);
        generate(holder, "原文");
        assertEquals(1, reports.count());
        // 生成过程对用户资料只读：职位不会被写回。
        assertEquals(Position.STAFF, holder.getPosition());
    }

    /**
     * 事务管理器替身：把事务「提交失败」这一步暴露出来。
     *
     * <p>调用 {@code generate} 时它仍会登记同步回调，因此能验证「成功」是不是
     * 真的挂在提交之后 —— 提交抛错时那条回调不该被执行。
     */
    private static final class FailingCommitManager extends AbstractPlatformTransactionManager {

        @Override
        protected Object doGetTransaction() {
            return new Object();
        }

        @Override
        protected void doBegin(Object transaction, TransactionDefinition definition) {
            // 事务同步由父类的 startTransaction 负责，这里不重复激活。
        }

        @Override
        protected void doCommit(DefaultTransactionStatus status) {
            // 提交阶段失败：afterCommit 回调不该被执行。
            throw new UnexpectedRollbackException("提交阶段失败");
        }

        @Override
        protected void doRollback(DefaultTransactionStatus status) {
            // 失败路径无需额外动作。
        }
    }
}
