package com.pandora.server.tests.GoalTest;

import com.pandora.server.tests.*;
import com.pandora.server.tests.shared.ModuleTestConfiguration;

import com.pandora.server.repositories.GoalRepository.GoalHomeRepository;
import com.pandora.server.requests.GoalHomeView;
import com.pandora.server.requests.GoalView;
import com.pandora.server.schema.Role;
import com.pandora.server.services.*;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.EnumSource;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.annotation.Import;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.bean.override.mockito.MockitoSpyBean;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;

import java.util.List;
import java.util.concurrent.*;
import java.util.concurrent.atomic.AtomicReference;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.doAnswer;

@SpringBootTest
@ActiveProfiles("test")
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
@Import(ModuleTestConfiguration.class)
class GoalHomeConcurrencyMysqlTest {
    @Autowired GoalService service;
    @Autowired GoalHomeRepository homes;
    @Autowired ModuleTestConfiguration.TestUsers users;
    @Autowired PlatformTransactionManager manager;
    @Autowired JdbcTemplate jdbc;
    @MockitoSpyBean PermissionService permissions;

    enum Change { RECONFIGURE, ARCHIVE, DISABLE }

    @ParameterizedTest
    @EnumSource(Change.class)
    void homeAfterPermissionSnapshotReturnsCommittedRevisionAndGoals(Change change) throws Exception {
        assertEquals("REPEATABLE-READ", jdbc.queryForObject("select @@transaction_isolation", String.class));
        var actor = users.create(Role.ADMIN);
        long first = service.create(actor, "Original home goal").id();
        long second = service.create(actor, "Replacement home goal").id();
        GoalHomeView before = service.configure(actor, service.home(actor).revision(), List.of(first));
        CountDownLatch writerLocked = new CountDownLatch(1);
        CountDownLatch permissionRead = new CountDownLatch(1);
        CountDownLatch writerCommitted = new CountDownLatch(1);
        AtomicReference<Thread> readerThread = new AtomicReference<>();

        // Pause only after the real permission SELECT has established the reader's RR snapshot.
        doAnswer(invocation -> {
            Object result = invocation.callRealMethod();
            if (Thread.currentThread() == readerThread.get()) {
                assertEquals("REPEATABLE-READ", jdbc.queryForObject("select @@transaction_isolation", String.class));
                permissionRead.countDown();
                assertTrue(writerCommitted.await(15, TimeUnit.SECONDS), "writer did not commit");
            }
            return result;
        }).when(permissions).require(any(), any(), any(), any());

        ExecutorService pool = Executors.newFixedThreadPool(2);
        try {
            Future<?> writer = pool.submit(() -> {
                new TransactionTemplate(manager).executeWithoutResult(status -> {
                    assertEquals(before.revision(), homes.lockRoot().getRevision());
                    writerLocked.countDown();
                    await(permissionRead);
                    switch (change) {
                        case RECONFIGURE -> service.configure(actor, before.revision(), List.of(second));
                        case ARCHIVE -> service.archive(actor, first, before.revision());
                        case DISABLE -> service.disable(actor, first, before.revision());
                    }
                });
                writerCommitted.countDown();
            });
            Future<GoalHomeView> reader = pool.submit(() -> {
                await(writerLocked);
                readerThread.set(Thread.currentThread());
                return service.home(actor);
            });
            writer.get(20, TimeUnit.SECONDS);
            GoalHomeView actual = reader.get(20, TimeUnit.SECONDS);
            assertEquals(before.revision() + 1, actual.revision());
            assertEquals(change == Change.RECONFIGURE ? List.of(second) : List.of(),
                    actual.goals().stream().map(GoalView::id).toList());
            assertEquals(service.home(actor), actual, "revision and goal data must match the committed configuration");
        } finally {
            writerCommitted.countDown();
            permissionRead.countDown();
            pool.shutdownNow();
            assertTrue(pool.awaitTermination(10, TimeUnit.SECONDS));
        }
    }

    private static void await(CountDownLatch latch) {
        try {
            assertTrue(latch.await(15, TimeUnit.SECONDS), "transaction ordering barrier timed out");
        } catch (InterruptedException ex) {
            Thread.currentThread().interrupt();
            throw new AssertionError(ex);
        }
    }
}
