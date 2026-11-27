package com.pandora.server.tests.TaskTest;
import com.pandora.server.tests.TaskHistoryTest.TaskHistoryMysqlTest;
import com.pandora.server.tests.shared.ModuleTestConfiguration;
import com.pandora.server.tests.shared.TestDatabaseFixtures;



import com.pandora.server.services.JournalWriteService;

import com.pandora.server.requests.TagView;
import com.pandora.server.requests.TagWrite;
import com.pandora.server.requests.TaskReviewRequest;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.TargetType;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.services.AdminAuditLogModule.AuditSnapshotCodec;
import com.pandora.server.services.shared.BusinessDate;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.services.JournalModule.JournalWriter;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import com.pandora.server.services.TagService;
import com.pandora.server.services.TaskService;
import com.pandora.server.tests.TaskTest.FocusedTaskMysqlApplication;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.jdbc.test.autoconfigure.AutoConfigureTestDatabase;
import org.springframework.context.annotation.Import;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDateTime;
import java.util.Collections;
import java.util.HashSet;
import java.util.List;
import java.util.Set;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;

/**
 * 编辑之后是否回到待审核，必须以真实事务与 JPQL 验证：内存替身不看持久化上下文，
 * 也无法证明「条件更新 + 同事务回滚」。
 *
 * <p>覆盖三条编辑路径：内容、关联人、标签。三者在本轮统一到同一份判定，
 * 任何一条漏掉都会留下绕过审核的旁路；内容编辑另验审计详情记录的是重审后的
 * 真实状态，而不是持久化上下文里尚未刷新的旧状态。
 */
@SpringBootTest(classes = FocusedTaskMysqlApplication.class, webEnvironment = SpringBootTest.WebEnvironment.NONE, properties = {
        "spring.config.import=",
        "spring.flyway.enabled=false",
        "spring.jpa.hibernate.ddl-auto=none",
        "spring.datasource.hikari.maximum-pool-size=4"
})
@AutoConfigureTestDatabase(replace = AutoConfigureTestDatabase.Replace.NONE)
@ActiveProfiles("test")
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
@Import({ModuleTestConfiguration.class, TaskHistoryMysqlTest.Beans.class})
@Transactional(propagation = Propagation.NOT_SUPPORTED)
public class TaskEditReviewMysqlTest {

    private static final String PREFIX = "编辑重审-" + UUID.randomUUID() + "-";

    @Autowired TaskService tasks;
    @Autowired TagService tags;
    @Autowired JournalWriteService journals;
    @Autowired BusinessDate dates;
    @Autowired ModuleTestConfiguration.TestUsers users;
    @Autowired JdbcTemplate jdbc;

    /** 以任务/标签/日志标识而不是名称清理：内容编辑会改名，按前缀删会漏掉这些行。 */
    private final Set<Long> taskIds = new HashSet<>();
    private final Set<Long> tagIds = new HashSet<>();
    private final Set<Long> journalIds = new HashSet<>();
    private final Set<Long> userIds = new HashSet<>();

    private static LocalDateTime at(int hour) {
        return LocalDateTime.of(2026, 10, 5, hour, 0);
    }

    @BeforeEach
    void schemaFixture() {
        jdbc.update("insert ignore into department(dept_id,dept_name,leader_id,status) "
                + "values (9100,'编辑重审部',null,'ENABLED')");
    }

    @AfterEach
    void cleanup() {
        TestDatabaseFixtures.requireIsolatedDatabase(jdbc);
        if (!taskIds.isEmpty()) {
            Object[] ids = taskIds.toArray();
            String in = placeholders(ids.length);
            jdbc.update("delete from tag_target where target_type = 'TASK' and target_id in (" + in + ")", ids);
            jdbc.update("delete from task_user where task_id in (" + in + ")", ids);
            jdbc.update("delete from business_audit_log where target_type = 'TASK' and target_id in ("
                    + in + ")", ids);
            jdbc.update("delete from task where id in (" + in + ")", ids);
        }
        if (!journalIds.isEmpty()) {
            Object[] ids = journalIds.toArray();
            String in = placeholders(ids.length);
            jdbc.update("delete from tag_target where target_type = 'JOURNAL' and target_id in ("
                    + in + ")", ids);
            jdbc.update("delete from business_audit_log where target_type = 'JOURNAL' and target_id in ("
                    + in + ")", ids);
            jdbc.update("delete from journal where id in (" + in + ")", ids);
        }
        if (!tagIds.isEmpty()) {
            Object[] ids = tagIds.toArray();
            String in = placeholders(ids.length);
            jdbc.update("delete from tag_target where tag_id in (" + in + ")", ids);
            jdbc.update("delete from business_audit_log where target_type = 'TAG' and target_id in ("
                    + in + ")", ids);
            jdbc.update("delete from tag where tag_id in (" + in + ")", ids);
        }
        if (!userIds.isEmpty()) {
            Object[] ids = userIds.toArray();
            String in = placeholders(ids.length);
            jdbc.update("delete from task_user where user_id in (" + in + ")", ids);
            jdbc.update("delete from business_audit_log where actor_user_id in (" + in + ")", ids);
            jdbc.update("delete from app_user where user_id in (" + in + ")", ids);
        }
        taskIds.clear();
        tagIds.clear();
        journalIds.clear();
        userIds.clear();
    }

