package com.pandora.server.tests;

import com.pandora.server.repositories.TaskHomeRepository;
import com.pandora.server.requests.*;
import com.pandora.server.schema.Role;
import com.pandora.server.services.*;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.annotation.Import;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;

import java.time.LocalDateTime;
import java.util.List;
import java.util.UUID;
import java.util.ArrayList;
import java.util.concurrent.*;

import static org.junit.jupiter.api.Assertions.*;

/** 真实事务、JPQL 与 InnoDB 锁；不以模拟仓储证明原子性。 */
@SpringBootTest
@ActiveProfiles("test")
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
@Import(ModuleTestConfiguration.class)
class TaskContractMysqlTest {
    @Autowired TaskService tasks;
    @Autowired TaskHomeService home;
    @Autowired TaskHomeRepository roots;
    @Autowired ModuleTestConfiguration.TestUsers users;
    @Autowired PlatformTransactionManager manager;
    @Autowired JdbcTemplate jdbc;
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
        long first = create(admin.id(), keyword + " first");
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

    @Test
    void companyCandidatesIncludePeerTasksWithoutChangingOrdinaryDetailPermission() {
        var founder = users.create(Role.FOUNDER);
        var admin = users.create(Role.ADMIN);
        var employee = users.create(Role.EMPLOYEE);
        String keyword = "company-" + UUID.randomUUID();
        long id = create(admin.id(), keyword);
        assertEquals(List.of(id), home.candidates(founder, keyword, 0, 20).items()
                .stream().map(TaskSummaryResponse::id).toList());
        assertThrows(ApiException.class, () -> tasks.detail(founder.id(), id));
        assertThrows(ApiException.class, () -> home.candidates(employee, keyword, 0, 20));
        assertThrows(ApiException.class, () -> home.read(employee));
    }

    @Test
    void companyConfigurationAcceptsTenAndRejectsElevenOrDuplicatesWithoutPartialWrites() {
        var actor = users.create(Role.ADMIN);
        List<TaskHomeWrite.Entry> entries = new ArrayList<>();
        for (int i = 0; i < 11; i++) {
            entries.add(new TaskHomeWrite.Entry(create(actor.id(), "capacity-" + UUID.randomUUID()), true));
        }
        var beforeTask = jdbc.queryForMap("select * from task where id = ?", entries.get(0).taskId());
        var saved = home.configure(actor, new TaskHomeWrite(home.read(actor).revision(),
                entries.subList(0, 10)));
        assertEquals(10, saved.entries().size());
        assertEquals(entries.subList(0, 10).stream().map(TaskHomeWrite.Entry::taskId).toList(),
                saved.entries().stream().map(entry -> entry.task().id()).toList());
        assertEquals(beforeTask, jdbc.queryForMap("select * from task where id = ?", entries.get(0).taskId()),
                "公司配置仅写独立表，不回写任务任一业务列或生命周期列");

        var tooMany = assertThrows(ApiException.class,
                () -> home.configure(actor, new TaskHomeWrite(saved.revision(), entries)));
        assertEquals(ErrorCode.VALIDATION_FAILED, tooMany.getCode());
        assertEquals(saved, home.read(actor));
        var duplicate = assertThrows(ApiException.class,
                () -> home.configure(actor, new TaskHomeWrite(saved.revision(),
                        List.of(entries.get(0), entries.get(0)))));
        assertEquals(ErrorCode.VALIDATION_FAILED, duplicate.getCode());
        assertEquals(saved, home.read(actor));
    }

    @Test
    void closedTasksRemainDisplayedAndHiddenEntriesRemainInManagementConfiguration() {
        var actor = users.create(Role.ADMIN);
        var viewer = users.create(Role.EMPLOYEE);
        long visible = create(actor.id(), "closed-visible-" + UUID.randomUUID());
        long hidden = create(actor.id(), "closed-hidden-" + UUID.randomUUID());
        home.configure(actor, new TaskHomeWrite(home.read(actor).revision(),
                List.of(new TaskHomeWrite.Entry(visible, true), new TaskHomeWrite.Entry(hidden, false))));
        tasks.terminate(actor.id(), visible);
        tasks.terminate(actor.id(), hidden);

        var management = home.read(actor);
        assertEquals(List.of(visible, hidden), management.entries().stream().map(entry -> entry.task().id()).toList());
        assertFalse(management.entries().get(1).displayed());
        assertTrue(management.entries().stream().allMatch(entry ->
                entry.task().status() == com.pandora.server.schema.TaskStatus.CLOSED));
        var displayed = home.displayed(viewer);
        assertEquals(management.revision(), displayed.revision());
        assertEquals(List.of(visible), displayed.entries().stream().map(entry -> entry.task().id()).toList());
    }

