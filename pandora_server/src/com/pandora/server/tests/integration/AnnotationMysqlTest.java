package com.pandora.server.tests.integration;
import com.pandora.server.services.JournalModule.JournalReader;
import com.pandora.server.services.JournalModule.JournalWriter;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.services.shared.BusinessDate;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.tests.TaskTest.TaskFixture;
import com.pandora.server.tests.shared.ModuleTestConfiguration;
import com.pandora.server.tests.shared.TestDatabaseFixtures;

import com.pandora.server.services.JournalService;
import com.pandora.server.services.JournalWriteService;




import com.pandora.server.requests.*;
import com.pandora.server.services.AIReportModule.JournalReportPort;
import com.pandora.server.schema.*;
import com.pandora.server.services.*;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.context.bean.override.mockito.MockitoSpyBean;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import com.pandora.server.repositories.TagRepository.TagRepository;
import com.pandora.server.repositories.TagTargetRepository.TagTargetRepository;
import org.springframework.http.MediaType;
import org.springframework.context.annotation.Import;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;
import org.mockito.Mockito;
import java.time.*;
import java.time.temporal.ChronoUnit;
import java.util.*;
import java.util.concurrent.*;
import static org.junit.jupiter.api.Assertions.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

/** 真实 Flyway、权限 SQL、事务和 InnoDB 锁；测试身份只替代认证事实。 */
@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
@Import(ModuleTestConfiguration.class)
@EnabledIfEnvironmentVariable(named="PANDORA_MYSQL_TEST", matches="true")
public class AnnotationMysqlTest {
    @Autowired CommentService comments;
    @Autowired TagService tags;
    @Autowired JournalWriteService writer;
    @MockitoSpyBean BusinessDate dates;
    @Autowired ModuleTestConfiguration.TestUsers users;
    @Autowired JdbcTemplate jdbc;
    @Autowired PlatformTransactionManager manager;
    @Autowired TaskService tasks;
    @Autowired MockMvc http;
    @Autowired JournalService journals;
    @MockitoSpyBean TagRepository tagRepository;
    @MockitoSpyBean TagTargetRepository tagTargetRepository;
    @MockitoBean JournalReportPort reports;

    private long journal(PermissionEvaluator.UserFact owner) {
        return writer.save(owner, owner.id(), dates.today(), "原文不变").id();
    }
    private static void code(int code, Runnable action) {
        assertEquals(code, assertThrows(BusinessException.class, action::run).status());
    }
    private TagView tag(PermissionEvaluator.UserFact founder, String name) {
        return tags.create(founder, new TagWrite(name + "-" + UUID.randomUUID(), "#12abEF"));
    }
    @Test void namesAreUniqueOnCreateAndRenameAndReusableAfterDeletion() {
        var founder = users.create(Role.FOUNDER);
        var owner = users.create(Role.EMPLOYEE);
        String name = "唯一-" + UUID.randomUUID();
        long journal = journal(owner);
        var a = tags.create(founder, new TagWrite("  " + name + "  ", "#FFFFFF"));
        tags.mark(owner, TargetType.JOURNAL, journal, a.tagId(), true);
        code(409, () -> tags.create(founder, new TagWrite(name, "#000000")));
        var b = tag(founder, "其他");
        code(409, () -> tags.edit(founder, b.tagId(), new TagWrite(name, "#000000")));
        assertEquals(List.of(a), tags.selected(owner, TargetType.JOURNAL, journal),
                "冲突后原标签与已选关系都不变");
        var recolored = tags.edit(founder, a.tagId(), new TagWrite(name, "#123456"));
        assertEquals(name, recolored.content());
        assertEquals("#123456", recolored.colorTagHex());
        assertEquals(List.of(recolored), tags.selected(owner, TargetType.JOURNAL, journal));
        tags.delete(founder, a.tagId());
        assertTrue(tags.selected(owner, TargetType.JOURNAL, journal).isEmpty());
        var recreated = tags.create(founder, new TagWrite(name, "#000000"));
        assertEquals(name, recreated.content());
        assertNotEquals(a.tagId(), recreated.tagId());
        assertEquals(1, jdbc.queryForObject("select count(*) from tag where content=? and disabled=true", Integer.class, name));
        assertEquals(0, jdbc.queryForObject("select count(*) from tag_target where tag_id=? and disabled=false", Integer.class, a.tagId()));
    }
    @Test void concurrentDuplicateNamesHaveExactlyOneWinner() throws Exception {
        var founder = users.create(Role.FOUNDER);
        String name = "并发同名-" + UUID.randomUUID();
        var pool = Executors.newFixedThreadPool(2);
        var gate = new CountDownLatch(1);
        Callable<Integer> create = () -> {
            assertTrue(gate.await(5, TimeUnit.SECONDS));
            try { tags.create(founder, new TagWrite(name, "#FFFFFF")); return 201; }
            catch (BusinessException failure) { return failure.status(); }
        };
        try {
            var a = pool.submit(create); var b = pool.submit(create); gate.countDown();
            assertEquals(List.of(201,409), java.util.stream.Stream.of(a.get(15,TimeUnit.SECONDS), b.get(15,TimeUnit.SECONDS)).sorted().toList());
            assertEquals(1, jdbc.queryForObject("select count(*) from tag where content=? and disabled=false", Integer.class, name));
        } finally { pool.shutdownNow(); }
    }
    @Test void commentsRemainReadableAndHaveNoDeletionEndpointForAnyRole() throws Exception {
        var owner = users.create(Role.EMPLOYEE);
        var admin = users.create(Role.ADMIN);
        var founder = users.create(Role.FOUNDER);
        long id = journal(owner);
        var saved = comments.create(owner, new CommentWrite(TargetType.JOURNAL, id, "  文本 <script>纯文本</script>  "));
        assertEquals(owner.id(), saved.creatorId());
        assertEquals("文本 <script>纯文本</script>", saved.comment());
        for (var actor : List.of(owner, admin, founder)) {
            http.perform(delete("/api/comments/" + saved.commentId())
                    .header("Authorization", users.authorization(actor)))
                    .andExpect(status().isNotFound());
            assertEquals(1, comments.page(actor, TargetType.JOURNAL, id, 0, 20).total());
        }
        http.perform(get("/api/comments").header("Authorization", users.authorization(owner))
                .param("targetType", "JOURNAL").param("targetId", "" + id))
                .andExpect(status().isOk()).andExpect(jsonPath("$.data.items[0].canDelete").doesNotExist());
        assertEquals(false, jdbc.queryForObject("select disabled from comment where comment_id=?", Boolean.class, saved.commentId()));
    }
    @Test void legacyDeletedCommentsRemainHiddenWithoutADeletionOrRestoreMethod() {
        var owner = users.create(Role.EMPLOYEE);
        long id = journal(owner);
        jdbc.update("insert into comment (comment, target_type, target_id, creator_id, created_at, disabled) values (?, 'JOURNAL', ?, ?, current_timestamp(3), true)",
                "旧版已经删除的评论", id, owner.id());
        var created = comments.create(owner, new CommentWrite(TargetType.JOURNAL, id, "新评论"));
        var page = comments.page(owner, TargetType.JOURNAL, id, 0, 20);
        assertEquals(1, page.total());
        assertEquals(created.commentId(), page.items().get(0).commentId());
    }
    @org.junit.jupiter.params.ParameterizedTest
    @org.junit.jupiter.params.provider.ValueSource(ints = {1, 2, 500000, 999999, 1000000})
    void commentContentAcceptsFivePointLengths(int length) {
        var owner = users.create(Role.EMPLOYEE);
        long id = journal(owner);
        String body = "a".repeat(length);
        var saved = comments.create(owner, new CommentWrite(TargetType.JOURNAL, id, body));
        assertEquals(length, saved.comment().length());
        assertEquals(body, saved.comment());
        var page = comments.page(owner, TargetType.JOURNAL, id, 0, 20);
        assertEquals(1L, page.total());
        assertEquals(saved, page.items().get(0));
        assertEquals("原文不变", jdbc.queryForObject("select content from journal where id=?", String.class, id));
    }

