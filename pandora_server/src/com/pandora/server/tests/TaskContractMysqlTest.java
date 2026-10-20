package com.pandora.server.tests;

import com.pandora.server.requests.TaskCreateRequest;
import com.pandora.server.requests.TaskEditRequest;
import com.pandora.server.schema.Role;
import com.pandora.server.services.ApiException;
import com.pandora.server.services.TaskService;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.annotation.Import;
import org.springframework.test.context.ActiveProfiles;

import java.time.LocalDateTime;
import java.util.List;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/** 真实事务、JPQL 与 InnoDB 锁；不以模拟仓储证明原子性。 */
@SpringBootTest
@ActiveProfiles("test")
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
@Import(ModuleTestConfiguration.class)
class TaskContractMysqlTest {
    @Autowired TaskService tasks;
    @Autowired ModuleTestConfiguration.TestUsers users;
    private static final LocalDateTime START = LocalDateTime.of(2026, 10, 1, 0, 0);

    private long create(long actor, String name) {
        return tasks.create(actor, new TaskCreateRequest(name, "searchable detail",
                START, START.plusDays(30), List.of())).task().id();
    }

    @Test
    void failedAssigneeChangeRollsBackContentAlreadyFlushedByRelationLookup() {
        var admin = users.create(Role.ADMIN);
        String name = "atomic-" + UUID.randomUUID();
        long id = create(admin.id(), name);
        assertThrows(ApiException.class, () -> tasks.edit(admin.id(), id,
                new TaskEditRequest("must roll back", "new detail", START, START.plusDays(2),
                        List.of(Long.MAX_VALUE))));
        var actual = tasks.detail(admin.id(), id);
        assertEquals(name, actual.name());
        assertEquals("searchable detail", actual.detail());
        assertEquals(START.plusDays(30), actual.endTime());
        assertTrue(actual.assigneeIds().isEmpty());
    }

    @Test
    void filtersApplyBeforePaginationAndDatesUseIntervalIntersection() {
        var admin = users.create(Role.ADMIN);
        String keyword = "calendar-" + UUID.randomUUID();
        create(admin.id(), keyword + " first");
        create(admin.id(), keyword + " second");
        create(admin.id(), "unrelated-" + UUID.randomUUID());
        var page = tasks.list(admin.id(), null, keyword, START.plusDays(10),
                START.plusDays(11), 0, 1);
        assertEquals(2, page.total());
        assertEquals(1, page.items().size());
        assertFalse(page.last());
        assertNotNull(page.items().get(0).createdTime());
        assertEquals(0, tasks.list(admin.id(), null, keyword, START.plusDays(31),
                START.plusDays(32), 0, 20).total());
        assertEquals(2, tasks.list(admin.id(), null, keyword, START.plusDays(30),
                START.plusDays(30), 0, 20).total());
        assertThrows(ApiException.class, () -> tasks.list(admin.id(), null, keyword,
                START.plusDays(2), START, 0, 20));
    }
}
