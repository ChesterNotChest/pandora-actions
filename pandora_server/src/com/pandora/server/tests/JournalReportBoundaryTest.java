package com.pandora.server.tests;

import com.pandora.server.ports.JournalReportPort;
import com.pandora.server.requests.*;
import com.pandora.server.schema.Role;
import com.pandora.server.services.*;
import com.pandora.server.services.PermissionEvaluator.UserFact;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Import;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.transaction.support.TransactionSynchronizationManager;
import java.util.Map;
import static org.junit.jupiter.api.Assertions.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

@SpringBootTest @ActiveProfiles("test") @AutoConfigureMockMvc
@Import(ModuleTestConfiguration.class)
@EnabledIfEnvironmentVariable(named="PANDORA_MYSQL_TEST",matches="true")
class JournalReportBoundaryTest {
    @Autowired JournalService service;
    @Autowired JournalWriter writer;
    @Autowired JournalReader reader;
    @Autowired JournalReportPort reports;
    @Autowired ModuleTestConfiguration.TestUsers users;
    @Autowired BusinessDate dates;
    @Autowired JdbcTemplate jdbc;
    @Autowired MockMvc mvc;
    @Autowired tools.jackson.databind.ObjectMapper json;

    @Test void defaultReportDependencyFailsAfterOriginalCommitAndHttpPreservesSavedData() throws Exception {
        // 报告模块已接真实实现：生成会读用户表取个人信息，故被分析人必须真的存在。
        jdbc.update("insert ignore into app_user(user_id, username, password_hash, real_name, position_name) "
                + "values (900001,'report-boundary','placeholder','边界测试','员工')");
        UserFact owner=new UserFact(900001L, Role.EMPLOYEE);
        users.role(900001L, Role.EMPLOYEE);
        String token=users.authorization(owner);
        String body=mvc.perform(put("/api/journals/daily").header("Authorization",token)
                .contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsString(
                        Map.of("creatorId",owner.id(),"date",dates.today().toString(),"content","已提交原文"))))
                .andExpect(status().isBadGateway())
                .andExpect(jsonPath("$.success").value(false))
                .andExpect(jsonPath("$.error.code").value("AI_UPSTREAM_FAILED"))
                .andExpect(jsonPath("$.data.saved").value(true))
                .andExpect(jsonPath("$.data.generation.success").value(false))
                .andExpect(jsonPath("$.data.generation.report").isEmpty())
                .andExpect(jsonPath("$.data.journal.content").value("已提交原文"))
                .andReturn().getResponse().getContentAsString();
        long id=json.readTree(body).path("data").path("journal").path("id").asLong();
        mvc.perform(get("/api/journals/"+id).header("Authorization",token))
                .andExpect(status().isOk()).andExpect(jsonPath("$.data.content").value("已提交原文"));
        JournalSaveResult rewritten=service.rewrite(owner,id,"失败后仍可改写");
        assertFalse(rewritten.generation().success());
        assertEquals(id,rewritten.journal().id());
        assertEquals("失败后仍可改写",reader.get(owner,id).content());
        assertThrows(BusinessException.class,()->reports.generate(rewritten.journal()));
    }

    @Test void reportPortRunsOutsideOriginalTransactionAndFailuresNeverRollItBack() {
        UserFact owner=users.create(Role.EMPLOYEE);
        for (int status : new int[]{502,422,409,500}) {
            JournalService boundary=new JournalService(writer,saved -> {
                assertFalse(TransactionSynchronizationManager.isActualTransactionActive());
                // 独立 JDBC 连接在报告调用时已能读到原文。
                assertEquals(saved.content(),jdbc.queryForObject("select content from journal where id=?",String.class,saved.id()));
                throw new BusinessException("BOUNDARY_FAILURE",status,"测试外部失败");
            });
            JournalSaveResult result=boundary.save(owner,owner.id(),dates.today(),"原文 "+status);
            assertTrue(result.saved()); assertFalse(result.generation().success());
            assertEquals(status,result.generation().status());
            assertEquals("BOUNDARY_FAILURE",result.generation().code());
            assertNull(result.generation().report());
            assertEquals(result.journal(),reader.get(owner,result.journal().id()));
        }
        JournalSaveResult unexpected=new JournalService(writer,saved -> { throw new IllegalStateException("外部故障"); })
                .save(owner,owner.id(),dates.today(),"异常后原文");
        assertEquals(500,unexpected.generation().status());
        assertEquals("INTERNAL_ERROR",unexpected.generation().code());
        assertEquals("异常后原文",reader.get(owner,unexpected.journal().id()).content());
        JournalSaveResult missing=new JournalService(writer,saved -> null)
                .save(owner,owner.id(),dates.today(),"空结果不能成功");
        assertFalse(missing.generation().success()); assertNull(missing.generation().report());
        ReportView supplied=new ReportView(true,1L,owner.id(),dates.today(),
                new ReportContent("测试画像","测试建议","测试职业建议"),"SUCCESS");
        JournalSaveResult success=new JournalService(writer,saved -> supplied)
                .save(owner,owner.id(),dates.today(),"测试替身返回结果");
        assertTrue(success.generation().success()); assertEquals(supplied,success.generation().report());
    }
}