    private static String placeholders(int count) {
        return String.join(",", Collections.nCopies(count, "?"));
    }

    /** 内存职位事实与审计快照都会读到这里登记过的用户。 */
    private UserFact fixtureUser(Role role) {
        UserFact user = users.create(role);
        userIds.add(user.id());
        String position = switch (role) {
            case ADMIN -> "管理员";
            case FOUNDER -> "创始人";
            case DEPARTMENT_HEAD -> "部门老总";
            case TEAM_LEAD -> "团队长";
            case EMPLOYEE -> "员工";
        };
        TestDatabaseFixtures.upsertUser(jdbc, user.id(), "edit_review_" + UUID.randomUUID(),
                "编辑重审人员", position);
        if (role == Role.DEPARTMENT_HEAD) {
            jdbc.update("update app_user set department_id=9100, team_id=null where user_id=?",
                    user.id());
            jdbc.update("update department set leader_id=? where dept_id=9100", user.id());
        } else if (role == Role.EMPLOYEE || role == Role.TEAM_LEAD) {
            jdbc.update("update app_user set department_id=9100, team_id=null where user_id=?",
                    user.id());
        }
        return user;
    }

    /** 员工创建任务并被上级接受，得到一个进行中的任务。 */
    private long approvedTaskOf(long creatorId, long reviewerId) {
        long id = tasks.create(creatorId, users.inDepartment(creatorId, TaskFixture.createRequest(
                PREFIX + UUID.randomUUID(), at(8), at(10), null, 9100))).task().id();
        taskIds.add(id);
        tasks.review(reviewerId, id, TaskReviewRequest.ReviewDecision.ACCEPT);
        return id;
    }

    /** 关联人需要真实 {@code app_user} 行：{@code task_user.user_id} 有外键。 */
    private long realEmployee() {
        long id = 8_200_000_000L + Math.floorMod(UUID.randomUUID().hashCode(), 1_000_000);
        userIds.add(id);
        TestDatabaseFixtures.upsertUser(jdbc, id, "edit_review_" + UUID.randomUUID(),
                "编辑重审员工", "员工");
        jdbc.update("update app_user set department_id=9100, team_id=null where user_id=?", id);
        users.role(id, Role.EMPLOYEE);
        return id;
    }

    @Test
    @DisplayName("真实 MySQL：员工编辑任务内容后回到待审核")
    void editingContentReopensReview() {
        var employee = fixtureUser(Role.EMPLOYEE);
        var head = fixtureUser(Role.DEPARTMENT_HEAD);
        long id = approvedTaskOf(employee.id(), head.id());

        var after = tasks.edit(employee.id(), id,
                TaskFixture.editRequest("改了名称", at(9), at(11)));

        assertEquals(TaskStatus.PENDING_REVIEW, after.task().status(),
                "关键内容变更后应由服务端重新判定并回到待审核");
    }

    @Test
    @DisplayName("真实 MySQL：内容编辑的审计详情记录重审后的真实状态")
    void contentEditAuditUsesReopenedStatus() {
        var employee = fixtureUser(Role.EMPLOYEE);
        var head = fixtureUser(Role.DEPARTMENT_HEAD);
        long id = approvedTaskOf(employee.id(), head.id());

        var after = tasks.edit(employee.id(), id,
                TaskFixture.editRequest(PREFIX + "审计改名-" + UUID.randomUUID(), at(9), at(11)));

        assertEquals(TaskStatus.PENDING_REVIEW, after.task().status());
        String afterJson = jdbc.queryForObject(
                "select after_json from business_audit_log where action_code = 'TASK_UPDATE' "
                        + "and target_id = ? order by id desc limit 1", String.class, id);
        Object status = AuditSnapshotCodec.decode(afterJson).get("status");
        assertNotNull(status, "审计操作后快照必须包含状态");
        assertEquals("PENDING_REVIEW", status,
                "审计快照必须读取条件更新后的真实状态，而不是编辑前的进行中");
    }

