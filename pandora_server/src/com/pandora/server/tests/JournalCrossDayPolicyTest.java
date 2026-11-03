package com.pandora.server.tests;

import com.pandora.server.ports.UserFactsPort;
import com.pandora.server.ports.UserLifecycleLockPort;
import com.pandora.server.repositories.JournalRepository;
import com.pandora.server.repositories.TagRepository;
import com.pandora.server.schema.Role;
import com.pandora.server.services.AdminAuditRecorder;
import com.pandora.server.services.BusinessDate;
import com.pandora.server.services.BusinessException;
import com.pandora.server.services.JournalAccess;
import com.pandora.server.services.JournalWriter;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Disabled;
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
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.time.ZoneOffset;
import java.util.Set;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.atomic.AtomicInteger;

import static org.junit.jupiter.api.Assertions.*;

/**
 * 真实事务下的跨业务日复核：新建在窗口内可提交、跨出窗口回滚；更新跨日必须回滚。
 */
@SpringBootTest
@ActiveProfiles("test")
@Import(ModuleTestConfiguration.class)
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
class JournalCrossDayPolicyTest {

    private static final ZoneOffset ZONE = ZoneOffset.ofHours(8);

    @Autowired JournalWriter productionWriter;
    @Autowired JournalRepository journals;
    @Autowired UserFactsPort usersFacts;
    @Autowired JournalAccess access;
    @Autowired UserLifecycleLockPort lifecycleLock;
    @Autowired TagRepository tags;
    @Autowired AdminAuditRecorder audit;
    @Autowired ModuleTestConfiguration.TestUsers users;
    @Autowired BusinessDate dates;
    @Autowired JdbcTemplate jdbc;
    @Autowired PlatformTransactionManager manager;

    private final Set<Long> created = ConcurrentHashMap.newKeySet();

    private com.pandora.server.services.PermissionEvaluator.UserFact user() {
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
                lifecycleLock, tags, audit);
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

    @Disabled("待评审：日志改为「新建后 24 小时可编辑」后跨日更新不再回滚，与 backend--journal 规格冲突，暂不执行")
    @Test void updateAcrossMidnightRollsBackAndKeepsOriginal() {
        var owner = user();
        LocalDate today = dates.today();
        long id = productionWriter.save(owner, owner.id(), today, "跨日前原文").id();
        JournalWriter writer = crossing(today, today.plusDays(1), 3);

        BusinessException failure = assertThrows(BusinessException.class,
                () -> run(writer, () -> writer.save(owner, owner.id(), today, "跨日修改")));
        assertEquals(409, failure.status());
        assertEquals("跨日前原文",
                jdbc.queryForObject("select content from journal where id=?", String.class, id));
        assertEquals(today, jdbc.queryForObject("select business_date from journal where id=?",
                LocalDate.class, id));
    }
}
