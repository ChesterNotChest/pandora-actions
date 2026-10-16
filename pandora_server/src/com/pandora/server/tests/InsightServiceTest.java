package com.pandora.server.tests;

import com.pandora.server.requests.AIReportDtos;
import com.pandora.server.requests.ReportContent;
import com.pandora.server.schema.AccessTarget;
import com.pandora.server.schema.PermissionEntity.Operation;
import com.pandora.server.schema.PermissionEntity.Resource;
import com.pandora.server.schema.Position;
import com.pandora.server.schema.User;
import com.pandora.server.services.ApiException;
import com.pandora.server.services.ExternalModelClient;
import com.pandora.server.services.InsightService;
import com.pandora.server.services.JournalContentSavedEvent;
import com.pandora.server.services.PermissionService;
import com.pandora.server.services.ReportAttemptLog;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.time.LocalDate;
import java.util.concurrent.atomic.AtomicLong;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 报告生成与读取：无原文不生成、不降级、人日唯一、过时结果不覆盖、缺席与失败可区分。
 */
class InsightServiceTest {

    private static final LocalDate DAY = LocalDate.of(2026, 10, 16);

    private static final String VALID_OUTPUT = """
            {"portrait":"- 认真","recentAdvice":"- 保持","careerAdvice":"- 学习"}""";

    private static final AtomicLong IDS = new AtomicLong(4000);

    /** 替身模型：记录调用次数与提示词，输出可控。 */
    private static final class StubModelClient extends ExternalModelClient {

        private String answer;
        private ApiException failure;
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
    private final InMemoryRolePermissionRepository matrix = new InMemoryRolePermissionRepository();
    private final ReportAttemptLog attemptLog = new ReportAttemptLog();

    private StubModelClient model;
    private PermissionService permissions;
    private InsightService insight;

    @BeforeEach
    void setUp() {
        for (Position position : Position.values()) {
            matrix.add(position, "stp:edit:airp");
        }
        matrix.add(Position.ADMIN, "mng:view:airp");
        matrix.add(Position.FOUNDER, "hie:view:airp");
        matrix.add(Position.DEPT_HEAD, "slf:view:airp");
        matrix.add(Position.TEAM_LEAD, "slf:view:airp");
        matrix.add(Position.STAFF, "slf:view:airp");
        permissions = new PermissionService(matrix);
        permissions.loadAndVerify();

        model = new StubModelClient(VALID_OUTPUT);
        insight = new InsightService(reports, users, permissions, model, attemptLog);
    }

    private User givenUser(String username, Position position) {
        User user = new User(username, username + "姓名", position);
        EntityIds.assign(user, "id", IDS.incrementAndGet());
        user.setAge(30);
        user.setMbti("INFP");
        users.save(user);
        return user;
    }

    @Test
    @DisplayName("没有已保存的原文：不调用模型、不生成报告，如实呈现缺席")
    void noContentDoesNotCallModel() {
        User holder = givenUser("alice", Position.STAFF);

        insight.generate(holder.getId(), DAY, "   ", 1L);

        assertEquals(0, model.calls);
        assertEquals(0, reports.count());
        AIReportDtos.ReportReadResult result = insight.read(holder, holder.getId(), DAY);
        assertEquals("ABSENT", result.status());
        assertNull(result.report());
        assertEquals("NO_CONTENT", result.lastAttempt().outcome());
    }

    @Test
    @DisplayName("合格输出：写入报告，读取时可还原三个板块")
    void validOutputIsWritten() {
        User holder = givenUser("alice", Position.STAFF);

        insight.generate(holder.getId(), DAY, "今天写了两段代码", 100L);

        assertEquals(1, model.calls);
        assertEquals(1, reports.count());
        AIReportDtos.ReportReadResult result = insight.read(holder, holder.getId(), DAY);
        assertEquals("AVAILABLE", result.status());
        assertEquals(DAY, result.reportDate());
        assertEquals(new ReportContent("- 认真", "- 保持", "- 学习"), result.report());
        assertEquals("SUCCEEDED", result.lastAttempt().outcome());
        assertNotNull(result.generatedAt());
    }

