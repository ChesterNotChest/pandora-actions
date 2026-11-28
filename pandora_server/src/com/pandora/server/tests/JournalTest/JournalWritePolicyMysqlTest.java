package com.pandora.server.tests.JournalTest;
import com.pandora.server.tests.shared.ModuleTestConfiguration;
import com.pandora.server.tests.shared.TestDatabaseFixtures;

import com.pandora.server.services.JournalService;
import com.pandora.server.services.JournalWriteService;


import com.pandora.server.requests.TagView;
import com.pandora.server.requests.TagWrite;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.TargetType;
import com.pandora.server.services.shared.BusinessDate;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.services.JournalModule.JournalReader;
import com.pandora.server.services.JournalModule.JournalWriter;
import com.pandora.server.services.TagService;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.annotation.Import;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;

import java.time.LocalDate;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;

import static org.junit.jupiter.api.Assertions.*;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;

/**
 * 日志窗口的真实 MySQL 守卫：今天可建/可改，D-1/D-2 只补写缺失且成功即只读。
 */
@SpringBootTest
@ActiveProfiles("test")
@Import(ModuleTestConfiguration.class)
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
public class JournalWritePolicyMysqlTest {

    @Autowired JournalWriteService writer;
    @Autowired JournalService reader;
    @Autowired TagService tags;
    @Autowired ModuleTestConfiguration.TestUsers users;
    @Autowired BusinessDate dates;
    @Autowired JdbcTemplate jdbc;

    private final Set<Long> created = ConcurrentHashMap.newKeySet();

    private com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact user(Role role) {
        var user = users.create(role);
        created.add(user.id());
        return user;
    }

    @AfterEach
    void cleanup() {
        TestDatabaseFixtures.deleteJournalRowsFor(jdbc, created);
        created.clear();
    }

    private static void code(int expected, Runnable work) {
        assertEquals(expected, assertThrows(BusinessException.class, work::run).status());
    }

    private TagView tag(Role role, String name) {
        var founder = user(Role.FOUNDER);
        return tags.create(founder, new TagWrite(name + "-" + UUID.randomUUID(), "#123456"));
    }

    private long count(long creator, LocalDate date) {
        return jdbc.queryForObject("select count(*) from journal where creator_id=? and business_date=?",
                Long.class, creator, date);
    }

    @Test void todayCreateAndUpdateReuseSameRow() {
        var owner = user(Role.EMPLOYEE);
        LocalDate today = dates.today();
        var first = writer.save(owner, owner.id(), today, "今天初稿");
        var second = writer.save(owner, owner.id(), today, "今天更新");
        assertEquals(first.id(), second.id());
        assertEquals(owner.id(), second.creatorId());
        assertEquals(today, second.date());
        assertEquals("今天更新", reader.get(owner, first.id()).content());
        assertEquals(1, count(owner.id(), today));
    }

    @Test void backfillYesterdayAndDayBeforeCreatesOnceThenEditable() {
        var owner = user(Role.EMPLOYEE);
        for (int age = 1; age <= 2; age++) {
            LocalDate target = dates.today().minusDays(age);
            var saved = writer.save(owner, owner.id(), target, "补写" + age);
            assertEquals(target, saved.date());
            var updated = writer.rewrite(owner, saved.id(), "补写后再改" + age);
            assertEquals(saved.id(), updated.id());
            assertEquals(target, updated.date());
            assertEquals("补写后再改" + age, reader.get(owner, saved.id()).content());
            assertEquals(1, count(owner.id(), target));
        }
    }

    @Test void backfilledHistoryStaysEditableWithinWindow() {
        var owner = user(Role.EMPLOYEE);
        var admin = user(Role.ADMIN);
        var tag = tag(Role.FOUNDER, "补写标签");
        LocalDate target = dates.today().minusDays(1);
        var saved = writer.save(owner, owner.id(), target, "补写原文", java.util.List.of(tag.tagId()));
        assertTrue(tags.editable(owner, TargetType.JOURNAL, saved.id()));
        var updated = writer.rewrite(admin, saved.id(), "管理员改写");
        assertEquals(saved.id(), updated.id());
        assertEquals("管理员改写", updated.content());
        var rewritten = writer.rewrite(admin, saved.id(), "按 id 改写");
        assertEquals(saved.id(), rewritten.id());
        assertEquals("按 id 改写", reader.get(admin, saved.id()).content());
        assertEquals(java.util.List.of(tag), tags.selected(owner, TargetType.JOURNAL, saved.id()));
    }

    @Test void existingHistoricalJournalCannotBeRewrittenOrTagged() {
        var owner = user(Role.EMPLOYEE);
        var tag = tag(Role.FOUNDER, "历史标签");
        LocalDate target = dates.today().minusDays(1);
        jdbc.update("insert into journal(content,creator_id,business_date,disabled,created_at) "
                        + "values(?,?,?,false, utc_timestamp(3) - interval 3 day)",
                "历史已有", owner.id(), target);
        long id = jdbc.queryForObject("select id from journal where creator_id=? and business_date=?",
                Long.class, owner.id(), target);
        code(409, () -> writer.save(owner, owner.id(), target, "不得改写"));
        code(409, () -> writer.rewrite(owner, id, "不得改写"));
        assertFalse(tags.editable(owner, TargetType.JOURNAL, id));
        code(409, () -> tags.mark(owner, TargetType.JOURNAL, id, tag.tagId(), true));
        assertEquals("历史已有", jdbc.queryForObject("select content from journal where id=?", String.class, id));
        assertTrue(tags.selected(owner, TargetType.JOURNAL, id).isEmpty());
    }

    @Test void rejectsOutsideWindowAndFuture() {
        var owner = user(Role.EMPLOYEE);
        LocalDate today = dates.today();
        code(409, () -> writer.save(owner, owner.id(), today.minusDays(3), "D-3"));
        code(409, () -> writer.save(owner, owner.id(), today.plusDays(1), "未来"));
        assertEquals(0, count(owner.id(), today.minusDays(3)));
        assertEquals(0, count(owner.id(), today.plusDays(1)));
    }

    @Test void todayRewriteSucceedsAndKeepsSingleRow() {
        var owner = user(Role.EMPLOYEE);
        LocalDate today = dates.today();
        long id = writer.save(owner, owner.id(), today, "初稿").id();
        long rewritten = writer.rewrite(owner, id, "按 id 改写").id();
        assertEquals(id, rewritten);
        assertEquals(1, count(owner.id(), today));
        assertEquals("按 id 改写", reader.get(owner, id).content());
    }
}
