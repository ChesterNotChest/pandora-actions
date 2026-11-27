package com.pandora.server.tests.JournalTest;
import com.pandora.server.tests.shared.ModuleTestConfiguration;
import com.pandora.server.tests.shared.TestDatabaseFixtures;

import com.pandora.server.services.JournalWriteService;


import com.pandora.server.services.UserModule.UserFactsPort;
import com.pandora.server.services.UserModule.UserLifecycleLockPort;
import com.pandora.server.repositories.JournalRepository.JournalRepository;
import com.pandora.server.repositories.TagRepository.TagRepository;
import com.pandora.server.repositories.TagTargetRepository.TagTargetRepository;
import com.pandora.server.schema.Role;
import com.pandora.server.services.AdminAuditLogModule.AdminAuditRecorder;
import com.pandora.server.services.shared.BusinessDate;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.services.JournalModule.JournalAccess;
import com.pandora.server.services.JournalModule.JournalWriter;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.annotation.Import;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;

import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.time.ZoneOffset;
import java.util.Set;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.atomic.AtomicInteger;

import static org.junit.jupiter.api.Assertions.*;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;

/**
 * 真实事务下的跨业务日复核：新建在窗口内可提交、跨出窗口回滚；更新跨日必须回滚。
 */
@SpringBootTest
@ActiveProfiles("test")
@Import(ModuleTestConfiguration.class)
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
public class JournalCrossDayPolicyTest {

    private static final ZoneOffset ZONE = ZoneOffset.ofHours(8);

    @Autowired JournalWriteService productionWriter;
    @Autowired JournalRepository journals;
    @Autowired UserFactsPort usersFacts;
    @Autowired JournalAccess access;
    @Autowired UserLifecycleLockPort lifecycleLock;
    @Autowired TagRepository tags;
    @Autowired TagTargetRepository tagTargets;
    @Autowired AdminAuditRecorder audit;
    @Autowired ModuleTestConfiguration.TestUsers users;
    @Autowired BusinessDate dates;
    @Autowired JdbcTemplate jdbc;
    @Autowired PlatformTransactionManager manager;

    private final Set<Long> created = ConcurrentHashMap.newKeySet();

    private com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact user() {
        var user = users.create(Role.EMPLOYEE);
        created.add(user.id());
        return user;
    }

    @AfterEach
    void cleanup() {
        TestDatabaseFixtures.deleteJournalRowsFor(jdbc, created);
        created.clear();
    }

    private JournalWriter crossing(LocalDate start, LocalDate next, int transitionAt) {
        AtomicInteger calls = new AtomicInteger();
        Clock clock = new Clock() {
            @Override public ZoneId getZone() { return ZONE; }
            @Override public Clock withZone(ZoneId zone) { return this; }
            @Override public Instant instant() {
                LocalDate date = calls.incrementAndGet() < transitionAt ? start : next;
                return date.atTime(12, 0).atZone(ZONE).toInstant();
            }
        };
        return new JournalWriter(journals, usersFacts, access, new BusinessDate(clock, "+08:00"),
                lifecycleLock, tags, tagTargets, audit);
    }

    private void run(JournalWriter writer, Runnable work) {
        new TransactionTemplate(manager).execute(status -> {
            work.run();
            return null;
        });
    }

    @Test void createAcrossMidnightInsideBackfillWindowCommits() {
        var owner = user();
        LocalDate today = dates.today();
        LocalDate target = today.minusDays(1);
        JournalWriter writer = crossing(today, today.plusDays(1), 4);

        assertDoesNotThrow(() -> run(writer,
                () -> writer.save(owner, owner.id(), target, "跨日仍在窗口")));
        assertEquals(1, jdbc.queryForObject(
                "select count(*) from journal where creator_id=? and business_date=?",
                Long.class, owner.id(), target));
    }

    @Test void createAcrossMidnightOutsideWindowRollsBack() {
        var owner = user();
        LocalDate today = dates.today();
        LocalDate target = today.minusDays(1);
        JournalWriter writer = crossing(today, today.plusDays(2), 4);

        BusinessException failure = assertThrows(BusinessException.class,
                () -> run(writer, () -> writer.save(owner, owner.id(), target, "跨出窗口")));
        assertEquals(409, failure.status());
        assertEquals(0, jdbc.queryForObject(
                "select count(*) from journal where creator_id=? and business_date=?",
                Long.class, owner.id(), target));
    }

    @Test void updateAcrossMidnightInsideEditWindowCommits() {
        var owner = user();
        LocalDate today = dates.today();
        long id = productionWriter.save(owner, owner.id(), today, "跨日前原文").id();
        Instant created = today.atTime(23, 0).atZone(ZONE).toInstant();
        jdbc.update("update journal set created_at=? where id=?", java.sql.Timestamp.from(created), id);
        AtomicInteger calls = new AtomicInteger();
        Clock midnight = new Clock() {
            @Override public ZoneId getZone() { return ZONE; }
            @Override public Clock withZone(ZoneId zone) { return this; }
            @Override public Instant instant() {
                return calls.incrementAndGet() < 2
                        ? today.atTime(23, 59).atZone(ZONE).toInstant()
                        : today.plusDays(1).atTime(0, 1).atZone(ZONE).toInstant();
            }
        };
        JournalWriter writer = new JournalWriter(journals, usersFacts, access,
                new BusinessDate(midnight, "+08:00"), lifecycleLock, tags, tagTargets, audit);

        assertDoesNotThrow(() -> run(writer,
                () -> writer.rewrite(owner, id, "跨日修改")));
        assertEquals("跨日修改",
                jdbc.queryForObject("select content from journal where id=?", String.class, id));
        assertEquals(today, jdbc.queryForObject("select business_date from journal where id=?",
                LocalDate.class, id));
    }

    /** 补写创建必须盖本次写入的服务端瞬时，而不是业务日零点；随后仍按窗口可编辑。 */
    @Test void backfillStampsServerInstantAndStaysEditableWithinWindow() {
        var owner = user();
        LocalDate target = dates.today().minusDays(1);

        var created = productionWriter.save(owner, owner.id(), target, "补写昨天的原文");
        assertNotNull(created.createdAt(), "创建响应必须回传创建时刻");
        assertEquals(target, created.date());
        assertTrue(Math.abs(Duration.between(created.createdAt(), Instant.now()).toSeconds()) < 60,
                "创建时刻必须是本次写入的服务端瞬时");
        assertTrue(Math.abs(Duration.between(target.atStartOfDay(ZONE).toInstant(),
                        created.createdAt()).toSeconds()) > 3600,
                "创建时刻不应被回填为业务日零点");

        var updated = productionWriter.rewrite(owner, created.id(), "窗口内再改一次");
        assertEquals(created.id(), updated.id(), "窗口内改写是更新同一条");
        assertNotNull(updated.createdAt());
        assertTrue(Math.abs(Duration.between(created.createdAt(), updated.createdAt()).toMillis()) < 2,
                "改写不改变创建时刻");
        assertEquals("窗口内再改一次",
                jdbc.queryForObject("select content from journal where id=?", String.class, created.id()));
    }
}
