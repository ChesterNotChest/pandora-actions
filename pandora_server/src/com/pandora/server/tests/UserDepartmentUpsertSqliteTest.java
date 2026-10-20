package com.pandora.server.tests;

import com.pandora.server.repositories.UserDepartmentRepository;
import com.pandora.server.schema.RecordStatus;
import com.pandora.server.schema.UserDepartment;
import jakarta.persistence.EntityManager;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.data.jpa.test.autoconfigure.DataJpaTest;
import org.springframework.boot.jdbc.test.autoconfigure.AutoConfigureTestDatabase;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.jdbc.Sql;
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

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 用户—部门关系原子幂等的真实数据库验证。
 *
 * <p>SQLite 只替代测试数据库，不连接开发库或业务库；Flyway 关闭，表由测试 DDL 建立。
 * 两条并发事务调用生产仓储的 upsert，断言都成功且只留一条有效关系。生产 MySQL 的
 * {@code ON DUPLICATE KEY UPDATE} 方言分支无法在本机执行，见最终说明的验证限制。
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
@Transactional(propagation = Propagation.NOT_SUPPORTED)
@Sql(statements = {
        "DROP TABLE IF EXISTS user_department",
        "CREATE TABLE user_department ("
                + "id INTEGER PRIMARY KEY AUTOINCREMENT, "
                + "user_id BIGINT NOT NULL, dept_id INTEGER NOT NULL, "
                + "status VARCHAR(16) NOT NULL DEFAULT 'ENABLED', "
                + "created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP, "
                + "updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP, "
                + "UNIQUE (user_id, dept_id))"
})
class UserDepartmentUpsertSqliteTest {

    private static final Path DATABASE_FILE = temporaryDatabase();

    @DynamicPropertySource
    static void sqliteDatabase(DynamicPropertyRegistry registry) {
        registry.add("spring.datasource.url", () -> "jdbc:sqlite:"
                + DATABASE_FILE.toString().replace('\\', '/') + "?busy_timeout=10000");
        registry.add("spring.datasource.driver-class-name", () -> "org.sqlite.JDBC");
    }

    @Autowired
    private UserDepartmentRepository repository;

    @Autowired
    private EntityManager entityManager;

    @Autowired
    private PlatformTransactionManager transactionManager;

    private TransactionTemplate transaction() {
        return new TransactionTemplate(transactionManager);
    }

    private static Path temporaryDatabase() {
        try {
            Path path = Files.createTempFile("pandora-user-department-", ".db");
            path.toFile().deleteOnExit();
            return path;
        } catch (IOException ex) {
            throw new IllegalStateException("无法创建隔离 SQLite 测试库", ex);
        }
    }

    private long countRows() {
        return ((Number) entityManager.createNativeQuery(
                "select count(*) from user_department where user_id = 7 and dept_id = 3")
                .getSingleResult()).longValue();
    }

    @Test
    @DisplayName("真实 SQL：重复 upsert 只保留一行；停用历史行原地恢复 ENABLED")
    void upsertRestoresDisabledRowWithoutDuplicating() {
        TransactionTemplate tx = transaction();
        Integer originalId = tx.execute(status -> {
            UserDepartment relation = new UserDepartment(7L, 3);
            relation.setStatus(RecordStatus.DISABLED);
            return repository.save(relation).getId();
        });

        tx.executeWithoutResult(status -> repository.upsertEnabled(7L, 3));

        tx.executeWithoutResult(status -> {
            UserDepartment restored = repository.findByUserIdAndDeptId(7L, 3).orElseThrow();
            assertEquals(originalId, restored.getId(), "必须复用原行，不新插第二行");
            assertEquals(RecordStatus.ENABLED, restored.getStatus());
            assertEquals(1L, countRows());
        });
    }

    @Test
    @DisplayName("真实并发：两个事务同时 upsert 都成功，最终只有一条有效关系")
    void concurrentUpsertsBothSucceedAndLeaveOneEnabledRow() throws Exception {
        TransactionTemplate tx = transaction();
        CountDownLatch ready = new CountDownLatch(2);
        CountDownLatch start = new CountDownLatch(1);
        ExecutorService pool = Executors.newFixedThreadPool(2);
        try {
            Future<Integer> first = pool.submit(() -> {
                ready.countDown();
                start.await(10, TimeUnit.SECONDS);
                return tx.execute(status -> repository.upsertEnabled(7L, 3));
            });
            Future<Integer> second = pool.submit(() -> {
                ready.countDown();
                start.await(10, TimeUnit.SECONDS);
                return tx.execute(status -> repository.upsertEnabled(7L, 3));
            });

            assertTrue(ready.await(10, TimeUnit.SECONDS));
            start.countDown();
            first.get(20, TimeUnit.SECONDS);
            second.get(20, TimeUnit.SECONDS);
        } finally {
            pool.shutdownNow();
        }

        tx.executeWithoutResult(status -> {
            assertEquals(1L, countRows(), "并发新增后仍只能有一条关系");
            UserDepartment only = repository.findByUserIdAndDeptId(7L, 3).orElseThrow();
            assertEquals(RecordStatus.ENABLED, only.getStatus());
        });
    }
}
