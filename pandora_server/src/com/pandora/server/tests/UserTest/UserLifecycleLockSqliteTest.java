package com.pandora.server.tests.UserTest;
import com.pandora.server.repositories.UserRepository.UserLifecycleLockAdapter;


import com.pandora.server.services.UserModule.UserLifecycleLockPort;
import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.schema.Position;
import com.pandora.server.schema.User;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.data.jpa.test.autoconfigure.DataJpaTest;
import org.springframework.boot.jdbc.test.autoconfigure.AutoConfigureTestDatabase;
import org.springframework.context.annotation.Import;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.jdbc.Sql;
import org.springframework.transaction.IllegalTransactionStateException;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionTemplate;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicReference;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 用户生命周期行锁的真实 SQLite 事务回归。
 *
 * <p>使用文件 SQLite 与两个真实连接：同一用户两事务必须串行；后进入事务在拿到
 * 锁后读取到对方已提交状态；不存在用户只空锁、不创建记录。不是进程内锁，也不
 * 使用共享测试库。
 */
@DataJpaTest(properties = {
        "spring.config.import=",
        "spring.flyway.enabled=false",
        "spring.jpa.hibernate.ddl-auto=none",
        "spring.jpa.database-platform=org.hibernate.community.dialect.SQLiteDialect",
        "spring.datasource.hikari.maximum-pool-size=2",
        "spring.datasource.hikari.minimum-idle=1"
})
@AutoConfigureTestDatabase(replace = AutoConfigureTestDatabase.Replace.NONE)
@Import(UserLifecycleLockAdapter.class)
@Transactional(propagation = Propagation.NOT_SUPPORTED)
@Sql(statements = {
        "DROP TABLE IF EXISTS app_user",
        "CREATE TABLE app_user ("
                + "user_id INTEGER PRIMARY KEY AUTOINCREMENT, "
                + "username VARCHAR(64) NOT NULL, "
                + "password_hash VARCHAR(100) NOT NULL, "
                + "real_name VARCHAR(64) NOT NULL, "
                + "id_card VARCHAR(18), email VARCHAR(128), birthday DATE, "
                + "position_name VARCHAR(16) NOT NULL, department_id INTEGER, team_id INTEGER, "
                + "phone VARCHAR(32), mbti VARCHAR(4), avatar_object_key VARCHAR(255), "
                + "status VARCHAR(16) NOT NULL DEFAULT 'ENABLED', "
                + "created_at TIMESTAMP, updated_at TIMESTAMP, "
                + "UNIQUE (username))"
})
public class UserLifecycleLockSqliteTest {

    private static final Path DATABASE_FILE = temporaryDatabase();

    @DynamicPropertySource
    static void sqliteDatabase(DynamicPropertyRegistry registry) {
        registry.add("spring.datasource.url", () -> "jdbc:sqlite:"
                + DATABASE_FILE.toString().replace('\\', '/') + "?busy_timeout=10000");
        registry.add("spring.datasource.driver-class-name", () -> "org.sqlite.JDBC");
    }

    @Autowired
    private UserLifecycleLockPort lock;

    @Autowired
    private UserRepository users;

    @Autowired
    private PlatformTransactionManager transactionManager;

    private static Path temporaryDatabase() {
        try {
            Path path = Files.createTempFile("pandora-user-lock-", ".db");
            path.toFile().deleteOnExit();
            return path;
        } catch (IOException ex) {
            throw new IllegalStateException("无法创建隔离 SQLite 测试库", ex);
        }
    }

    private TransactionTemplate tx() {
        return new TransactionTemplate(transactionManager);
    }

    private long seedUser() {
        return tx().execute(status -> users.saveWithPassword(
                new User("alice", "Alice", Position.STAFF), "initial-password").getId());
    }

    @Test
    @DisplayName("同一用户两事务串行；后进入者在锁后看到对方提交，不读到旧职位/状态")
    void sameUserTransactionsSerializeAndSeeCommittedState() throws Exception {
        long userId = seedUser();
        CountDownLatch firstLocked = new CountDownLatch(1);
        CountDownLatch releaseFirst = new CountDownLatch(1);
        CountDownLatch secondStarted = new CountDownLatch(1);
        AtomicReference<String> seenName = new AtomicReference<>();
        ExecutorService pool = Executors.newFixedThreadPool(2);

        try {
            Future<?> first = pool.submit(() -> tx().executeWithoutResult(status -> {
                lock.lock(userId);
                firstLocked.countDown();
                await(releaseFirst);
                User user = users.findById(userId).orElseThrow();
                user.setRealName("After");
                users.save(user);
            }));
            assertTrue(firstLocked.await(10, TimeUnit.SECONDS));

            Future<?> second = pool.submit(() -> tx().executeWithoutResult(status -> {
                secondStarted.countDown();
                lock.lock(userId);
                seenName.set(users.findById(userId).orElseThrow().getRealName());
            }));
            assertTrue(secondStarted.await(10, TimeUnit.SECONDS));
            Thread.sleep(300);
            assertFalse(second.isDone(), "第二个事务必须等待同一用户的行锁");

            releaseFirst.countDown();
            first.get(20, TimeUnit.SECONDS);
            second.get(20, TimeUnit.SECONDS);
            assertEquals("After", seenName.get());
        } finally {
            releaseFirst.countDown();
            pool.shutdownNow();
        }
    }

    @Test
    @DisplayName("不存在用户只空锁，不创建记录")
    void missingUserDoesNotCreateARow() {
        seedUser();

        tx().executeWithoutResult(status -> {
            lock.lock(9999L);
            assertFalse(users.findById(9999L).isPresent());
            assertEquals(1, users.count());
        });
    }

    @Test
    @DisplayName("锁必须在已有事务内，MANDATORY 不退化为进程内锁")
    void lockRequiresExistingTransaction() {
        long userId = seedUser();

        assertThrows(IllegalTransactionStateException.class, () -> lock.lock(userId));
    }

    private static void await(CountDownLatch latch) {
        try {
            if (!latch.await(10, TimeUnit.SECONDS)) {
                throw new IllegalStateException("等待事务交错超时");
            }
        } catch (InterruptedException ex) {
            Thread.currentThread().interrupt();
            throw new IllegalStateException("等待事务交错被中断", ex);
        }
    }
}