    @Test
    @DisplayName("上下文含日志原文与个人信息（年龄、职位、MBTI）")
    void promptCarriesJournalAndProfile() {
        User holder = givenUser("alice", Position.DEPT_HEAD);

        insight.generate(holder.getId(), DAY, "完成了季度复盘", 100L);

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

        ApiException ex = assertThrows(ApiException.class,
                () -> insight.generate(holder.getId(), DAY, "原文", 100L));

        assertEquals(ApiException.AI_UPSTREAM_FAILED, ex.getCode());
        assertEquals(502, ex.getStatus().value());
        assertEquals(0, reports.count());
        assertEquals("FAILED", attemptLog.last(holder.getId(), DAY).orElseThrow().outcome());
    }

    @Test
    @DisplayName("外部模型不可用：不降级、不用旧报告顶替")
    void upstreamFailureIsNotDegraded() {
        User holder = givenUser("alice", Position.STAFF);
        model.failure = ApiException.aiUpstreamFailed("分析服务暂时不可用");

        ApiException ex = assertThrows(ApiException.class,
                () -> insight.generate(holder.getId(), DAY, "原文", 100L));

        assertEquals(ApiException.AI_UPSTREAM_FAILED, ex.getCode());
        assertEquals(0, reports.count());
    }

    @Test
    @DisplayName("过时的生成结果：不覆盖新原文对应的报告，且明确区分")
    void staleResultDoesNotOverwrite() {
        User holder = givenUser("alice", Position.STAFF);
        insight.generate(holder.getId(), DAY, "甲版原文", 5000L);
        String before = reports.findByHolderIdAndReportDate(holder.getId(), DAY)
                .orElseThrow().getReportContent();

        ApiException ex = assertThrows(ApiException.class,
                () -> insight.generate(holder.getId(), DAY, "乙版原文", 1000L));

        assertEquals(ApiException.STATE_CONFLICT, ex.getCode());
        assertEquals(409, ex.getStatus().value());
        // 连模型都不调用：这一版已经被取代，生成出来也只会被丢掉。
        assertEquals(1, model.calls);
        assertEquals(before, reports.findByHolderIdAndReportDate(holder.getId(), DAY)
                .orElseThrow().getReportContent());
    }

    @Test
    @DisplayName("更新保留报告标识、持有者与日期，只换内容")
    void updateKeepsIdentity() {
        User holder = givenUser("alice", Position.STAFF);
        insight.generate(holder.getId(), DAY, "甲版", 1000L);
        Long firstId = reports.findByHolderIdAndReportDate(holder.getId(), DAY).orElseThrow().getId();

        model.answer = """
                {"portrait":"- 更稳","recentAdvice":"- 推进","careerAdvice":"- 深耕"}""";
        insight.generate(holder.getId(), DAY, "乙版", 2000L);

        var stored = reports.findByHolderIdAndReportDate(holder.getId(), DAY).orElseThrow();
        assertEquals(firstId, stored.getId());
        assertEquals(holder.getId(), stored.getHolderId());
        assertEquals(DAY, stored.getReportDate());
        assertTrue(stored.getReportContent().contains("更稳"));
        assertEquals(1, reports.count());
    }

    @Test
    @DisplayName("同一天重复生成：仍只有一份报告")
    void oneReportPerHolderPerDay() {
        User holder = givenUser("alice", Position.STAFF);

        insight.generate(holder.getId(), DAY, "甲版", 1000L);
        insight.generate(holder.getId(), DAY, "乙版", 2000L);

        assertEquals(1, reports.count());
    }

    @Test
    @DisplayName("日志事件触发：与直接生成走同一条路径")
    void eventTriggersGeneration() {
        User holder = givenUser("alice", Position.STAFF);

        insight.onJournalSaved(new JournalContentSavedEvent(holder.getId(), DAY, "事件带来的原文", 100L));

        assertEquals(1, model.calls);
        assertEquals(1, reports.count());
    }

