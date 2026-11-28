package com.pandora.server.tests.JournalTest;
import com.pandora.server.tests.shared.ModuleTestConfiguration;

import static org.mockito.Mockito.mock;
import com.pandora.server.services.JournalWriteService;


import com.pandora.server.requests.JournalSaveResult;
import com.pandora.server.requests.JournalSaveResult.GenerationResult;
import com.pandora.server.schema.Role;
import com.pandora.server.services.shared.BusinessDate;
import com.pandora.server.services.JournalModule.JournalReader;
import com.pandora.server.services.JournalService;
import com.pandora.server.services.JournalModule.JournalWriter;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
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

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;

@SpringBootTest
@ActiveProfiles("test")
@AutoConfigureMockMvc
@Import(ModuleTestConfiguration.class)
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
public class JournalReportBoundaryTest {

    @Autowired JournalService service;
    @Autowired JournalWriteService writer;
    @Autowired JournalService reader;
    @Autowired ModuleTestConfiguration.TestUsers users;
    @Autowired BusinessDate dates;
    @Autowired JdbcTemplate jdbc;
    @Autowired MockMvc mvc;
    @Autowired tools.jackson.databind.ObjectMapper json;

    @Test
    void saveReturnsBeforeModelAndOriginalIsAlreadyCommitted() throws Exception {
        jdbc.update("insert ignore into app_user(user_id, username, password_hash, real_name, position_name) "
                + "values (900001,'report-boundary','placeholder','边界测试','员工')");
        UserFact owner = new UserFact(900001L, Role.EMPLOYEE);
        users.role(900001L, Role.EMPLOYEE);
        String token = users.authorization(owner);
        String body = mvc.perform(put("/api/journals/daily").header("Authorization", token)
                        .contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsString(
                                Map.of("creatorId", owner.id(), "date", dates.today().toString(),
                                        "content", "已提交原文"))))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.success").value(true))
                .andExpect(jsonPath("$.data.saved").value(true))
                .andExpect(jsonPath("$.data.generation.accepted").value(true))
                .andExpect(jsonPath("$.data.generation.state").value("IN_PROGRESS"))
                .andExpect(jsonPath("$.data.generation.report").isEmpty())
                .andExpect(jsonPath("$.data.journal.content").value("已提交原文"))
                .andReturn().getResponse().getContentAsString();
        long id = json.readTree(body).path("data").path("journal").path("id").asLong();
        mvc.perform(get("/api/journals/" + id).header("Authorization", token))
                .andExpect(status().isOk()).andExpect(jsonPath("$.data.content").value("已提交原文"));

        JournalSaveResult rewritten = service.rewrite(owner, id, "失败后仍可改写");
        assertEquals(id, rewritten.journal().id());
        assertTrue(rewritten.saved());
        assertTrue(rewritten.generation().accepted());
        assertEquals("失败后仍可改写", reader.get(owner, id).content());
    }

    @Test
    void submitRunsOutsideOriginalTransactionAndFailureIsContained() {
        UserFact owner = users.create(Role.EMPLOYEE);

        JournalService boundary = new JournalService(writer, mock(JournalReader.class), saved -> {
            assertFalse(TransactionSynchronizationManager.isActualTransactionActive());
            // 独立 JDBC 连接在投递时已能读到已提交原文。
            assertEquals(saved.content(),
                    jdbc.queryForObject("select content from journal where id=?", String.class, saved.id()));
            return new GenerationResult(true, GenerationResult.IN_PROGRESS, null, null);
        });
        JournalSaveResult accepted = boundary.save(owner, owner.id(), dates.today(), "原文");
        assertTrue(accepted.saved());
        assertTrue(accepted.generation().accepted());
        assertEquals(accepted.journal(), reader.get(owner, accepted.journal().id()));

        JournalSaveResult unexpected = new JournalService(writer, mock(JournalReader.class), saved -> {
            throw new IllegalStateException("外部故障");
        }).save(owner, owner.id(), dates.today(), "异常后原文");
        assertTrue(unexpected.saved());
        assertFalse(unexpected.generation().accepted());
        assertEquals("FAILED", unexpected.generation().state());
        assertEquals("INTERNAL_ERROR", unexpected.generation().code());
        assertNull(unexpected.generation().report());
        assertEquals("异常后原文", reader.get(owner, unexpected.journal().id()).content());

        JournalSaveResult rejected = new JournalService(writer, mock(JournalReader.class),
                saved -> new GenerationResult(false, GenerationResult.FAILED, "INTERNAL_ERROR", null))
                .save(owner, owner.id(), dates.today(), "队列拒绝仍保存");
        assertTrue(rejected.saved());
        assertFalse(rejected.generation().accepted());
        assertEquals("FAILED", rejected.generation().state());
        assertEquals("队列拒绝仍保存", reader.get(owner, rejected.journal().id()).content());
    }

    @Test
    void reportFailureKeepsSavedBodyAndStatus() {
        UserFact owner = users.create(Role.EMPLOYEE);
        JournalService boundary = new JournalService(writer, mock(JournalReader.class), saved -> {
            throw new IllegalStateException("模型不可用");
        });
        JournalSaveResult result = boundary.save(owner, owner.id(), dates.today(), "报告失败但原文保留");
        assertTrue(result.saved());
        assertFalse(result.generation().accepted());
        assertEquals(GenerationResult.FAILED, result.generation().state());
        assertEquals("报告失败但原文保留", reader.get(owner, result.journal().id()).content());
    }

    @Test
    void failedJournalWriteDoesNotSubmitReport() {
        UserFact owner = users.create(Role.EMPLOYEE);
        java.util.concurrent.atomic.AtomicInteger submissions = new java.util.concurrent.atomic.AtomicInteger();
        JournalService boundary = new JournalService(writer, mock(JournalReader.class), saved -> {
            submissions.incrementAndGet();
            return new GenerationResult(true, GenerationResult.IN_PROGRESS, null, null);
        });
        assertThrows(com.pandora.server.services.shared.BusinessException.class,
                () -> boundary.save(owner, owner.id(), dates.today(), "无效初始标签",
                        java.util.List.of(Long.MAX_VALUE)));
        assertEquals(0, submissions.get(), "写入失败不得投递报告");
    }
}
