package com.pandora.server.tests;

import com.pandora.server.repositories.UserRepository;
import com.pandora.server.requests.TaskCreateRequest;
import com.pandora.server.requests.TaskEditRequest;
import com.pandora.server.requests.TaskSummaryResponse;
import com.pandora.server.schema.AccountStatus;
import com.pandora.server.schema.Role;
import com.pandora.server.services.ApiException;
import com.pandora.server.services.TaskHomeService;
import com.pandora.server.services.TaskService;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.annotation.Import;
import org.springframework.data.domain.PageRequest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDateTime;
import java.util.List;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;

@SpringBootTest
@ActiveProfiles("test")
@Import(ModuleTestConfiguration.class)
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
class LiteralKeywordMysqlTest {
    @Autowired TaskService tasks;
    @Autowired TaskHomeService home;
    @Autowired UserRepository people;
    @Autowired ModuleTestConfiguration.TestUsers users;
    @Autowired JdbcTemplate jdbc;
    private static final LocalDateTime START = LocalDateTime.of(2026, 10, 1, 0, 0);

    @Test
    @Transactional
    void taskAndCompanyCandidateSearchTreatWildcardCharactersLiterally() {
        var admin = users.create(Role.ADMIN);
        String prefix = UUID.randomUUID().toString();
        for (String symbol : List.of("%", "_", "\\")) {
            String literal = prefix + symbol;
            long expected = tasks.create(admin.id(), new TaskCreateRequest(literal,
                    "literal keyword", START, START.plusDays(1), List.of())).task().id();
            tasks.create(admin.id(), new TaskCreateRequest(prefix + "other",
                    "literal keyword", START, START.plusDays(1), List.of()));
            assertEquals(List.of(expected), tasks.list(admin.id(), null, literal,
                    null, null, 0, 20).items().stream().map(TaskSummaryResponse::id).toList());
            assertEquals(List.of(expected), home.candidates(admin, literal, 0, 20)
                    .items().stream().map(TaskSummaryResponse::id).toList());
        }
    }

    @Test
    @Transactional
    void userSearchTreatsWildcardCharactersLiterally() {
        String prefix = UUID.randomUUID().toString();
        for (String symbol : List.of("%", "_", "\\")) {
            String literal = prefix + symbol;
            String login = UUID.randomUUID().toString();
            jdbc.update("insert into app_user(username,password_hash,real_name,position_name) values (?,'fixture',?,'员工')", login, literal);
            jdbc.update("insert into app_user(username,password_hash,real_name,position_name) values (?,'fixture',?,'员工')", UUID.randomUUID().toString(), prefix + "other");
            var page = people.searchByStatus(AccountStatus.ENABLED, literal, PageRequest.of(0, 20));
            assertEquals(1, page.getTotalElements());
            assertEquals(login, page.getContent().get(0).getUsername());
        }
    }

    @Test
    void atomicEditCanRemoveItsEditorsAssociationWithoutRollingBack() {
        var founder = users.create(Role.FOUNDER);
        var head = users.create(Role.DEPARTMENT_HEAD);
        long id = tasks.create(founder.id(), new TaskCreateRequest("Self-removal-" + UUID.randomUUID(),
                "before", START, START.plusDays(1), List.of(head.id()))).task().id();
        var result = tasks.edit(head.id(), id, new TaskEditRequest("Committed edit", "after",
                START, START.plusDays(2), List.of()));
        assertEquals("Committed edit", result.task().name());
        assertTrue(result.task().assigneeIds().isEmpty());
        assertNull(result.notice());
        assertThrows(ApiException.class, () -> tasks.detail(head.id(), id));
        var persisted = tasks.detail(founder.id(), id);
        assertEquals("Committed edit", persisted.name());
        assertEquals("after", persisted.detail());
        assertTrue(persisted.assigneeIds().isEmpty());
    }
}
