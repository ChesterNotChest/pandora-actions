package com.pandora.server.tests.TaskTest;
import com.pandora.server.tests.shared.ModuleTestConfiguration;
import com.pandora.server.tests.shared.TestDatabaseFixtures;



import com.pandora.server.requests.TagView;
import com.pandora.server.requests.TagWrite;
import com.pandora.server.requests.TaskDetailResponse;
import com.pandora.server.schema.Role;
import com.pandora.server.services.shared.ApiException;
import com.pandora.server.services.shared.ErrorCode;
import com.pandora.server.services.TagService;
import com.pandora.server.services.TaskService;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.annotation.Import;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;

import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 任务创建初始标签的真实事务、JPQL 与行锁验证。
 *
 * <p>与 {@link TaskInitialTagTest} 的内存替身分工：本类只在本机/CI 提供隔离 MySQL
 * 时运行，证明任务、关联人与有序标记关系确实同事务提交并在失败时整体回滚。
 */
@SpringBootTest
@ActiveProfiles("test")
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
@Import(ModuleTestConfiguration.class)
public class TaskInitialTagMysqlTest {

    @Autowired TaskService tasks;
    @Autowired TagService tags;
    @Autowired ModuleTestConfiguration.TestUsers users;
    @Autowired JdbcTemplate jdbc;

    private final String prefix = "fix-task-tags-" + UUID.randomUUID() + "-";

    @AfterEach
    void cleanup() {
        TestDatabaseFixtures.requireIsolatedDatabase(jdbc);
        jdbc.update("delete from tag_target where target_type='TASK' and target_id in "
                + "(select id from task where name like ?)", prefix + "%");
        jdbc.update("delete from task where name like ?", prefix + "%");
    }

    private TagView tag(String name) {
        return tags.create(users.create(Role.FOUNDER),
                new TagWrite(name + "-" + UUID.randomUUID(), "#123456"));
    }

    @Test
    void createWithInitialTagsIsAtomicAndOrdered() {
        var employee = users.create(Role.EMPLOYEE);
        var a = tag("初始A");
        var b = tag("初始B");

        TaskDetailResponse created = tasks.create(employee.id(),
                TaskFixture.createRequestWithInitialTags(prefix + "成功",
                        List.of(b.tagId(), a.tagId(), b.tagId()))).task();

        assertEquals(List.of(b, a), created.tags());
        List<Map<String, Object>> relations = jdbc.queryForList(
                "select tag_id,selection_order from tag_target where target_type='TASK' "
                        + "and target_id=? and disabled=false order by selection_order", created.id());
        assertEquals(2, relations.size());
        assertEquals(b.tagId(), ((Number) relations.get(0).get("tag_id")).longValue());
        assertEquals(1L, ((Number) relations.get(0).get("selection_order")).longValue());
        assertEquals(a.tagId(), ((Number) relations.get(1).get("tag_id")).longValue());
        assertEquals(2L, ((Number) relations.get(1).get("selection_order")).longValue());
        assertEquals(1L, jdbc.queryForObject(
                "select count(*) from task where name=?", Long.class, prefix + "成功"));
    }

    @Test
    void invalidOrDisabledInitialTagRollsBackTask() {
        var employee = users.create(Role.EMPLOYEE);
        var disabled = tag("停用标签");
        tags.delete(users.create(Role.FOUNDER), disabled.tagId());

        ApiException unknown = assertThrows(ApiException.class, () -> tasks.create(
                employee.id(), TaskFixture.createRequestWithInitialTags(prefix + "未知",
                        List.of(Long.MAX_VALUE))));
        assertEquals(ErrorCode.VALIDATION_FAILED, unknown.getCode());
        assertTrue(unknown.getFields().containsKey("initialTagIds"));
        assertEquals(0L, jdbc.queryForObject(
                "select count(*) from task where name=?", Long.class, prefix + "未知"));

        ApiException inactive = assertThrows(ApiException.class, () -> tasks.create(
                employee.id(), TaskFixture.createRequestWithInitialTags(prefix + "停用",
                        List.of(disabled.tagId()))));
        assertEquals(ErrorCode.VALIDATION_FAILED, inactive.getCode());
        assertTrue(inactive.getFields().containsKey("initialTagIds"));
        assertEquals(0L, jdbc.queryForObject(
                "select count(*) from task where name=?", Long.class, prefix + "停用"));
        assertEquals(0L, jdbc.queryForObject(
                "select count(*) from tag_target where tag_id=?", Long.class, disabled.tagId()));
    }

    @Test
    void omittedInitialTagsCreatesTaskWithoutRelations() {
        var employee = users.create(Role.EMPLOYEE);
        TaskDetailResponse created = tasks.create(employee.id(),
                users.inDepartment(employee.id(), TaskFixture.createRequest(prefix + "无标签",
                        TaskFixture.at(1), TaskFixture.at(2)))).task();

        assertTrue(created.tags().isEmpty());
        assertEquals(0L, jdbc.queryForObject(
                "select count(*) from tag_target where target_type='TASK' and target_id=?",
                Long.class, created.id()));
    }
}