    @org.junit.jupiter.params.ParameterizedTest
    @org.junit.jupiter.params.provider.ValueSource(ints = {1, 2, 50, 99, 100})
    void commentPageAcceptsFivePointSizes(int size) {
        var owner = users.create(Role.EMPLOYEE);
        long id = journal(owner);
        var first = comments.create(owner, new CommentWrite(TargetType.JOURNAL, id, "第一条"));
        var second = comments.create(owner, new CommentWrite(TargetType.JOURNAL, id, "第二条"));
        jdbc.update("update comment set created_at='2026-10-22 00:00:00.000' where target_type='JOURNAL' and target_id=?", id);
        var page = comments.page(owner, TargetType.JOURNAL, id, 0, size);
        assertEquals(0, page.page());
        assertEquals(size, page.size());
        assertEquals(2L, page.total());
        assertEquals(Math.min(size, 2), page.items().size());
        assertEquals(first.commentId(), page.items().get(0).commentId());
        if (size >= 2) assertEquals(second.commentId(), page.items().get(1).commentId());
        assertEquals(size >= 2, page.last());
    }

    @Test void commentAuthorLosesReadAndWriteAfterJournalViewRevoked() {
        var owner = users.create(Role.EMPLOYEE);
        long id = journal(owner);
        comments.create(owner, new CommentWrite(TargetType.JOURNAL, id, "撤权前评论"));
        try {
            jdbc.update("update role_permission set permission_entity_name='stp:view:jrnl' "
                    + "where role_name='EMPLOYEE' and operation_name='view' and resource_name='jrnl'");
            code(403, () -> comments.page(owner, TargetType.JOURNAL, id, 0, 20));
            code(403, () -> comments.create(owner, new CommentWrite(TargetType.JOURNAL, id, "撤权后评论")));
            assertEquals(1, jdbc.queryForObject("select count(*) from comment "
                    + "where target_type='JOURNAL' and target_id=?", Integer.class, id));
        } finally {
            jdbc.update("update role_permission set permission_entity_name='hie:view:jrnl' "
                    + "where role_name='EMPLOYEE' and operation_name='view' and resource_name='jrnl'");
        }
        assertEquals(1, comments.page(owner, TargetType.JOURNAL, id, 0, 20).total());
    }

    @Test void deletedJournalCommentPageHidesTotalAndKeepsCommentRows() {
        var owner = users.create(Role.EMPLOYEE);
        long id = journal(owner);
        comments.create(owner, new CommentWrite(TargetType.JOURNAL, id, "评论一"));
        comments.create(owner, new CommentWrite(TargetType.JOURNAL, id, "评论二"));
        jdbc.update("update journal set disabled=true where id=?", id);

        BusinessException failure = assertThrows(BusinessException.class,
                () -> comments.page(owner, TargetType.JOURNAL, id, 0, 20));

        assertEquals("NOT_FOUND", failure.code());
        assertEquals(404, failure.status());
        assertTrue(failure.fields().isEmpty(), "分页失败不得泄露total或items");
        assertEquals(2, jdbc.queryForObject("select count(*) from comment "
                + "where target_type='JOURNAL' and target_id=?", Integer.class, id));
        code(404, () -> comments.create(owner, new CommentWrite(TargetType.JOURNAL, id, "已删目标")));
    }