    @Test
    @DisplayName("可见范围由 airp 的查看配置决定：员工看不到别人的报告")
    void staffCannotReadOthersReport() {
        User holder = givenUser("alice", Position.STAFF);
        User peer = givenUser("bob", Position.STAFF);
        insight.generate(holder.getId(), DAY, "原文", 100L);

        ApiException ex = assertThrows(ApiException.class,
                () -> insight.read(peer, holder.getId(), DAY));

        assertEquals(ApiException.FORBIDDEN, ex.getCode());
    }

    @Test
    @DisplayName("管理员完全放行；当事人始终能看自己的")
    void adminAndOwnerCanRead() {
        User holder = givenUser("alice", Position.STAFF);
        User admin = givenUser("root", Position.ADMIN);
        insight.generate(holder.getId(), DAY, "原文", 100L);

        assertEquals("AVAILABLE", insight.read(admin, holder.getId(), DAY).status());
        assertEquals("AVAILABLE", insight.read(holder, holder.getId(), DAY).status());
    }

    @Test
    @DisplayName("创始人放行自己或下级；对同级不放行")
    void founderReadsSubordinatesOnly() {
        User founder = givenUser("founder", Position.FOUNDER);
        User peer = givenUser("otherFounder", Position.FOUNDER);
        User staff = givenUser("alice", Position.STAFF);
        insight.generate(peer.getId(), DAY, "原文", 100L);
        insight.generate(staff.getId(), DAY, "原文", 100L);

        assertEquals("AVAILABLE", insight.read(founder, staff.getId(), DAY).status());
        assertThrows(ApiException.class, () -> insight.read(founder, peer.getId(), DAY));
    }

    @Test
    @DisplayName("目标用户不存在：NOT_FOUND，与缺席分开")
    void missingHolderIsNotFound() {
        User actor = givenUser("root", Position.ADMIN);

        ApiException ex = assertThrows(ApiException.class, () -> insight.read(actor, 99999L, DAY));

        assertEquals(ApiException.NOT_FOUND, ex.getCode());
    }

    @Test
    @DisplayName("缺席是成功的读取结果：不是 404，也不生成默认画像")
    void absentIsSuccess() {
        User actor = givenUser("alice", Position.STAFF);

        AIReportDtos.ReportReadResult result = insight.read(actor, actor.getId(), DAY);

        assertEquals("ABSENT", result.status());
        assertNull(result.report());
        assertEquals(DAY, result.reportDate());
    }

    @Test
    @DisplayName("旧报告与本次生成失败可区分：旧报告不被标成本次结果")
    void oldReportIsNotLabelledAsCurrentFailure() {
        User holder = givenUser("alice", Position.STAFF);
        insight.generate(holder.getId(), DAY, "甲版", 1000L);
        model.failure = ApiException.aiUpstreamFailed("分析服务暂时不可用");

        assertThrows(ApiException.class, () -> insight.generate(holder.getId(), DAY, "乙版", 2000L));

        AIReportDtos.ReportReadResult result = insight.read(holder, holder.getId(), DAY);
        assertEquals("AVAILABLE", result.status());
        // 报告日期仍是那份旧报告自己的日期，内容也还是旧内容。
        assertEquals(DAY, result.reportDate());
        assertTrue(result.report().portrait().contains("认真"));
        assertEquals("FAILED", result.lastAttempt().outcome());
    }

    @Test
    @DisplayName("报告不被用户直接增改：airp 的 edit 对全部职位拦截，系统生成不受其约束")
    void reportEditIsBlockedForEveryone() {
        for (Position position : Position.values()) {
            User actor = givenUser("actor" + position.name(), position);
            assertFalse(permissions.allows(actor, Resource.AIRP, Operation.EDIT,
                    AccessTarget.ownedBy(actor.getId(), actor.getPosition())),
                    position.label() + " 不应被放行直接增改报告");
        }
        // 系统生成走的是服务入口，不经这道拦截。
        User holder = givenUser("alice", Position.STAFF);
        insight.generate(holder.getId(), DAY, "原文", 100L);
        assertEquals(1, reports.count());
    }
}
