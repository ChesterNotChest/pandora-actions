package com.pandora.server.tests.TaskTest;
import com.pandora.server.tests.shared.ModuleTestConfiguration;



import com.pandora.server.requests.TaskCreateRequest;
import com.pandora.server.schema.Role;
import com.pandora.server.services.shared.ApiException;
import com.pandora.server.services.TaskService;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.annotation.Import;
import org.springframework.test.context.ActiveProfiles;

import java.time.Instant;
import java.time.LocalDateTime;
import java.time.ZoneOffset;
import java.time.temporal.ChronoUnit;
import java.util.List;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import com.pandora.server.services.shared.ErrorCode;
import com.pandora.server.requests.TaskReviewRequest;
import com.pandora.server.schema.TaskStatus;

/** 真实事务、JPQL 与 InnoDB 锁；不以模拟仓储证明原子性。 */
@SpringBootTest
@ActiveProfiles("test")
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
@Import(ModuleTestConfiguration.class)
public class TaskContractMysqlTest {
    @Autowired TaskService tasks;
    @Autowired ModuleTestConfiguration.TestUsers users;
    private static final LocalDateTime START = LocalDateTime.of(2026, 10, 1, 0, 0);
    private static final Instant START_INSTANT = START.toInstant(ZoneOffset.ofHours(8));

    private long create(long actor, String name) {
        return tasks.create(actor, users.inDepartment(actor, TaskFixture.createRequest(name, "searchable detail",
                START, START.plusDays(30), List.of()))).task().id();
    }

    @Test
    void filtersApplyBeforePaginationAndDatesUseIntervalIntersection() {
        users.create(Role.FOUNDER);
        var admin = users.create(Role.ADMIN);
        String keyword = "calendar-" + UUID.randomUUID();
        create(admin.id(), keyword + " first");
        create(admin.id(), keyword + " second");
        create(admin.id(), "unrelated-" + UUID.randomUUID());
        var page = tasks.list(admin.id(), null, keyword, START_INSTANT.plus(10, ChronoUnit.DAYS),
                START_INSTANT.plus(11, ChronoUnit.DAYS), 0, 1);
        assertEquals(2, page.total());
        assertEquals(1, page.items().size());
        assertFalse(page.last());
        assertNotNull(page.items().get(0).createdTime());
        assertEquals(0, tasks.list(admin.id(), null, keyword, START_INSTANT.plus(31, ChronoUnit.DAYS),
                START_INSTANT.plus(32, ChronoUnit.DAYS), 0, 20).total());
        assertEquals(2, tasks.list(admin.id(), null, keyword, START_INSTANT.plus(30, ChronoUnit.DAYS),
                START_INSTANT.plus(30, ChronoUnit.DAYS), 0, 20).total());
        assertThrows(ApiException.class, () -> tasks.list(admin.id(), null, keyword,
                START_INSTANT.plus(2, ChronoUnit.DAYS), START_INSTANT, 0, 20));
    }
    @Test
    void concurrentClosureDecisionsHaveOneWinner() throws Exception {
        var employee = users.create(Role.EMPLOYEE);
        var head = users.create(Role.DEPARTMENT_HEAD);
        var admin = users.create(Role.ADMIN);
        users.manage(head,employee);
        long id = create(employee.id(), "close-race-" + UUID.randomUUID());
        tasks.review(head.id(), id, com.pandora.server.requests.TaskReviewRequest.ReviewDecision.ACCEPT);
        tasks.terminate(employee.id(), id);
        var ready = new java.util.concurrent.CountDownLatch(2);
        var start = new java.util.concurrent.CountDownLatch(1);
        var pool = java.util.concurrent.Executors.newFixedThreadPool(2);
        try {
            var accept = pool.submit(() -> decideClosure(head.id(), id,
                    com.pandora.server.requests.TaskReviewRequest.ReviewDecision.ACCEPT, ready, start));
            var reject = pool.submit(() -> decideClosure(head.id(), id,
                    com.pandora.server.requests.TaskReviewRequest.ReviewDecision.REJECT, ready, start));
            org.junit.jupiter.api.Assertions.assertTrue(ready.await(10, java.util.concurrent.TimeUnit.SECONDS));
            start.countDown();
            assertEquals(1, accept.get(20, java.util.concurrent.TimeUnit.SECONDS)
                    + reject.get(20, java.util.concurrent.TimeUnit.SECONDS));
            var result = tasks.detail(employee.id(), id);
            org.junit.jupiter.api.Assertions.assertTrue(result.status() == com.pandora.server.schema.TaskStatus.CLOSED
                    || result.status() == com.pandora.server.schema.TaskStatus.IN_PROGRESS);
            assertEquals(result.status() == com.pandora.server.schema.TaskStatus.CLOSED,
                    result.completedTime() != null);
        } finally {
            start.countDown();
            pool.shutdownNow();
        }
    }

    private int decideClosure(long actor, long id,
            com.pandora.server.requests.TaskReviewRequest.ReviewDecision decision,
            java.util.concurrent.CountDownLatch ready, java.util.concurrent.CountDownLatch start)
            throws InterruptedException {
        ready.countDown();
        if (!start.await(10, java.util.concurrent.TimeUnit.SECONDS)) throw new AssertionError("race start timed out");
        try {
            tasks.review(actor, id, decision);
            return 1;
        } catch (ApiException conflict) {
            assertEquals(com.pandora.server.services.shared.ErrorCode.STATE_CONFLICT, conflict.getCode());
            return 0;
        }
    }
}