    // 修改输入：改评论正文和目标日志；正文不变、评论写入成功且报告投递端口零调用必须同时成立。
    @Test void journalCommentsDoNotDispatchAiReports() {
        var owner = users.create(Role.EMPLOYEE);
        long id = journal(owner);
        Mockito.clearInvocations(reports);

        var saved = comments.create(owner, new CommentWrite(TargetType.JOURNAL, id, "仅追加评论"));

        assertEquals("仅追加评论", saved.comment());
        assertEquals(1, comments.page(owner, TargetType.JOURNAL, id, 0, 20).total());
        assertEquals("原文不变", jdbc.queryForObject("select content from journal where id=?", String.class, id));
        Mockito.verifyNoInteractions(reports);
    }

    @Test void commentInputAndPermissionAndStablePagination() {
        var owner = users.create(Role.EMPLOYEE);
        var peer = users.create(Role.EMPLOYEE);
        long id = journal(owner);
        code(400, () -> comments.create(owner, new CommentWrite(TargetType.JOURNAL, id, " \n")));
        code(400, () -> comments.create(owner, new CommentWrite(TargetType.JOURNAL, id, "a".repeat(1000001))));
        code(403, () -> comments.create(peer, new CommentWrite(TargetType.JOURNAL, id, "不允许")));
        code(403, () -> comments.page(peer, TargetType.JOURNAL, id, 0, 20));
        code(400, () -> comments.page(owner, TargetType.JOURNAL, id, -1, 20));
        code(400, () -> comments.page(owner, TargetType.JOURNAL, id, 0, 0));
        code(400, () -> comments.page(owner, TargetType.JOURNAL, id, 0, 101));
        var a = comments.create(owner, new CommentWrite(TargetType.JOURNAL, id, "a".repeat(1000000)));
        var b = comments.create(owner, new CommentWrite(TargetType.JOURNAL, id, "第二条"));
        jdbc.update("update comment set created_at='2026-10-22 00:00:00.000' where target_type='JOURNAL' and target_id=?", id);
        assertEquals(a.commentId(), comments.page(owner, TargetType.JOURNAL, id, 0, 1).items().get(0).commentId());
        var second = comments.page(owner, TargetType.JOURNAL, id, 1, 1);
        assertEquals(b.commentId(), second.items().get(0).commentId());
        assertEquals(2, second.total()); assertTrue(second.last());
        assertEquals("原文不变", jdbc.queryForObject("select content from journal where id=?", String.class, id));
    }
    @Test void identicalNumericTaskAndJournalIdsHaveSeparateCommentThreads() {
        var owner = users.create(Role.FOUNDER);
        // 当前任务模型不再有独立 disabled；同号目标用真实任务行 + 有效部门，
        // 仍只验证 task/journal 两个目标线程按 TargetType 隔离。
        TestDatabaseFixtures.upsertUser(jdbc, owner.id(),
                "annotation-same-id-" + owner.id(), "同号创建人", "创始人");
        long id = Math.max(
                jdbc.queryForObject("select coalesce(max(id), 0) from journal", Long.class),
                jdbc.queryForObject("select coalesce(max(id), 0) from task", Long.class)) + 1;
        int departmentId = jdbc.queryForObject(
                "select coalesce(max(dept_id), 0) + 1 from department", Integer.class);
        jdbc.update("insert into department(dept_id, dept_name, status, created_at, updated_at) "
                        + "values (?, ?, 'ENABLED', current_timestamp(3), current_timestamp(3))",
                departmentId, "同号任务部门-" + id);
        jdbc.update("insert into journal(id,content,creator_id,business_date,disabled) values(?,?,?,?,false)",
                id, "同号日志", owner.id(), dates.today());
        jdbc.update("""
                insert into task(id, name, detail, creator_id, department_id, responsible_user_id,
                                 start_time, end_time, status, all_day, effective_end_time,
                                 notification_revision, created_time)
                values (?, ?, ?, ?, ?, ?, '2026-10-01', '2026-11-01', 'IN_PROGRESS', false,
                        '2026-11-01', 0, '2026-10-01')
                """, id, "同号任务", "同号任务详情", owner.id(), departmentId, owner.id());
        comments.create(owner,new CommentWrite(TargetType.TASK,id,"任务讨论"));
        comments.create(owner,new CommentWrite(TargetType.JOURNAL,id,"日志讨论"));
        assertEquals(List.of("任务讨论"),comments.page(owner,TargetType.TASK,id,0,20).items().stream().map(CommentView::comment).toList());
        assertEquals(List.of("日志讨论"),comments.page(owner,TargetType.JOURNAL,id,0,20).items().stream().map(CommentView::comment).toList());
    }
    @Test void historicalAndClosedTargetsAllowCommentsButNotTags() {
        var owner = users.create(Role.EMPLOYEE);
        var founder = users.create(Role.FOUNDER);
        long id = journal(owner);
        // 历史行连创建时刻一起前移：日志可编辑窗口按「新建后 24 小时」判定，
        // 只改 business_date 会让这条记录仍落在窗口内。
        jdbc.update("update journal set business_date=?, created_at = utc_timestamp(3) - interval 4 day "
                        + "where id=?",
                dates.today().minusDays(3), id);
        comments.create(owner, new CommentWrite(TargetType.JOURNAL, id, "历史可讨论"));
        var tag = tag(founder, "历史");
        code(409, () -> tags.mark(owner, TargetType.JOURNAL, id, tag.tagId(), true));
        assertFalse(tags.editable(owner, TargetType.JOURNAL, id));
        var request = users.inDepartment(owner.id(), TaskFixture.createRequest("closed", "正文", LocalDateTime.of(2026,10,1,0,0),
                LocalDateTime.of(2026,11,1,0,0), List.of()));
        long task = tasks.create(owner.id(), request).task().id();
        jdbc.update("update task set status='CLOSED' where id=?", task);
        comments.create(owner, new CommentWrite(TargetType.TASK, task, "终态仍可讨论"));
        code(409, () -> tags.mark(owner, TargetType.TASK, task, tag.tagId(), true));
        assertFalse(tags.editable(owner, TargetType.TASK, task));
    }

