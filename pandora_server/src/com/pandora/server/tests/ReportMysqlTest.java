package com.pandora.server.tests;

import com.pandora.server.repositories.*;
import com.pandora.server.requests.*;
import com.pandora.server.schema.*;
import com.pandora.server.services.*;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;
import java.time.LocalDate;
import java.util.concurrent.*;
import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

@SpringBootTest @ActiveProfiles("test")
@org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc
@EnabledIfEnvironmentVariable(named="PANDORA_MYSQL_TEST",matches="true")
class ReportMysqlTest {
    @Autowired JournalService service;
    @Autowired JournalWriter writer;
    @Autowired JournalReader reader;
    @Autowired ReportStore reports;
    @Autowired BusinessDate dates;
    @Autowired UserRepository users;
    @Autowired JdbcTemplate jdbc;
    @Autowired PlatformTransactionManager manager;
    @MockitoBean AiReportClient model;
    @Autowired org.springframework.test.web.servlet.MockMvc mvc;
    @Autowired tools.jackson.databind.ObjectMapper json;
    private static final String VALID="{\"portrait\":\"- 画像\",\"recentAdvice\":\"- 近期建议\",\"careerAdvice\":\"- 职业建议\"}";
    private User user(Role role) {
        return new TransactionTemplate(manager).execute(status->users.create(
                new User("报告测试",29,role,null,"INTJ"),"report-test".toCharArray()));
    }
    @Test void httpSeparatesSavedOriginalFromReportFailureAndOffersNoReportWrite() throws Exception {
        User owner=user(Role.EMPLOYEE);
        var login=mvc.perform(org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post("/api/auth/login")
                .with(request->{request.setRemoteAddr("report-"+owner.getId());return request;})
                .contentType(org.springframework.http.MediaType.APPLICATION_JSON)
                .content(json.writeValueAsString(java.util.Map.of("userId",owner.getId(),"password","report-test"))))
                .andExpect(org.springframework.test.web.servlet.result.MockMvcResultMatchers.status().isOk())
                .andReturn().getResponse().getContentAsString();
        String token="Bearer "+json.readTree(login).path("data").path("token").asText();
        when(model.generate(any())).thenThrow(ReportValidator.failed());
        mvc.perform(org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put("/api/journals/daily")
                .header("Authorization",token).contentType(org.springframework.http.MediaType.APPLICATION_JSON)
                .content(json.writeValueAsString(new JournalWrite(owner.getId(),dates.today(),"HTTP 原文"))))
                .andExpect(org.springframework.test.web.servlet.result.MockMvcResultMatchers.status().isBadGateway())
                .andExpect(org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath("$.data.saved").value(true))
                .andExpect(org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath("$.data.journal.content").value("HTTP 原文"))
                .andExpect(org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath("$.data.generation.success").value(false))
                .andExpect(org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath("$.error.code").value("AI_UPSTREAM_FAILED"));
        assertEquals("HTTP 原文",reader.recent(owner,owner.getId(),0,20).items().get(0).content());
        mvc.perform(org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put("/api/reports")
                .header("Authorization",token).contentType(org.springframework.http.MediaType.APPLICATION_JSON).content("{}"))
                .andExpect(org.springframework.test.web.servlet.result.MockMvcResultMatchers.status().isMethodNotAllowed());
        assertFalse(reports.read(owner,owner.getId(),dates.today()).present());
    }
    @Test void committedOriginalAndContextReachModelThenReportKeepsIdentity() {
        User owner=user(Role.EMPLOYEE); LocalDate today=dates.today(); String original="  原文\n@任务 23\n不得拆解  ";
        when(model.generate(any())).thenAnswer(call->{
            ReportInput input=call.getArgument(0);
            assertEquals(owner.getId(),input.holderId()); assertEquals(29,input.age());
            assertEquals(Role.EMPLOYEE,input.role()); assertEquals("INTJ",input.mbti());
            assertEquals(original,input.journals().get(0).content());
            // 使用独立 JDBC 连接，证明原文事务已提交，而非仅在持久化上下文可见。
            assertEquals(original,jdbc.queryForObject("select content from journal where creator_id=? and business_date=?",
                    String.class,owner.getId(),today));
            return VALID;
        });
        JournalSaveResult first=service.save(owner,owner.getId(),today,original);
        assertTrue(first.saved()); assertTrue(first.generation().success());
        ReportView report=reports.read(owner,owner.getId(),today); assertTrue(report.present());
        assertEquals("SUCCESS",report.latestGenerationCode());
        doReturn(VALID.replace("画像","新画像")).when(model).generate(any());
        JournalSaveResult updated=service.save(owner,owner.getId(),today,"第二版");
        assertEquals(first.journal().id(),updated.journal().id());
        assertEquals(report.id(),updated.generation().report().id());
        assertEquals("第二版",reader.get(owner,first.journal().id()).content());
    }
    @Test void generationFailurePreservesSavedOriginalAndOldReportWithoutPretendingSuccess() {
        User owner=user(Role.EMPLOYEE); LocalDate today=dates.today();
        when(model.generate(any())).thenReturn(VALID);
        ReportView old=service.save(owner,owner.getId(),today,"原先").generation().report();
        when(model.generate(any())).thenReturn("{\"portrait\":null}");
        JournalSaveResult result=service.save(owner,owner.getId(),today,"已保存但报告失败");
        assertTrue(result.saved()); assertFalse(result.generation().success());
        assertEquals(502,result.generation().status()); assertNull(result.generation().report());
        assertEquals("已保存但报告失败",reader.get(owner,result.journal().id()).content());
        ReportView read=reports.read(owner,owner.getId(),today);
        assertEquals(old.id(),read.id()); assertEquals(old.content(),read.content());
        assertEquals("AI_UPSTREAM_FAILED",read.latestGenerationCode());
    }
    @Test void originFailureNeverCallsModelAndNoJournalMeansNoReport() {
        User owner=user(Role.EMPLOYEE), peer=user(Role.EMPLOYEE); LocalDate today=dates.today();
        assertFalse(reports.read(owner,owner.getId(),today).present()); verifyNoInteractions(model);
        assertThrows(BusinessException.class,()->service.save(peer,owner.getId(),today,"越权"));
        assertThrows(BusinessException.class,()->service.save(owner,owner.getId(),today.minusDays(1),"历史"));
        verifyNoInteractions(model);
        String trigger="journal_test_fail_"+owner.getId();
        jdbc.execute("CREATE TRIGGER "+trigger+" BEFORE INSERT ON journal FOR EACH ROW BEGIN IF NEW.creator_id="
                +owner.getId()+" THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='test failure'; END IF; END");
        try {
            assertThrows(Exception.class,()->service.save(owner,owner.getId(),today,"存储失败"));
            verifyNoInteractions(model);
            assertEquals(0,jdbc.queryForObject("select count(*) from journal where creator_id=?",Integer.class,owner.getId()));
        } finally { jdbc.execute("DROP TRIGGER "+trigger); }
    }
    @Test void staleModelResultCannotOverwriteNewSavedVersion() throws Exception {
        User owner=user(Role.EMPLOYEE); LocalDate today=dates.today();
        CountDownLatch entered=new CountDownLatch(1),release=new CountDownLatch(1);
        when(model.generate(any())).thenAnswer(call->{
            ReportInput input=call.getArgument(0);
            if(input.journals().get(0).content().equals("甲")) { entered.countDown(); assertTrue(release.await(15,TimeUnit.SECONDS)); }
            return VALID;
        });
        ExecutorService pool=Executors.newSingleThreadExecutor();
        try {
            Future<JournalSaveResult> old=pool.submit(()->service.save(owner,owner.getId(),today,"甲"));
            assertTrue(entered.await(15,TimeUnit.SECONDS));
            JournalSaveResult newer=service.save(owner,owner.getId(),today,"乙"); assertTrue(newer.generation().success());
            release.countDown(); JournalSaveResult stale=old.get(15,TimeUnit.SECONDS);
            assertTrue(stale.saved()); assertEquals(409,stale.generation().status());
            assertEquals("乙",reader.get(owner,newer.journal().id()).content());
            assertEquals("SUCCESS",reports.read(owner,owner.getId(),today).latestGenerationCode());
            assertEquals(1,jdbc.queryForObject("select count(*) from ai_report where holder_id=? and business_date=?",
                    Integer.class,owner.getId(),today));
        } finally { release.countDown(); pool.shutdownNow(); }
    }
    @Test void reportPersistenceFailureRollsBackReportOnly() {
        User owner=user(Role.EMPLOYEE); LocalDate today=dates.today(); when(model.generate(any())).thenReturn(VALID);
        String trigger="report_test_fail_"+owner.getId();
        jdbc.execute("CREATE TRIGGER "+trigger+" BEFORE INSERT ON ai_report FOR EACH ROW BEGIN IF NEW.holder_id="
                +owner.getId()+" THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='test failure'; END IF; END");
        try {
            JournalSaveResult result=service.save(owner,owner.getId(),today,"保留原文");
            assertTrue(result.saved()); assertEquals(500,result.generation().status());
            assertEquals("INTERNAL_ERROR",result.generation().code());
            assertEquals("保留原文",reader.get(owner,result.journal().id()).content());
            ReportView report=reports.read(owner,owner.getId(),today);
            assertFalse(report.present()); assertEquals("INTERNAL_ERROR",report.latestGenerationCode());
        } finally { jdbc.execute("DROP TRIGGER "+trigger); }
    }
    @Test void reportReadUsesAirpRatherThanJournalHierarchy() {
        User owner=user(Role.EMPLOYEE),head=user(Role.DEPARTMENT_HEAD),founder=user(Role.FOUNDER),admin=user(Role.ADMIN);
        LocalDate today=dates.today(); when(model.generate(any())).thenReturn(VALID);
        service.save(owner,owner.getId(),today,"原文");
        assertTrue(reports.read(founder,owner.getId(),today).present());
        assertTrue(reports.read(admin,owner.getId(),today).present());
        assertEquals(403,assertThrows(BusinessException.class,()->reports.read(head,owner.getId(),today)).status());
        assertEquals(404,assertThrows(BusinessException.class,()->reports.read(admin,Long.MAX_VALUE,today)).status());
    }
}
