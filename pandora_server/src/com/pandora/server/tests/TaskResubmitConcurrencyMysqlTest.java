package com.pandora.server.tests;

import com.pandora.server.repositories.TaskRepository;
import com.pandora.server.requests.TaskCreateRequest;
import com.pandora.server.requests.TaskEditRequest;
import com.pandora.server.requests.TaskReviewRequest.ReviewDecision;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.services.*;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.annotation.Import;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;

import java.time.LocalDateTime;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.*;

import static org.junit.jupiter.api.Assertions.*;

@SpringBootTest
@ActiveProfiles("test")
@Import(ModuleTestConfiguration.class)
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
class TaskResubmitConcurrencyMysqlTest {
    @Autowired TaskService tasks;
    @Autowired ModuleTestConfiguration.TestUsers users;
    @Autowired TaskRepository repository;
    @Autowired PlatformTransactionManager manager;
    @Autowired JdbcTemplate jdbc;

    @Test
    void concurrentResubmissionsKeepOnlyTheWinningContentAndAssignees() throws Exception {
        var creator = users.create(Role.EMPLOYEE);
        var reviewer = users.create(Role.ADMIN);
        var firstAssignee = users.create(Role.EMPLOYEE);
        var secondAssignee = users.create(Role.EMPLOYEE);
        LocalDateTime start = LocalDateTime.of(2026, 10, 1, 0, 0);
        long id = tasks.create(creator.id(), new TaskCreateRequest("Rejected-" + UUID.randomUUID(),
                "original", start, start.plusDays(1), List.of())).task().id();
        tasks.review(reviewer.id(), id, ReviewDecision.REJECT);
        CountDownLatch firstLocked = new CountDownLatch(1);
        CountDownLatch allowFirstCommit = new CountDownLatch(1);
        ExecutorService pool = Executors.newFixedThreadPool(2);
        try {
            var first = pool.submit(() -> new TransactionTemplate(manager).execute(status -> {
                assertTrue(repository.findByIdAndDisabledFalseForUpdate(id).isPresent());
                firstLocked.countDown();
                try { assertTrue(allowFirstCommit.await(15, TimeUnit.SECONDS)); }
                catch (InterruptedException interrupted) { Thread.currentThread().interrupt(); throw new AssertionError(interrupted); }
                return tasks.resubmit(creator.id(), id,
                        new TaskEditRequest("winner", "winner detail", start, start.plusDays(2), List.of(firstAssignee.id())));
            }));
            if (!firstLocked.await(15, TimeUnit.SECONDS)) {
                // Surface the worker's actual exception instead of hiding it behind a latch timeout.
                first.get(1, TimeUnit.SECONDS);
                fail("first request never acquired the task lock");
            }
            var second = pool.submit(() -> tasks.resubmit(creator.id(), id,
                    new TaskEditRequest("loser", "loser detail", start, start.plusDays(3), List.of(secondAssignee.id()))));
            // Observe an actual InnoDB wait, rather than assuming the worker reached its query.
            long deadline = System.nanoTime() + TimeUnit.SECONDS.toNanos(10);
            boolean waiting = false;
            while (System.nanoTime() < deadline) {
                waiting = jdbc.queryForObject("select count(*) from performance_schema.data_lock_waits w "
                        + "join performance_schema.data_locks l on w.requesting_engine_lock_id=l.engine_lock_id "
                        + "where l.object_schema=database() and l.object_name='task'", Integer.class) > 0;
                if (waiting) break;
                Thread.sleep(25);
            }
            assertTrue(waiting, "second request must wait on the actual task row lock");
            allowFirstCommit.countDown();
            assertEquals("winner", first.get(20, TimeUnit.SECONDS).task().name());
            var failure = assertThrows(ExecutionException.class, () -> second.get(20, TimeUnit.SECONDS));
            assertInstanceOf(ApiException.class, failure.getCause());
            assertEquals(ErrorCode.STATE_CONFLICT, ((ApiException) failure.getCause()).getCode());
            var actual = tasks.detail(creator.id(), id);
            assertEquals(TaskStatus.PENDING_REVIEW, actual.status());
            assertEquals("winner", actual.name());
            assertEquals("winner detail", actual.detail());
            assertEquals(start.plusDays(2), actual.endTime());
            assertEquals(List.of(firstAssignee.id()), actual.assigneeIds());
        } finally {
            allowFirstCommit.countDown();
            pool.shutdownNow();
            assertTrue(pool.awaitTermination(5, TimeUnit.SECONDS));
        }
    }
}