    @Test void historicalJournalCommentsRemainAvailable() {
        var owner = users.create(Role.EMPLOYEE);
        long id = journal(owner);
        jdbc.update("update journal set business_date=? where id=?", dates.today().minusDays(3), id);
        var comment = comments.create(owner, new CommentWrite(TargetType.JOURNAL, id, "历史评论"));
        assertEquals(comment.commentId(),
                comments.page(owner, TargetType.JOURNAL, id, 0, 20).items().get(0).commentId());
        assertEquals("原文不变", jdbc.queryForObject("select content from journal where id=?", String.class, id));
        assertTrue(tags.selected(owner, TargetType.JOURNAL, id).isEmpty());
    }

    @Test void backfilledJournalTagEditsAllowedWithinWindow() {
        var owner = users.create(Role.EMPLOYEE);
        var founder = users.create(Role.FOUNDER);
        var tag = tag(founder, "补写后仍可改");
        LocalDate target = dates.today().minusDays(1);
        long id = writer.save(owner, owner.id(), target, "补写原文", List.of(tag.tagId())).id();

        assertTrue(tags.editable(owner, TargetType.JOURNAL, id));
        assertTrue(tags.mark(owner, TargetType.JOURNAL, id, tag.tagId(), false).isEmpty());
        assertTrue(tags.selected(owner, TargetType.JOURNAL, id).isEmpty());
        assertEquals("补写原文", jdbc.queryForObject("select content from journal where id=?", String.class, id));
    }

    @Test void backfilledJournalTagEditsRejectedAfterWindow() {
        var owner = users.create(Role.EMPLOYEE);
        var founder = users.create(Role.FOUNDER);
        var tag = tag(founder, "超出窗口");
        LocalDate target = dates.today().minusDays(1);
        long id = writer.save(owner, owner.id(), target, "补写原文", List.of(tag.tagId())).id();

        Mockito.doReturn(Instant.now().plus(25, ChronoUnit.HOURS)).when(dates).now();

        assertFalse(tags.editable(owner, TargetType.JOURNAL, id));
        code(409, () -> tags.mark(owner, TargetType.JOURNAL, id, tag.tagId(), false));
        assertEquals("补写原文", jdbc.queryForObject("select content from journal where id=?", String.class, id));
        assertEquals(List.of(tag), tags.selected(owner, TargetType.JOURNAL, id));
    }

    @Test void journalTagWriteRequiresTodayAndViewOnlyCanRead() {
        var owner = users.create(Role.EMPLOYEE);
        var founder = users.create(Role.FOUNDER);
        long id = journal(owner);
        var tag = tag(founder, "读写边界");
        assertTrue(tags.editable(owner, TargetType.JOURNAL, id));
        assertEquals(1, tags.mark(owner, TargetType.JOURNAL, id, tag.tagId(), true).size());

        assertTrue(tags.selected(founder, TargetType.JOURNAL, id).stream()
                .anyMatch(selected -> selected.tagId() == tag.tagId()));
        assertFalse(tags.editable(founder, TargetType.JOURNAL, id));
        code(403, () -> tags.mark(founder, TargetType.JOURNAL, id, tag.tagId(), true));
    }

    @Test void tagEligibilitySurvivesMidnightWithinWindow() {
        var owner = users.create(Role.EMPLOYEE);
        var founder = users.create(Role.FOUNDER);
        long id = journal(owner);
        var tag = tag(founder, "跨日仍可改");
        LocalDate today = dates.today();
        Mockito.doReturn(today, today.plusDays(1)).when(dates).today();

        assertTrue(tags.editable(owner, TargetType.JOURNAL, id));
        assertEquals(1, tags.mark(owner, TargetType.JOURNAL, id, tag.tagId(), true).size());
        assertFalse(tags.selected(owner, TargetType.JOURNAL, id).isEmpty());
        assertEquals("原文不变", jdbc.queryForObject("select content from journal where id=?", String.class, id));
    }

