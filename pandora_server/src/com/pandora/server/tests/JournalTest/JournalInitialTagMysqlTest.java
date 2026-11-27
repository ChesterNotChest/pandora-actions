package com.pandora.server.tests.JournalTest;
import com.pandora.server.tests.shared.ModuleTestConfiguration;
import com.pandora.server.tests.shared.TestDatabaseFixtures;

import com.pandora.server.services.JournalWriteService;


import com.pandora.server.services.AIReportModule.JournalReportPort;
import com.pandora.server.requests.TagView;
import com.pandora.server.requests.TagWrite;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.TargetType;
import com.pandora.server.services.shared.BusinessDate;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.services.JournalService;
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
import org.springframework.test.context.bean.override.mockito.MockitoBean;

import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.clearInvocations;
import static org.mockito.Mockito.verifyNoInteractions;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;

/**
 * 日志创建时初始标签：只创建时生效、原子、去重有序、失败整体回滚、报告不投递。
 */
@SpringBootTest
@ActiveProfiles("test")
@Import(ModuleTestConfiguration.class)
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
public class JournalInitialTagMysqlTest {

    @Autowired JournalWriteService writer;
    @Autowired JournalService journalService;
    @Autowired TagService tags;
    @Autowired ModuleTestConfiguration.TestUsers users;
    @Autowired BusinessDate dates;
    @Autowired JdbcTemplate jdbc;
    @MockitoBean JournalReportPort reports;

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

    private TagView tag(Role founderRole, String name) {
        return tags.create(user(founderRole), new TagWrite(name + "-" + UUID.randomUUID(), "#123456"));
    }

    private long count(long creator, LocalDate date) {
        return jdbc.queryForObject("select count(*) from journal where creator_id=? and business_date=?",
                Long.class, creator, date);
    }

    @Test void createWithInitialTagsIsAtomicAndOrdered() {
        var owner = user(Role.EMPLOYEE);
        var a = tag(Role.FOUNDER, "初始A");
        var b = tag(Role.FOUNDER, "初始B");
        LocalDate date = dates.today().minusDays(1);
        var saved = writer.save(owner, owner.id(), date, "正文\n@任务 1",
                List.of(b.tagId(), a.tagId(), b.tagId()));

        assertEquals(List.of(b, a), saved.tags());
        assertEquals(List.of(b, a), tags.selected(owner, TargetType.JOURNAL, saved.id()));
        assertEquals(1, count(owner.id(), date));
        List<Map<String, Object>> relations = jdbc.queryForList(
                "select tag_id,selection_order from tag_target where target_type='JOURNAL' "
                        + "and target_id=? and disabled=false order by selection_order", saved.id());
        assertEquals(2, relations.size());
        assertEquals(b.tagId(), ((Number) relations.get(0).get("tag_id")).longValue());
        assertEquals(1L, ((Number) relations.get(0).get("selection_order")).longValue());
        assertEquals(a.tagId(), ((Number) relations.get(1).get("tag_id")).longValue());
        assertEquals(2L, ((Number) relations.get(1).get("selection_order")).longValue());
    }

    @Test void founderAndEmployeeCanSelectExistingTagsOnOwnCreate() {
        var founder = user(Role.FOUNDER);
        var employee = user(Role.EMPLOYEE);
        var tag = tag(Role.FOUNDER, "共享标签");
        assertEquals(List.of(tag), writer.save(founder, founder.id(), dates.today(), "创始人文",
                List.of(tag.tagId())).tags());
        assertEquals(List.of(tag), writer.save(employee, employee.id(), dates.today(), "员工文",
                List.of(tag.tagId())).tags());
    }

    @Test void invalidOrDisabledInitialTagRollsBack() {
        var owner = user(Role.EMPLOYEE);
        LocalDate today = dates.today();
        clearInvocations(reports);

        var invalid = assertThrows(BusinessException.class,
                () -> journalService.save(owner, owner.id(), today, "无效标签", List.of(Long.MAX_VALUE)));
        assertEquals(400, invalid.status());
        assertEquals("VALIDATION_FAILED", invalid.code());
        assertTrue(invalid.fields().containsKey("initialTagIds"));
        assertEquals(0, count(owner.id(), today));

        var disabled = tag(Role.FOUNDER, "停用标签");
        tags.delete(user(Role.FOUNDER), disabled.tagId());
        var disabledFailure = assertThrows(BusinessException.class,
                () -> journalService.save(owner, owner.id(), today, "停用标签", List.of(disabled.tagId())));
        assertEquals(400, disabledFailure.status());
        assertEquals(0, count(owner.id(), today));
        verifyNoInteractions(reports);
    }

    @Test void updateWithNonEmptyInitialTagsConflicts() {
        var owner = user(Role.EMPLOYEE);
        var a = tag(Role.FOUNDER, "更新A");
        var b = tag(Role.FOUNDER, "更新B");
        LocalDate today = dates.today();
        var saved = writer.save(owner, owner.id(), today, "原文", List.of(a.tagId()));

        code(409, () -> writer.save(owner, owner.id(), today, "改写", List.of(b.tagId())));
        assertEquals("原文", jdbc.queryForObject("select content from journal where id=?", String.class, saved.id()));
        assertEquals(List.of(a), tags.selected(owner, TargetType.JOURNAL, saved.id()));
    }

    @Test void omittedInitialTagsPreserveExistingTags() {
        var owner = user(Role.EMPLOYEE);
        var a = tag(Role.FOUNDER, "保留A");
        LocalDate today = dates.today();
        var saved = writer.save(owner, owner.id(), today, "原文", List.of(a.tagId()));

        var updated = writer.save(owner, owner.id(), today, "旧客户端更新");
        assertEquals("旧客户端更新", updated.content());
        assertEquals(List.of(a), tags.selected(owner, TargetType.JOURNAL, saved.id()));
    }

    @Test void explicitNullOrEmptyInitialTagsPreserveExistingTags() {
        var owner = user(Role.EMPLOYEE);
        var a = tag(Role.FOUNDER, "显式保留");
        LocalDate today = dates.today();
        var saved = writer.save(owner, owner.id(), today, "原文", List.of(a.tagId()));

        var withNull = writer.save(owner, owner.id(), today, "显式 null 更新", (List<Long>) null);
        var withEmpty = writer.save(owner, owner.id(), today, "显式空列表更新", List.of());

        assertEquals("显式 null 更新", withNull.content());
        assertEquals("显式空列表更新", withEmpty.content());
        assertEquals(List.of(a), tags.selected(owner, TargetType.JOURNAL, saved.id()));
    }

    @Test void initialTagsCannotBypassJournalCreatePermission() {
        var owner = user(Role.EMPLOYEE);
        var peer = user(Role.EMPLOYEE);
        var tag = tag(Role.FOUNDER, "权限标签");
        LocalDate today = dates.today();

        var failure = assertThrows(BusinessException.class,
                () -> writer.save(peer, owner.id(), today, "越权", List.of(tag.tagId())));
        assertEquals(403, failure.status());
        assertEquals(0, count(owner.id(), today));
        assertEquals(0, jdbc.queryForObject("select count(*) from tag_target where tag_id=?",
                Long.class, tag.tagId()));
    }
}
