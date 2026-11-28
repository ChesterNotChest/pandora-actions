package com.pandora.server.tests.AIReportTest;
import com.pandora.server.services.AIReportModule.AiSchemas;
import com.pandora.server.services.AIReportModule.ExternalModelClient;
import com.pandora.server.services.AIReportModule.ReportJournalContext;
import com.pandora.server.services.shared.BusinessDate;
import com.pandora.server.tests.RolePermissionTest.TestPermissions;
import com.pandora.server.tests.UserTest.InMemoryUserRepository;
import com.pandora.server.tests.shared.EntityIds;

import com.pandora.server.services.AIReportModule.InsightOperations;

import com.pandora.server.services.CurrentJournalService;
import com.pandora.server.services.ReportAttemptService;


import com.pandora.server.services.TaskModule.TaskOperations;
import com.pandora.server.services.UserModule.UserFactsAdapter;
import com.pandora.server.requests.JournalView;
import com.pandora.server.schema.AIReport;
import com.pandora.server.schema.Position;
import com.pandora.server.schema.User;
import com.pandora.server.services.*;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import tools.jackson.databind.json.JsonMapper;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.*;
import java.util.LinkedHashMap;
import java.util.Map;
import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.mock;

/** 显式启用的真实模型人工验收；内存仓储不声称验证 MySQL 事务。 */
@EnabledIfEnvironmentVariable(named="AI_REAL_MODEL_TEST", matches="true")
public class ReportRevisionRealModelTest {
    @Test
    void correctsAttributionThroughRealModel() throws Exception {
        var users=new InMemoryUserRepository();
        var reports=new InMemoryAIReportRepository();
        var attempts=new ReportAttemptService(new InMemoryAIReportAttemptRepository());
        User holder=new User("local-report-review","本地验收用户",Position.TEAM_LEAD);
        EntityIds.assign(holder,"id",900101L);users.save(holder);
        LocalDate day=LocalDate.of(2026,10,21);
        String oldReport="""
            {"portrait":"- 本人亲自完成APK打包与分发，责任心强，能独立收尾", "recentAdvice":"- 整理本人打包命令，收集使用反馈", "careerAdvice":"- 从自己做包转向建立团队发布流程"}
            """;
        AIReport existing=new AIReport(holder.getId(),day,oldReport,"synthetic-old-version");reports.save(existing);
        String journal="今天把团队里面打包好的apk分发完毕了；反馈问卷已经下发，已经有20%的用户上传了使用感受。";
        reports.journal(77L,journal);
        ExternalModelClient client=new ExternalModelClient(required("AI_ACCEPTANCE_BASE_URL"),required("AI_ACCEPTANCE_API_KEY"),required("AI_ACCEPTANCE_MODEL"),
                Integer.parseInt(System.getenv().getOrDefault("AI_ACCEPTANCE_MAX_TOKENS","4096")),"json_object",15,180);
        InsightOperations service=new InsightOperations(reports,users,new UserFactsAdapter(users),TestPermissions.forUsers(users),client,attempts,
                new BusinessDate(Clock.fixed(Instant.parse("2026-10-21T03:00:00Z"),ZoneOffset.UTC),"+08:00"),mock(CurrentJournalService.class),
                new ReportJournalContext(mock(TaskOperations.class)));
        long started=System.nanoTime();
        var result=service.generate(new JournalView(77L,journal,holder.getId(),day));
        var stored=reports.findByHolderIdAndReportDate(holder.getId(),day).orElseThrow();
        Map<String,Object> evidence=new LinkedHashMap<>();
        evidence.put("model",required("AI_ACCEPTANCE_MODEL"));evidence.put("journal",journal);
        evidence.put("before",JsonMapper.builder().build().readTree(oldReport));
        evidence.put("after",result.content());evidence.put("sameReportId",existing.getId().equals(stored.getId()));
        evidence.put("durationMs",(System.nanoTime()-started)/1_000_000);
        Path out=Path.of(System.getenv().getOrDefault("AI_ACCEPTANCE_OUT","target/report-revision-real.json"));
        Files.createDirectories(out.toAbsolutePath().getParent());
        Files.writeString(out,JsonMapper.builder().build().writerWithDefaultPrettyPrinter().writeValueAsString(evidence));
        assertEquals(existing.getId(),stored.getId());assertEquals(1,reports.count());
        // 这些是该合成样例的客观失败信号；其余事实/建议区分仍按 rubric 人工核对。
        String text=AiSchemas.toJson(result.content());
        assertFalse(text.contains("本人亲自完成APK打包"),"旧个人归因尚未纠正");
        assertFalse(text.contains("自己做包"),"职业建议仍沿用失去依据的打包归因");
        assertFalse(text.contains("回收率偏低"),"没有目标与截止时间，不能判断回收率低");
        assertTrue(text.contains("问卷")||text.contains("反馈"));
    }
    private static String required(String name) {
        String value=System.getenv(name);assertNotNull(value,"缺少本地模型配置项 "+name);assertFalse(value.isBlank());return value;
    }
}