    @Test void journalTagEligibilityUsesCreationWindow() {
        var owner = users.create(Role.EMPLOYEE);
        var founder = users.create(Role.FOUNDER);
        long id = journal(owner);
        var tag = tag(founder, "窗口一致");
        assertTrue(tags.editable(owner, TargetType.JOURNAL, id));
        assertEquals(1, tags.mark(owner, TargetType.JOURNAL, id, tag.tagId(), true).size());
        // 业务日期前移不再单独决定资格：仍在 24 小时窗口内就允许改标签。
        for (int age = 1; age <= 2; age++) {
            jdbc.update("update journal set business_date=? where id=?", dates.today().minusDays(age), id);
            assertTrue(tags.editable(owner, TargetType.JOURNAL, id));
            assertTrue(tags.mark(owner, TargetType.JOURNAL, id, tag.tagId(), false).isEmpty());
            assertEquals(1, tags.mark(owner, TargetType.JOURNAL, id, tag.tagId(), true).size());
        }
        // 超出 24 小时窗口后，即使业务日期仍是今天也不再可编辑。
        Mockito.doReturn(Instant.now().plus(25, ChronoUnit.HOURS)).when(dates).now();
        jdbc.update("update journal set business_date=? where id=?", dates.today(), id);
        assertFalse(tags.editable(owner, TargetType.JOURNAL, id));
        code(409, () -> tags.mark(owner, TargetType.JOURNAL, id, tag.tagId(), false));
        assertEquals(1, tags.selected(owner, TargetType.JOURNAL, id).size(), "超出窗口后标签关系保持不变");
    }
    @Test void viewOnlyUserHasFalseTagEditableAndForbiddenWrite() {
        var owner = users.create(Role.EMPLOYEE);
        var founder = users.create(Role.FOUNDER);
        var leader = users.create(Role.TEAM_LEAD);
        users.subordinate(leader.id(), owner.id());
        long journal = journal(owner);
        var tag = tag(founder, "只读权限");
        assertTrue(tags.selected(founder, TargetType.JOURNAL, journal).isEmpty());
        assertFalse(tags.editable(founder, TargetType.JOURNAL, journal));
        code(403, () -> tags.mark(founder, TargetType.JOURNAL, journal, tag.tagId(), true));
        assertTrue(tags.selected(founder, TargetType.JOURNAL, journal).isEmpty());
        // Team leads cannot view unrelated teams' tasks. Give this read-only
        // fixture a real association rather than relying on the old role-only hierarchy.
        TestDatabaseFixtures.upsertUser(jdbc, leader.id(), "tag-view-"+leader.id(), "只读关联人", "团队长");
        long task = tasks.create(owner.id(), users.inDepartment(owner.id(), TaskFixture.createRequest("可看不可改", "正文",
                LocalDateTime.of(2026,10,1,0,0), LocalDateTime.of(2026,11,1,0,0), List.of(leader.id())))).task().id();
        assertTrue(tags.selected(leader, TargetType.TASK, task).isEmpty());
        assertFalse(tags.editable(leader, TargetType.TASK, task));
        code(403, () -> tags.mark(leader, TargetType.TASK, task, tag.tagId(), true));
        code(403, () -> tags.mark(leader, TargetType.TASK, task, tag.tagId(), false));
    }
    @Test void definitionsAreFounderOnlyAndValidated() {
        var founder = users.create(Role.FOUNDER);
        var created = tag(founder, "颜色");
        assertEquals("#12ABEF", created.colorTagHex());
        for (Role role : Role.values()) if (role != Role.FOUNDER) {
            var actor = users.create(role);
            code(403, () -> tag(actor, "不得创建"));
            code(403, () -> tags.edit(actor, created.tagId(), new TagWrite("改名", "#FFFFFF")));
            code(403, () -> tags.delete(actor, created.tagId()));
        }
        code(400, () -> tags.create(founder, new TagWrite("a".repeat(1000001), "#FFFFFF")));
        code(400, () -> tags.create(founder, new TagWrite("a", "#FFFFFFFF")));
        code(400, () -> tags.create(founder, new TagWrite("a", "red")));
        long tagsBeforeInvalidColors = jdbc.queryForObject("select count(*) from tag", Long.class);
        code(400, () -> tags.create(founder, new TagWrite("a", "12abEF")));
        code(400, () -> tags.create(founder, new TagWrite("a", "#GGGGGG")));
        assertEquals(tagsBeforeInvalidColors,
                jdbc.queryForObject("select count(*) from tag", Long.class),
                "非法颜色不得新增标签");
        code(400, () -> tags.edit(founder, created.tagId(), new TagWrite("不应改名", "#GGGGGG")));
        assertEquals(created.content(), jdbc.queryForObject(
                "select content from tag where tag_id=?", String.class, created.tagId()));
        assertEquals("#12ABEF", jdbc.queryForObject(
                "select color_tag_HEX from tag where tag_id=?", String.class, created.tagId()));
        String longName = UUID.randomUUID() + "a".repeat(1000000 - 36);
        assertNotNull(tags.create(founder, new TagWrite(longName, "#000000")));
    }
    @Test void realHttpAuthenticationValidationAndAuthorOwnership() throws Exception {
        var owner = users.create(Role.EMPLOYEE); long id = journal(owner);
        String auth = users.authorization(owner);
        http.perform(get("/api/comments").param("targetType", "JOURNAL").param("targetId", "" + id))
                .andExpect(status().isUnauthorized());
        http.perform(get("/api/comments").header("Authorization", auth)
                .param("targetType", "UNSAFE").param("targetId", "" + id))
                .andExpect(status().isBadRequest());
        http.perform(post("/api/comments").header("Authorization", auth).contentType(MediaType.APPLICATION_JSON)
                .content("{\"targetType\":\"JOURNAL\",\"targetId\":" + id + ",\"comment\":\"hello\",\"creatorId\":1}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.data.creatorId").value(owner.id()));
        http.perform(get("/api/comments").header("Authorization", auth)
                .param("targetType", "JOURNAL").param("targetId", "" + id).param("size", "101"))
                .andExpect(status().isBadRequest());
        http.perform(post("/api/tags").header("Authorization", auth).contentType(MediaType.APPLICATION_JSON)
                .content("{\"content\":\"forbidden\",\"colorTagHex\":\"#000000\"}"))
                .andExpect(status().isForbidden());
        var peer = users.create(Role.EMPLOYEE);
        http.perform(get("/api/comments").header("Authorization", users.authorization(peer))
                .param("targetType", "JOURNAL").param("targetId", "" + id))
                .andExpect(status().isForbidden());
        http.perform(get("/api/comments").header("Authorization", auth)
                .param("targetType", "JOURNAL").param("targetId", "9223372036854775807"))
                .andExpect(status().isNotFound());
    }
    @Test void targetResponsesIncludeFreshOrderedTags() {
        // 使用独立日志作者，避免唯一管理员的同日日志复用其它用例的标签。
        var founder = users.create(Role.FOUNDER); var owner = users.create(Role.EMPLOYEE);
        var a = tag(founder, "投影A"); var b = tag(founder, "投影B");
        long journal = journal(owner);
        tags.mark(owner, TargetType.JOURNAL, journal, b.tagId(), true);
        tags.mark(owner, TargetType.JOURNAL, journal, a.tagId(), true);
        assertEquals(List.of(b,a), journals.get(owner, journal).tags());
        assertEquals(List.of(b,a), journals.page(owner, owner.id(), dates.today(), dates.today(), 0, 20).items().get(0).tags());
        String name = "projection-" + UUID.randomUUID();
        long task = tasks.create(owner.id(), users.inDepartment(owner.id(), TaskFixture.createRequest(name, "正文", LocalDateTime.of(2026,10,1,0,0),
                LocalDateTime.of(2026,11,1,0,0), List.of()))).task().id();
        tags.mark(owner, TargetType.TASK, task, b.tagId(), true);
        assertEquals(List.of(b), tasks.detail(owner.id(), task).tags());
        assertEquals(List.of(b), tasks.list(owner.id(), null, name, null, null, 0, 20).items().get(0).tags());
        var changed = tags.edit(founder, b.tagId(), new TagWrite("投影已更新-" + UUID.randomUUID(), "#112233"));
        assertEquals(List.of(changed), tasks.detail(owner.id(), task).tags());
    }
    @Test void selectionOrderSurvivesRetriesRemovalReadditionAndDefinitionChanges() {
        var founder = users.create(Role.FOUNDER);
        var owner = users.create(Role.EMPLOYEE);
        var admin = users.create(Role.ADMIN);
        long id = journal(owner);
        String taskName = "tag-delete-" + UUID.randomUUID();
        long task = tasks.create(admin.id(), users.inDepartment(admin.id(), TaskFixture.createRequest(taskName,
                TaskFixture.at(1), TaskFixture.at(5), List.of()))).task().id();
        var a = tag(founder, "A"); var b = tag(founder, "B");
        tags.mark(owner, TargetType.JOURNAL, id, a.tagId(), true);
        tags.mark(owner, TargetType.JOURNAL, id, b.tagId(), true);
        tags.mark(admin, TargetType.TASK, task, b.tagId(), true);
        assertEquals(List.of(a,b), tags.mark(owner, TargetType.JOURNAL, id, a.tagId(), true));
        tags.mark(owner, TargetType.JOURNAL, id, a.tagId(), false);
        tags.mark(owner, TargetType.JOURNAL, id, a.tagId(), false);
        assertEquals(List.of(b,a), tags.mark(owner, TargetType.JOURNAL, id, a.tagId(), true));
        var changed = tags.edit(founder, b.tagId(), new TagWrite("新名称", "#FFFFFF"));
        assertEquals(changed, tags.selected(owner, TargetType.JOURNAL, id).get(0));
        tags.delete(founder, b.tagId());
        assertEquals(List.of(a), tags.selected(owner, TargetType.JOURNAL, id));
        assertEquals("原文不变", jdbc.queryForObject("select content from journal where id=?", String.class, id));
        assertTrue(tags.selected(admin, TargetType.TASK, task).isEmpty());
        assertEquals(taskName, tasks.detail(admin.id(), task).name());
        assertTrue(tasks.detail(admin.id(), task).tags().isEmpty());
    }
    @Test void manualOrderPersistsForTasksAndJournalsWithoutChangingTheirBusinessState() throws Exception {
        var founder = users.create(Role.FOUNDER);
        var employee = users.create(Role.EMPLOYEE);
        var admin = users.create(Role.ADMIN);
        long journal = journal(employee);
        long task = tasks.create(admin.id(), users.inDepartment(admin.id(), TaskFixture.createRequest(
                "reorder-" + UUID.randomUUID(), TaskFixture.at(1), TaskFixture.at(5),
                List.of()))).task().id();
        var first = tags.create(founder, new TagWrite("A-" + UUID.randomUUID(), "#FFFFFF"));
        var second = tags.create(founder, new TagWrite("B-" + UUID.randomUUID(), "#123456"));
        for (var tag : List.of(first, second)) {
            tags.mark(employee, TargetType.JOURNAL, journal, tag.tagId(), true);
            tags.mark(admin, TargetType.TASK, task, tag.tagId(), true);
        }
        var before = jdbc.queryForMap("select status,notification_revision from task where id=?", task);
        var order = List.of(second.tagId(), first.tagId());
        code(403, () -> tags.reorder(employee, TargetType.TASK, task, order));
        http.perform(put("/api/targets/TASK/{id}/tags/order", task)
                        .header("Authorization", users.authorization(admin))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"tagIds\":[" + second.tagId() + "," + first.tagId() + "]}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data[0].tagId").value(second.tagId()));
        assertEquals(List.of(second, first), tasks.detail(admin.id(), task).tags());
        assertEquals(before, jdbc.queryForMap("select status,notification_revision from task where id=?", task));
        assertEquals(List.of(second, first), tags.reorder(employee, TargetType.JOURNAL, journal, order));
        assertEquals(List.of(second, first), tags.selected(employee, TargetType.JOURNAL, journal));
        assertEquals("原文不变",
                jdbc.queryForObject("select content from journal where id=?", String.class, journal));