    @Test
    void deletingSelectedTaskCompactsFollowingSlotsWithoutAutomaticallySelectingOtherTasks() {
        var actor = users.create(Role.ADMIN);
        long first = create(actor.id(), "compact-first-" + UUID.randomUUID());
        long removed = create(actor.id(), "compact-removed-" + UUID.randomUUID());
        long last = create(actor.id(), "compact-last-" + UUID.randomUUID());
        long unselected = create(actor.id(), "compact-unselected-" + UUID.randomUUID());
        var before = home.configure(actor, new TaskHomeWrite(home.read(actor).revision(),
                List.of(new TaskHomeWrite.Entry(first, true), new TaskHomeWrite.Entry(removed, true),
                        new TaskHomeWrite.Entry(last, false))));

        tasks.disable(actor.id(), removed);

        var after = home.read(actor);
        assertEquals(before.revision() + 1, after.revision());
        assertEquals(List.of(first, last), after.entries().stream().map(entry -> entry.task().id()).toList());
        assertEquals(List.of(0, 1), after.entries().stream().map(TaskHomeView.Entry::position).toList());
        assertFalse(after.entries().get(1).displayed());
        assertNotNull(tasks.detail(actor.id(), unselected));
        assertEquals(List.of(first, last), jdbc.queryForList(
                "select task_id from task_home_slot where disabled = false order by position", Long.class));
        assertEquals(8, jdbc.queryForObject(
                "select count(*) from task_home_slot where disabled = true and task_id is null", Integer.class));
    }

    @Test
    void concurrentRevisionCannotOverwriteCommittedConfiguration() throws Exception {
        var actor = users.create(Role.ADMIN);
        long first = create(actor.id(), "first-" + UUID.randomUUID());
        long second = create(actor.id(), "second-" + UUID.randomUUID());
        var before = home.configure(actor, new TaskHomeWrite(home.read(actor).revision(),
                List.of(new TaskHomeWrite.Entry(first, true))));
        ExecutorService pool = Executors.newSingleThreadExecutor();
        CountDownLatch writerStarted = new CountDownLatch(1);
        Future<TaskHomeView> stale;
        try {
            stale = new TransactionTemplate(manager).execute(status -> {
                roots.lockRoot();
                Future<TaskHomeView> future = pool.submit(() -> {
                    writerStarted.countDown();
                    return home.configure(actor, new TaskHomeWrite(before.revision(),
                            List.of(new TaskHomeWrite.Entry(second, true))));
                });
                try { assertTrue(writerStarted.await(5, TimeUnit.SECONDS)); }
                catch (InterruptedException e) { throw new AssertionError(e); }
                home.configure(actor, new TaskHomeWrite(before.revision(),
                        List.of(new TaskHomeWrite.Entry(first, false))));
                return future;
            });
            ExecutionException failure = assertThrows(ExecutionException.class,
                    () -> stale.get(15, TimeUnit.SECONDS));
            assertInstanceOf(ApiException.class, failure.getCause());
            assertEquals(ErrorCode.STATE_CONFLICT, ((ApiException) failure.getCause()).getCode());
            var after = home.read(actor);
            assertEquals(before.revision() + 1, after.revision());
            assertEquals(first, after.entries().get(0).task().id());
            assertFalse(after.entries().get(0).displayed());
            assertTrue(home.displayed(actor).entries().isEmpty());
        } finally {
            pool.shutdownNow();
            assertTrue(pool.awaitTermination(5, TimeUnit.SECONDS));
        }
    }
}
