package com.pandora.server.tests;

import com.pandora.server.requests.TagView;
import com.pandora.server.requests.TagWrite;
import com.pandora.server.requests.TaskReviewRequest;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.TargetType;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.services.PermissionEvaluator.UserFact;
import com.pandora.server.services.TagService;
import com.pandora.server.services.TaskService;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.annotation.Import;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;

import java.time.LocalDateTime;
import java.util.List;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;

/**
 * 编辑之后是否回到待审核，必须以真实事务与 JPQL 验证：内存替身不看持久化上下文，
 * 也无法证明「条件更新 + 同事务回滚」。
 *
 * <p>覆盖三条编辑路径：内容、关联人、标签。三者在本轮统一到同一份判定，
 * 任何一条漏掉都会留下绕过审核的旁路。
 */
@SpringBootTest
@ActiveProfiles("test")
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
@Import(ModuleTestConfiguration.class)
class TaskEditReviewMysqlTest {

    private static final String PREFIX = "编辑重审-" + UUID.randomUUID() + "-";

    @Autowired TaskService tasks;
    @Autowired TagService tags;
    @Autowired ModuleTestConfiguration.TestUsers users;
    @Autowired JdbcTemplate jdbc;

    private static LocalDateTime at(int hour) {
        return LocalDateTime.of(2026, 10, 5, hour, 0);
    }

    @AfterEach
    void cleanup() {
        TestDatabaseFixtures.requireIsolatedDatabase(jdbc);
        jdbc.update("delete from tag_target where target_type = 'TASK' and target_id in "
                + "(select id from task where name like ?)", PREFIX + "%");
        jdbc.update("delete from task_user where task_id in "
                + "(select id from task where name like ?)", PREFIX + "%");
        jdbc.update("delete from task where name like ?", PREFIX + "%");
        jdbc.update("delete from tag where content like ?", PREFIX + "%");
        jdbc.update("delete from app_user where username like ?", "edit_review_%");
    }

    /** 员工创建任务并被上级接受，得到一个进行中的任务。 */
    private long approvedTaskOf(long creatorId, long reviewerId) {
        long id = tasks.create(creatorId, TaskFixture.createRequest(
                PREFIX + UUID.randomUUID(), at(8), at(10), List.of())).task().id();
        tasks.review(reviewerId, id, TaskReviewRequest.ReviewDecision.ACCEPT);
        return id;
    }

    /** 关联人需要真实 {@code app_user} 行：{@code task_user.user_id} 有外键。 */
    private long realEmployee() {
        long id = 8_200_000_000L + Math.floorMod(UUID.randomUUID().hashCode(), 1_000_000);
        TestDatabaseFixtures.upsertUser(jdbc, id, "edit_review_" + UUID.randomUUID(),
                "编辑重审员工", "员工");
        users.role(id, Role.EMPLOYEE);
        return id;
    }

    @Test
    @DisplayName("真实 MySQL：员工编辑任务内容后回到待审核")
    void editingContentReopensReview() {
        var employee = users.create(Role.EMPLOYEE);
        var head = users.create(Role.DEPARTMENT_HEAD);
        long id = approvedTaskOf(employee.id(), head.id());

        var after = tasks.edit(employee.id(), id,
                TaskFixture.editRequest("改了名称", at(9), at(11)));

        assertEquals(TaskStatus.PENDING_REVIEW, after.task().status(),
                "关键内容变更后应由服务端重新判定并回到待审核");
    }

    @Test
    @DisplayName("真实 MySQL：关联人集合变化后回到待审核，原样重放不改变状态")
    void editingAssigneesReopensReview() {
        var employee = users.create(Role.EMPLOYEE);
        var head = users.create(Role.DEPARTMENT_HEAD);
        long teammate = realEmployee();
        long id = approvedTaskOf(employee.id(), head.id());

        var changed = tasks.replaceAssignees(employee.id(), id, List.of(teammate));
        assertEquals(TaskStatus.PENDING_REVIEW, changed.status(),
                "关联人也是编辑，需要审核的创建者要重新审核");

        // 重新接受后原样重放同一集合：没有实际变化，不应再次送回待审核。
        tasks.review(head.id(), id, TaskReviewRequest.ReviewDecision.ACCEPT);
        var replay = tasks.replaceAssignees(employee.id(), id, List.of(teammate));
        assertEquals(TaskStatus.IN_PROGRESS, replay.status(),
                "没有改变集合的写入不是编辑");
    }

    @Test
    @DisplayName("真实 MySQL：任务标签变化后回到待审核")
    void editingTagsReopensReview() {
        var employee = users.create(Role.EMPLOYEE);
        var head = users.create(Role.DEPARTMENT_HEAD);
        var founder = users.create(Role.FOUNDER);
        long id = approvedTaskOf(employee.id(), head.id());
        TagView tag = tags.create(new UserFact(founder.id(), Role.FOUNDER),
                new TagWrite(PREFIX + "标签-" + UUID.randomUUID(), "#123456"));

        tags.mark(new UserFact(employee.id(), Role.EMPLOYEE), TargetType.TASK,
                id, tag.tagId(), true);

        assertEquals(TaskStatus.PENDING_REVIEW, tasks.detail(employee.id(), id).status(),
                "标签也属于任务编辑，必须重新审核");
    }
}