        tags.mark(employee, TargetType.JOURNAL, journal, first.tagId(), false);
        code(409, () -> tags.reorder(employee, TargetType.JOURNAL, journal, order));
        assertEquals(List.of(second), tags.selected(employee, TargetType.JOURNAL, journal));
    }

    @Test void concurrentSelectionsHaveOneStableServerOrder() throws Exception {
        var founder = users.create(Role.FOUNDER); var owner = users.create(Role.EMPLOYEE);
        long id = journal(owner);
        var a = tag(founder, "并发A"); var b = tag(founder, "并发B");
        ExecutorService pool = Executors.newFixedThreadPool(2);
        try {
            var first = pool.submit(() -> tags.mark(owner, TargetType.JOURNAL, id, a.tagId(), true));
            var second = pool.submit(() -> tags.mark(owner, TargetType.JOURNAL, id, b.tagId(), true));
            first.get(15, TimeUnit.SECONDS); second.get(15, TimeUnit.SECONDS);
            var selected = tags.selected(owner, TargetType.JOURNAL, id);
            assertEquals(2, selected.size());
            assertEquals(Set.of(a.tagId(),b.tagId()), new HashSet<>(selected.stream().map(TagView::tagId).toList()));
            assertEquals(selected, tags.selected(owner, TargetType.JOURNAL, id));
            assertEquals(2, jdbc.queryForObject("select count(distinct selection_order) from tag_target where target_type='JOURNAL' and target_id=?", Integer.class, id));
        } finally { pool.shutdownNow(); }
    }
    @Test void tagProjectionQueriesOnceForTheEntireAuthorizedPage() {
        var owner = users.create(Role.ADMIN); var founder = users.create(Role.FOUNDER);
        var label = tag(founder, "批量投影");
        String keyword = "batch-" + UUID.randomUUID();
        List<Long> ids = new ArrayList<>();
        for (int i=0;i<3;i++) {
            long id = tasks.create(owner.id(), users.inDepartment(owner.id(), TaskFixture.createRequest(keyword + i,"正文",
                    LocalDateTime.of(2026,10,1,0,0),LocalDateTime.of(2026,11,1,0,0),List.of()))).task().id();
            tags.mark(owner,TargetType.TASK,id,label.tagId(),true); ids.add(id);
        }
        org.mockito.Mockito.clearInvocations(tagTargetRepository);
        var page = tasks.list(owner.id(),null,keyword,null,null,0,20);
        assertEquals(3,page.items().size());
        assertTrue(page.items().stream().allMatch(row -> row.tags().equals(List.of(label))));
        org.mockito.Mockito.verify(tagTargetRepository,org.mockito.Mockito.times(1)).forTargets(
                org.mockito.ArgumentMatchers.eq(TargetType.TASK),
                org.mockito.ArgumentMatchers.argThat(actual -> actual.size()==3 && actual.containsAll(ids)));
    }
    @Test void subordinateJournalTagsAreBatchedAndFailuresRemainVisible() {
        var reader = users.create(Role.ADMIN); var founder = users.create(Role.FOUNDER);
        var label = tag(founder, "下级批量");
        String keyword = "sub-batch-" + UUID.randomUUID();
        List<Long> ids = new ArrayList<>();
        List<Long> authorIds = new ArrayList<>();
        try {
            for (int i = 0; i < 3; i++) {
                var owner = users.create(Role.EMPLOYEE);
                authorIds.add(owner.id());
                jdbc.update("update app_user set username=?, real_name=? where user_id=?",
                        "batch" + owner.id(), keyword + i, owner.id());
                long id = journal(owner); ids.add(id);
                if (i != 2) tags.mark(owner, TargetType.JOURNAL, id, label.tagId(), true);
            }
            org.mockito.Mockito.clearInvocations(tagTargetRepository);
            var page = journals.subordinates(reader, dates.today(), dates.today(), keyword, 0, 20);
            assertEquals(3, page.items().size());
            assertEquals(2, page.items().stream().filter(row -> row.tags().equals(List.of(label))).count());
            assertEquals(1, page.items().stream().filter(row -> row.tags().isEmpty()).count());
            org.mockito.Mockito.verify(tagTargetRepository, org.mockito.Mockito.times(1)).forTargets(
                    org.mockito.ArgumentMatchers.eq(TargetType.JOURNAL),
                    org.mockito.ArgumentMatchers.argThat(actual -> actual.size() == 3 && actual.containsAll(ids)));
            org.mockito.Mockito.clearInvocations(tagTargetRepository);
            assertTrue(journals.subordinates(reader, dates.today(), dates.today(), keyword, 10, 20).items().isEmpty());
            org.mockito.Mockito.verifyNoInteractions(tagTargetRepository);
            org.mockito.Mockito.doThrow(new org.springframework.dao.DataAccessResourceFailureException("batch unavailable"))
                    .when(tagTargetRepository).forTargets(org.mockito.ArgumentMatchers.eq(TargetType.JOURNAL),
                            org.mockito.ArgumentMatchers.anyList());
            assertThrows(org.springframework.dao.DataAccessResourceFailureException.class,
                    () -> journals.subordinates(reader, dates.today(), dates.today(), keyword, 0, 20));
        } finally {
            for (long id : authorIds) jdbc.update("delete from app_user where user_id=?", id);
        }
    }
    @Test void deletingTagSerializesWithWaitingAttach() throws Exception {
        var founder = users.create(Role.FOUNDER); var owner = users.create(Role.EMPLOYEE);
        long id = journal(owner); var label = tag(founder,"删除竞态");
        ExecutorService pool = Executors.newSingleThreadExecutor();
        CountDownLatch started = new CountDownLatch(1);
        List<Future<?>> pending = new ArrayList<>();
        try {
            new TransactionTemplate(manager).executeWithoutResult(tx -> {
                jdbc.queryForList("select tag_id from tag where tag_id=? for update",label.tagId());
                pending.add(pool.submit(() -> { started.countDown(); code(404,
                        () -> tags.mark(owner,TargetType.JOURNAL,id,label.tagId(),true)); }));
                try { assertTrue(started.await(5,TimeUnit.SECONDS));
                    assertThrows(TimeoutException.class,() -> pending.get(0).get(150,TimeUnit.MILLISECONDS));
                } catch (InterruptedException e) { throw new AssertionError(e); }
                tags.delete(founder,label.tagId());
            });
            pending.get(0).get(15,TimeUnit.SECONDS);
            assertTrue(tags.selected(owner,TargetType.JOURNAL,id).isEmpty());
            assertEquals(0,jdbc.queryForObject("select count(*) from tag_target where target_type='JOURNAL' and target_id=? and disabled=false",Integer.class,id));
        } finally { pool.shutdownNow(); }
    }
    @Test void targetDeletionSerializesWithWaitingAttach() throws Exception {
        var founder = users.create(Role.FOUNDER); var owner = users.create(Role.EMPLOYEE);
        long id = journal(owner); var label = tag(founder,"目标删除竞态");
        ExecutorService pool = Executors.newSingleThreadExecutor();
        CountDownLatch started = new CountDownLatch(1);
        List<Future<?>> pending = new ArrayList<>();
        try {
            new TransactionTemplate(manager).executeWithoutResult(tx -> {
                jdbc.queryForList("select id from journal where id=? for update",id);
                pending.add(pool.submit(() -> { started.countDown(); code(404,
                        () -> tags.mark(owner,TargetType.JOURNAL,id,label.tagId(),true)); }));
                try { assertTrue(started.await(5,TimeUnit.SECONDS));
                    assertThrows(TimeoutException.class,() -> pending.get(0).get(150,TimeUnit.MILLISECONDS));
                } catch (InterruptedException e) { throw new AssertionError(e); }
                jdbc.update("update journal set disabled=true where id=?",id);
            });
            pending.get(0).get(15,TimeUnit.SECONDS);
            assertEquals(0,jdbc.queryForObject("select count(*) from tag_target where target_type='JOURNAL' and target_id=? and disabled=false",Integer.class,id));
        } finally { pool.shutdownNow(); }
    }
    @Test void establishedRepeatableReadSnapshotDoesNotResurrectDeletedCommentTarget() throws Exception {
        var owner = users.create(Role.EMPLOYEE); long id = journal(owner);
        ExecutorService pool = Executors.newSingleThreadExecutor();
        CountDownLatch snapshot = new CountDownLatch(1), deleted = new CountDownLatch(1);
        try {
            Future<?> reader = pool.submit(() -> new TransactionTemplate(manager).executeWithoutResult(tx -> {
                assertEquals("REPEATABLE-READ",jdbc.queryForObject("select @@transaction_isolation",String.class));
                jdbc.queryForObject("select count(*) from journal where id=?",Integer.class,id);
                snapshot.countDown();
                try { assertTrue(deleted.await(5,TimeUnit.SECONDS)); }
                catch (InterruptedException e) { throw new AssertionError(e); }
                code(404,() -> comments.create(owner,new CommentWrite(TargetType.JOURNAL,id,"拒绝旧快照")));
                tx.setRollbackOnly();
            }));
            assertTrue(snapshot.await(5,TimeUnit.SECONDS));
            jdbc.update("update journal set disabled=true where id=?",id); deleted.countDown();
            reader.get(15,TimeUnit.SECONDS);
            assertEquals(0,jdbc.queryForObject("select count(*) from comment where target_type='JOURNAL' and target_id=?",Integer.class,id));
        } finally { deleted.countDown(); pool.shutdownNow(); }
    }
    @Test void deletedTargetRejectsWaitingCommentAfterCurrentRead() throws Exception {
        var owner = users.create(Role.EMPLOYEE); long id = journal(owner);
        ExecutorService pool = Executors.newSingleThreadExecutor();
        CompletableFuture<Future<?>> waiting = new CompletableFuture<>();
        try {
            new TransactionTemplate(manager).executeWithoutResult(tx -> {
                jdbc.queryForList("select id from journal where id=? for update", id);
                waiting.complete(pool.submit(() -> code(404,
                        () -> comments.create(owner, new CommentWrite(TargetType.JOURNAL, id, "不保存")))));
                jdbc.update("update journal set disabled=true where id=?", id);
            });
            waiting.get().get(15, TimeUnit.SECONDS);
            assertEquals(0, jdbc.queryForObject("select count(*) from comment where target_type='JOURNAL' and target_id=?", Integer.class, id));
        } finally { pool.shutdownNow(); }
    }

    @Test void tagNameLengthAcceptsFiveRepresentativeValues() {
        var founder = users.create(Role.FOUNDER);
        String namePrefix = UUID.randomUUID().toString();
        code(400, () -> tags.create(founder, new TagWrite(" ", "#000000")));
        String shortPrefix = "边";
        for (int length : new int[]{1, 2, 500000, 999999, 1000000}) {
            String prefix = length < namePrefix.length() ? shortPrefix : namePrefix;
            String name = prefix + "a".repeat(length - prefix.length());
            TagView created = tags.create(founder, new TagWrite(name, "#000000"));
            try {
                assertEquals(name, created.content());
                assertEquals(length, jdbc.queryForObject(
                        "select char_length(content) from tag where tag_id=?", Integer.class, created.tagId()));
            } finally {
                tags.delete(founder, created.tagId());
            }
        }
    }
}
