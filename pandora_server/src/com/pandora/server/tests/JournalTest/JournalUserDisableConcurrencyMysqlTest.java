package com.pandora.server.tests.JournalTest;
import com.pandora.server.tests.shared.TestDatabaseFixtures;

import com.pandora.server.services.JournalWriteService;

import com.pandora.server.repositories.UserRepository.UserLifecycleLockAdapter;
import com.pandora.server.repositories.UserRepository.UserRepository;



import com.pandora.server.services.UserModule.UserFactsAdapter;

import com.pandora.server.services.UserModule.UserLifecycleLockPort;
import com.pandora.server.schema.Role;
import com.pandora.server.services.shared.BusinessDate;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.services.JournalModule.JournalWriter;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import com.pandora.server.services.UserService;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.context.annotation.Primary;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;

import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;

import static org.junit.jupiter.api.Assertions.*;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;

/**
 * 真实 MySQL 回归：日志请求在等创建人用户锁期间，另一事务把该创建人停用；
 * 获得锁后必须重新读取/授权，不能沿用锁前快照继续写日志。
 *
 * <p>本类刻意不引入内存 {@code TestUsers}，使用生产 {@code UserFactsAdapter}
 * 和真实 {@code app_user} 行，才能观察到停用后的当前事实。
 */
@SpringBootTest
@ActiveProfiles("test")
@Import(JournalUserDisableConcurrencyMysqlTest.BlockingLockConfig.class)
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
public class JournalUserDisableConcurrencyMysqlTest {

    @Autowired JournalWriteService writer;
    @Autowired UserService userService;
    @Autowired JdbcTemplate jdbc;
    @Autowired BusinessDate dates;
    @Autowired BlockingLifecycleLock lifecycleLock;

    private Long adminId;
    private Long ownerId;
    private boolean adminCreated;

    @AfterEach
    void cleanup() {
        lifecycleLock.release();
        TestDatabaseFixtures.requireIsolatedDatabase(jdbc);
        if (ownerId != null) {
            jdbc.update("delete from journal where creator_id=?", ownerId);
        }
        if (adminId != null || ownerId != null) {
            jdbc.update("delete from business_audit_log where actor_user_id in (?,?)",
                    adminId == null ? -1L : adminId, ownerId == null ? -1L : ownerId);
        }
        if (ownerId != null) {
            jdbc.update("delete from app_user where user_id=?", ownerId);
        }
        if (adminId != null && adminCreated) {
            jdbc.update("delete from app_user where user_id=?", adminId);
        }
        adminId = null;
        ownerId = null;
        adminCreated = false;
    }

    private long insertUser(String name, String position) {
        if ("管理员".equals(position)) {
            // 单管理员约束：接管既有管理员，避免为测试再插第二行。
            Long existing = jdbc.query(
                    "select user_id from app_user where position_name='管理员' "
                            + "and legacy_admin=false order by user_id limit 1",
                    rs -> rs.next() ? rs.getLong(1) : null);
            if (existing != null) {
                adminCreated = false;
                jdbc.update("update app_user set position_name='管理员', status='ENABLED' "
                        + "where user_id=?", existing);
                return existing;
            }
            adminCreated = true;
        }
        String username = "jrnl-lock-" + UUID.randomUUID().toString().substring(0, 12);
        jdbc.update("insert into app_user(username,password_hash,real_name,position_name) "
                + "values (?,?,?,?)", username, "placeholder", name, position);
        return jdbc.queryForObject("select user_id from app_user where username=?", Long.class, username);
    }

    @Test
    void disabledCreatorWhileWaitingForUserLockIsRejected() throws Exception {
        TestDatabaseFixtures.requireIsolatedDatabase(jdbc);
        adminId = insertUser("锁测试管理员", "管理员");
        ownerId = insertUser("锁测试员工", "员工");
        var owner = new UserFact(ownerId, Role.EMPLOYEE);
        var admin = new UserFact(adminId, Role.ADMIN);
        LocalDate today = dates.today();

        lifecycleLock.block(ownerId);
        CountDownLatch atLock = lifecycleLock.at();
        ExecutorService pool = Executors.newSingleThreadExecutor();
        Future<Throwable> pending = pool.submit(() -> {
            try {
                writer.save(owner, ownerId, today, "等锁后被停用的写入");
                return null;
            } catch (Throwable failure) {
                return failure;
            }
        });
        try {
            assertTrue(atLock.await(20, TimeUnit.SECONDS), "日志请求应停在用户锁前");
            userService.disable(admin, ownerId);
            lifecycleLock.release();

            Throwable failure = pending.get(20, TimeUnit.SECONDS);
            assertInstanceOf(BusinessException.class, failure,
                    "锁后重新读取创建人事实应拒绝已停用用户");
            assertEquals(404, ((BusinessException) failure).status());
            assertEquals(0, jdbc.queryForObject(
                    "select count(*) from journal where creator_id=?", Long.class, ownerId),
                    "被停用创建人不得再写日志");
            assertEquals(0, jdbc.queryForObject(
                    "select count(*) from business_audit_log where actor_user_id=? "
                            + "and action_code='JOURNAL_CREATE' and success=true", Long.class, ownerId),
                    "未成功的日志写入不得产生成功 JOURNAL_CREATE 审计");
            assertEquals(1, jdbc.queryForObject(
                    "select count(*) from business_audit_log where actor_user_id=? "
                            + "and action_code='JOURNAL_CREATE' and success=false", Long.class, ownerId),
                    "回滚后的已认证写入应留下失败审计");
        } finally {
            lifecycleLock.release();
            pool.shutdownNow();
        }
    }

    @TestConfiguration(proxyBeanMethods = false)
    static class BlockingLockConfig {
        @Bean
        @Primary
        BlockingLifecycleLock blockingLifecycleLock(UserLifecycleLockAdapter delegate) {
            return new BlockingLifecycleLock(delegate);
        }
    }

    /**
     * 只在第一个到达指定用户锁的日志线程上停顿；停用请求走同一 bean 时不会被一起挡住。
     */
    static final class BlockingLifecycleLock implements UserLifecycleLockPort {

        private final UserLifecycleLockPort delegate;
        private volatile long blockedId = Long.MIN_VALUE;
        private volatile Thread blockedThread;
        private volatile CountDownLatch at;
        private volatile CountDownLatch release;

        BlockingLifecycleLock(UserLifecycleLockPort delegate) {
            this.delegate = delegate;
        }

        void block(long userId) {
            this.blockedId = userId;
            this.blockedThread = null;
            this.at = new CountDownLatch(1);
            this.release = new CountDownLatch(1);
        }

        CountDownLatch at() {
            return at;
        }

        void release() {
            CountDownLatch latch = release;
            if (latch != null) {
                latch.countDown();
            }
        }

        @Override
        public void lock(long id) {
            if (id == blockedId) {
                Thread current = Thread.currentThread();
                if (blockedThread == null) {
                    blockedThread = current;
                }
                if (blockedThread == current) {
                    at.countDown();
                    try {
                        if (!release.await(20, TimeUnit.SECONDS)) {
                            throw new IllegalStateException("用户锁释放闩锁超时");
                        }
                    } catch (InterruptedException ex) {
                        Thread.currentThread().interrupt();
                        throw new IllegalStateException(ex);
                    }
                }
            }
            delegate.lock(id);
        }
    }
}
