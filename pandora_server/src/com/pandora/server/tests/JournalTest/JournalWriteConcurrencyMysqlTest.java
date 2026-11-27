package com.pandora.server.tests.JournalTest;
import com.pandora.server.tests.shared.ModuleTestConfiguration;
import com.pandora.server.tests.shared.TestDatabaseFixtures;

import com.pandora.server.services.JournalWriteService;


import com.pandora.server.requests.TagView;
import com.pandora.server.requests.TagWrite;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.TargetType;
import com.pandora.server.services.shared.BusinessDate;
import com.pandora.server.services.shared.BusinessException;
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
import java.util.List;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.*;
import java.util.concurrent.atomic.AtomicInteger;

import static org.junit.jupiter.api.Assertions.*;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;

/**
 * 同一创建人同一历史日的并发补写：用户行锁 + 唯一约束，只允许一个胜者，
 * 后到请求 409 且不得写入自己的标签关系。
 */
@SpringBootTest
@ActiveProfiles("test")
@Import(ModuleTestConfiguration.class)
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
public class JournalWriteConcurrencyMysqlTest {

    @Autowired JournalWriteService writer;
    @Autowired TagService tags;
    @Autowired ModuleTestConfiguration.TestUsers users;
    @Autowired BusinessDate dates;
    @Autowired JdbcTemplate jdbc;

    private final Set<Long> created = ConcurrentHashMap.newKeySet();
    private final AtomicInteger suffix = new AtomicInteger();

    private com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact user(Role role) {
        var user = users.create(role);
        created.add(user.id());
        return user;
    }

    @AfterEach
    void cleanup() {
        TestDatabaseFixtures.deleteJournalRowsFor(jdbc, created);
        for (Long id : created) {
            jdbc.update("delete from app_user where user_id=?", id);
        }
        created.clear();
    }

    private void persistUser(long id) {
        TestDatabaseFixtures.upsertUser(jdbc, id,
                "journal-concurrency-" + id + "-" + suffix.incrementAndGet(),
                "并发用户", "员工");
    }

    private TagView tag(String name) {
        var founder = user(Role.FOUNDER);
        return tags.create(founder, new TagWrite(name + "-" + UUID.randomUUID(), "#123456"));
    }

    private record Attempt(Long id, boolean conflict) {
    }

    private Attempt attempt(com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact owner,
                            LocalDate target, String content, Long tagId) {
        try {
            return new Attempt(writer.save(owner, owner.id(), target, content,
                    tagId == null ? null : List.of(tagId)).id(), false);
        } catch (BusinessException ex) {
            assertEquals(409, ex.status(), "并发后到者必须是 STATE_CONFLICT");
            return new Attempt(null, true);
        }
    }

    private List<Attempt> race(com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact owner,
                               LocalDate target, String firstContent, Long firstTag,
                               String secondContent, Long secondTag) throws Exception {
        ExecutorService pool = Executors.newFixedThreadPool(2);
        CountDownLatch start = new CountDownLatch(1);
        try {
            Future<Attempt> a = pool.submit(() -> {
                start.await();
                return attempt(owner, target, firstContent, firstTag);
            });
            Future<Attempt> b = pool.submit(() -> {
                start.await();
                return attempt(owner, target, secondContent, secondTag);
            });
            start.countDown();
            return List.of(a.get(20, TimeUnit.SECONDS), b.get(20, TimeUnit.SECONDS));
        } finally {
            pool.shutdownNow();
        }
    }

    @Test void concurrentMissingBackfillHasOneWinner() throws Exception {
        var owner = user(Role.EMPLOYEE);
        persistUser(owner.id());
        var first = tag("并发甲");
        var second = tag("并发乙");
        LocalDate target = dates.today().minusDays(1);

        List<Attempt> results = race(owner, target, "甲正文", first.tagId(), "乙正文", second.tagId());
        assertEquals(1, results.stream().filter(result -> !result.conflict()).count());
        assertEquals(1, results.stream().filter(Attempt::conflict).count());
        long id = results.stream().filter(result -> !result.conflict()).findFirst().orElseThrow().id();
        assertEquals(1, jdbc.queryForObject("select count(*) from journal where creator_id=? and business_date=?",
                Long.class, owner.id(), target));
        String content = jdbc.queryForObject("select content from journal where id=?", String.class, id);
        assertEquals(results.get(0).conflict() ? "乙正文" : "甲正文", content,
                "后到的失败请求不得覆盖成功请求的正文");
        List<TagView> selected = tags.selected(owner, TargetType.JOURNAL, id);
        assertEquals(1, selected.size(), "只写入胜者的一个标签");
        assertEquals(content.equals("甲正文") ? first.tagId() : second.tagId(), selected.get(0).tagId());
    }

    @Test void concurrentBackfillWithoutTagsPreservesWinningContent() throws Exception {
        var owner = user(Role.EMPLOYEE);
        persistUser(owner.id());
        LocalDate target = dates.today().minusDays(1);
        List<Attempt> results = race(owner, target, "甲正文", null, "乙正文", null);
        assertEquals(1, results.stream().filter(Attempt::conflict).count());
        long winner = results.stream().filter(result -> !result.conflict()).findFirst().orElseThrow().id();
        String content = jdbc.queryForObject("select content from journal where id=?", String.class, winner);
        assertEquals(results.get(0).conflict() ? "乙正文" : "甲正文", content,
                "后到的失败请求不得覆盖成功请求的正文");
        assertEquals(1, jdbc.queryForObject("select count(*) from journal where creator_id=? and business_date=?",
                Long.class, owner.id(), target));
    }

    @Test void concurrentBackfillDoesNotOverwriteTags() throws Exception {
        var owner = user(Role.EMPLOYEE);
        persistUser(owner.id());
        var first = tag("标签甲");
        var second = tag("标签乙");
        LocalDate target = dates.today().minusDays(2);

        List<Attempt> results = race(owner, target, "甲", first.tagId(), "乙", second.tagId());
        Attempt winner = results.stream().filter(result -> !result.conflict()).findFirst().orElseThrow();
        assertEquals(1, results.stream().filter(Attempt::conflict).count());
        List<TagView> selected = tags.selected(owner, TargetType.JOURNAL, winner.id());
        assertEquals(1, selected.size());
        long relations = jdbc.queryForObject("select count(*) from tag_target where target_type='JOURNAL' "
                + "and target_id=? and disabled=false", Long.class, winner.id());
        assertEquals(1, relations, "后到者不得追加或替换标签关系");
    }
}
