package com.pandora.server.tests.AdminAuditLogTest;

import com.pandora.server.tests.shared.ModuleTestConfiguration;

import com.pandora.server.repositories.AdminAuditLogRepository.BusinessAuditLogRepository;
import com.pandora.server.schema.Role;
import com.pandora.server.services.TagService;
import com.pandora.server.requests.TagWrite;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.annotation.Import;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.bean.override.mockito.MockitoSpyBean;

import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.doThrow;

/**
 * 审计追加失败必须回滚业务；不允许“业务已提交但没有审计”。
 */
@SpringBootTest
@ActiveProfiles("test")
@Import(ModuleTestConfiguration.class)
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
public class AuditAtomicityMysqlTest {

    @Autowired ModuleTestConfiguration.TestUsers users;
    @Autowired TagService tags;
    @Autowired JdbcTemplate jdbc;
    @MockitoSpyBean BusinessAuditLogRepository auditLogs;

    @Test void auditFailureRollsBackBusinessChange() {
        var founder = users.create(Role.FOUNDER);
        String name = "原子标签-" + UUID.randomUUID();
        doThrow(new IllegalStateException("审计存储不可用")).when(auditLogs).save(any());

        assertThrows(org.springframework.dao.InvalidDataAccessApiUsageException.class,
                () -> tags.create(founder, new TagWrite(name, "#123456")));

        assertEquals(0, jdbc.queryForObject(
                "select count(*) from tag where content=?", Long.class, name),
                "审计失败时标签必须回滚");
        assertEquals(0, jdbc.queryForObject(
                "select count(*) from business_audit_log where action_code='TAG_CREATE' "
                        + "and target_id in (select tag_id from tag where content=?)",
                Long.class, name));
    }
}