    @Test
    @DisplayName("真实 MySQL：关联人集合变化后回到待审核，原样重放不改变状态")
    void editingAssigneesReopensReview() {
        var employee = fixtureUser(Role.EMPLOYEE);
        var head = fixtureUser(Role.DEPARTMENT_HEAD);
        long teammate = realEmployee();
        long id = approvedTaskOf(employee.id(), head.id());
        var before = tasks.detail(employee.id(), id);

        var changed = tasks.replaceAssignees(employee.id(), id, List.of(teammate));
        assertEquals(TaskStatus.PENDING_REVIEW, changed.status(),
                "关联人也是编辑，需要审核的创建者要重新审核");
        assertEquals(before.name(), changed.name(), "关联人端点不写任务名称");
        assertEquals(before.detail(), changed.detail(), "关联人端点不写任务详情");
        assertEquals(before.startTime(), changed.startTime(), "关联人端点不写开始时间");
        assertEquals(before.endTime(), changed.endTime(), "关联人端点不写截止时间");

        // 重新接受后原样重放同一集合：没有实际变化，不应再次送回待审核。
        tasks.review(head.id(), id, TaskReviewRequest.ReviewDecision.ACCEPT);
        var replay = tasks.replaceAssignees(employee.id(), id, List.of(teammate));
        assertEquals(TaskStatus.IN_PROGRESS, replay.status(),
                "没有改变集合的写入不是编辑");
    }

    @Test
    @DisplayName("真实 MySQL：任务标签增删触发重审，重复增删不改变状态")
    void editingTagsReopensReview() {
        var employee = fixtureUser(Role.EMPLOYEE);
        var head = fixtureUser(Role.DEPARTMENT_HEAD);
        var founder = fixtureUser(Role.FOUNDER);
        long id = approvedTaskOf(employee.id(), head.id());
        TagView tag = tags.create(new UserFact(founder.id(), Role.FOUNDER),
                new TagWrite(PREFIX + "标签-" + UUID.randomUUID(), "#123456"));
        tagIds.add(tag.tagId());
        UserFact actor = new UserFact(employee.id(), Role.EMPLOYEE);
        var before = tasks.detail(employee.id(), id);

        tags.mark(actor, TargetType.TASK, id, tag.tagId(), true);
        assertEquals(TaskStatus.PENDING_REVIEW, tasks.detail(employee.id(), id).status(),
                "标签也属于任务编辑，必须重新审核");
        assertEquals(List.of(tag), tags.selected(actor, TargetType.TASK, id),
                "标签关系必须实际写入");
        assertEquals(before.name(), tasks.detail(employee.id(), id).name());
        assertEquals(before.detail(), tasks.detail(employee.id(), id).detail());
        assertEquals(before.startTime(), tasks.detail(employee.id(), id).startTime());
        assertEquals(before.endTime(), tasks.detail(employee.id(), id).endTime());

        // 重新接受后重复添加已存在的标签：集合没有变化，不应再次送回待审核。
        tasks.review(head.id(), id, TaskReviewRequest.ReviewDecision.ACCEPT);
        tags.mark(actor, TargetType.TASK, id, tag.tagId(), true);
        assertEquals(TaskStatus.IN_PROGRESS, tasks.detail(employee.id(), id).status(),
                "重复添加已存在的标签不是编辑");
        assertEquals(List.of(tag), tags.selected(actor, TargetType.TASK, id),
                "重复添加不改变已有标签关系");

        // 实际移除任务标签仍是编辑：必须重新判定。
        tags.mark(actor, TargetType.TASK, id, tag.tagId(), false);
        assertEquals(TaskStatus.PENDING_REVIEW, tasks.detail(employee.id(), id).status(),
                "实际移除任务标签必须重新审核");
        assertTrue(tags.selected(actor, TargetType.TASK, id).isEmpty(),
                "实际移除后标签关系必须消失");

        // 再次接受后重复移除已不存在的标签：集合没有变化，不应再次重审。
        tasks.review(head.id(), id, TaskReviewRequest.ReviewDecision.ACCEPT);
        tags.mark(actor, TargetType.TASK, id, tag.tagId(), false);
        assertEquals(TaskStatus.IN_PROGRESS, tasks.detail(employee.id(), id).status(),
                "重复移除已不存在的标签不是编辑");
        assertTrue(tags.selected(actor, TargetType.TASK, id).isEmpty(),
                "重复移除不改变空集合");
    }

    @Test
    @DisplayName("真实 MySQL：日志标签增删不触发任务重审")
    void editingJournalTagsDoesNotReopenTaskReview() {
        var employee = fixtureUser(Role.EMPLOYEE);
        var head = fixtureUser(Role.DEPARTMENT_HEAD);
        var founder = fixtureUser(Role.FOUNDER);
        long taskId = approvedTaskOf(employee.id(), head.id());
        TagView tag = tags.create(new UserFact(founder.id(), Role.FOUNDER),
                new TagWrite(PREFIX + "日志标签-" + UUID.randomUUID(), "#654321"));
        tagIds.add(tag.tagId());
        UserFact actor = new UserFact(employee.id(), Role.EMPLOYEE);
        long journalId = journals.save(actor, employee.id(), dates.today(),
                "日志标签隔离-" + UUID.randomUUID()).id();
        journalIds.add(journalId);

        tags.mark(actor, TargetType.JOURNAL, journalId, tag.tagId(), true);
        assertEquals(List.of(tag), tags.selected(actor, TargetType.JOURNAL, journalId));
        assertEquals(TaskStatus.IN_PROGRESS, tasks.detail(employee.id(), taskId).status(),
                "日志标签不是任务编辑，不得改变任务状态");

        tags.mark(actor, TargetType.JOURNAL, journalId, tag.tagId(), false);
        assertTrue(tags.selected(actor, TargetType.JOURNAL, journalId).isEmpty());
        assertEquals(TaskStatus.IN_PROGRESS, tasks.detail(employee.id(), taskId).status(),
                "移除日志标签同样不得触发任务重审");
    }

    @Test
    @DisplayName("真实 MySQL：待关闭任务拒绝标签增删且关系不变")
    void toBeClosedTagWriteRejected() {
        var employee = fixtureUser(Role.EMPLOYEE);
        var head = fixtureUser(Role.DEPARTMENT_HEAD);
        var founder = fixtureUser(Role.FOUNDER);
        long id = approvedTaskOf(employee.id(), head.id());
        TagView tag = tags.create(new UserFact(founder.id(), Role.FOUNDER),
                new TagWrite(PREFIX + "待关闭标签-" + UUID.randomUUID(), "#123456"));
        tagIds.add(tag.tagId());
        UserFact actor = new UserFact(employee.id(), Role.EMPLOYEE);

        assertEquals(TaskStatus.TO_BE_CLOSED, tasks.terminate(employee.id(), id).status());

        BusinessException add = assertThrows(BusinessException.class,
                () -> tags.mark(actor, TargetType.TASK, id, tag.tagId(), true));
        assertEquals(409, add.status());
        assertTrue(tags.selected(actor, TargetType.TASK, id).isEmpty());
        assertEquals(TaskStatus.TO_BE_CLOSED, tasks.detail(employee.id(), id).status());

        BusinessException remove = assertThrows(BusinessException.class,
                () -> tags.mark(actor, TargetType.TASK, id, tag.tagId(), false));
        assertEquals(409, remove.status());
        assertTrue(tags.selected(actor, TargetType.TASK, id).isEmpty());
        assertEquals(TaskStatus.TO_BE_CLOSED, tasks.detail(employee.id(), id).status());
    }

    @Test
    @DisplayName("真实 MySQL：无需审核创建者的标签编辑保持进行中")
    void tagEditOnNoReviewCreatorStaysInProgress() {
        var founder = fixtureUser(Role.FOUNDER);
        long id = tasks.create(founder.id(), users.inDepartment(founder.id(), TaskFixture.createRequest(
                PREFIX + "免审标签-" + UUID.randomUUID(), at(8), at(10), null, 9100))).task().id();
        taskIds.add(id);
        TagView tag = tags.create(new UserFact(founder.id(), Role.FOUNDER),
                new TagWrite(PREFIX + "免审标签-" + UUID.randomUUID(), "#654321"));
        tagIds.add(tag.tagId());
        UserFact actor = new UserFact(founder.id(), Role.FOUNDER);

        tags.mark(actor, TargetType.TASK, id, tag.tagId(), true);

        assertEquals(TaskStatus.IN_PROGRESS, tasks.detail(founder.id(), id).status());
        assertEquals(List.of(tag), tags.selected(actor, TargetType.TASK, id));
    }
}
