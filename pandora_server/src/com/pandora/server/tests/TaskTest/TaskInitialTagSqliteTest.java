package com.pandora.server.tests.TaskTest;


import com.pandora.server.services.TaskModule.TaskReviewerResolver;

import com.pandora.server.services.TaskModule.TaskActorFacts;

import com.pandora.server.repositories.DepartmentRepository.DepartmentRepository;
import com.pandora.server.repositories.TagRepository.TagRepository;
import com.pandora.server.repositories.TagTargetRepository.TagTargetRepository;
import com.pandora.server.repositories.TaskRepository.TaskRepository;
import com.pandora.server.requests.TagView;
import com.pandora.server.schema.TagTarget;
import com.pandora.server.schema.TargetType;
import com.pandora.server.services.AdminAuditLogModule.AdminAuditRecorder;
import com.pandora.server.services.shared.BusinessTime;
import com.pandora.server.services.RolePermissionModule.OrganizationHierarchy;
import com.pandora.server.services.TagTargetModule.TagProjection;
import com.pandora.server.services.NotificationModule.NotificationOperations;
import com.pandora.server.services.TaskModule.TaskPermission;
import com.pandora.server.services.TaskNotificationService;
import com.pandora.server.services.TaskService;
import com.pandora.server.services.TaskUserService;
import com.pandora.server.services.TaskModule.TaskWriteDepartmentLock;
import jakarta.persistence.EntityManager;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.data.jpa.test.autoconfigure.DataJpaTest;
import org.springframework.boot.jdbc.test.autoconfigure.AutoConfigureTestDatabase;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.context.annotation.Primary;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.jdbc.Sql;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionTemplate;

import java.time.Clock;
import java.time.Instant;
import java.time.ZoneId;
import java.util.ArrayList;
import java.util.Collection;
import java.util.List;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;
import com.pandora.server.schema.Role;
import com.pandora.server.services.TaskModule.TaskOperations;
import com.pandora.server.services.TaskUserModule.TaskUserOperations;
import com.pandora.server.schema.Tag;

/**
 * 任务创建初始标签的真实事务回滚（SQLite 仅提供事务/JPQL 回归，生产仍是 MySQL）。
 *
 * <p>标签关系写入在任务保存之后抛错；本测试关闭测试级事务，让服务调用自己开启事务，
 * 失败后从数据库重新计数，证明任务与标记关系都没有留下。
 */
@DataJpaTest(properties = {
        "spring.config.import=",
        "spring.flyway.enabled=false",
        "spring.jpa.hibernate.ddl-auto=none",
        "spring.jpa.database-platform=org.hibernate.community.dialect.SQLiteDialect",
        "spring.datasource.hikari.maximum-pool-size=2",
        "spring.datasource.hikari.minimum-idle=1",
        "spring.datasource.hikari.pool-name=pandora-task-tags-sqlite-pool"
})
@AutoConfigureTestDatabase(replace = AutoConfigureTestDatabase.Replace.NONE)
@Import(TaskInitialTagSqliteTest.Beans.class)
@Sql(statements = {
        "DROP TABLE IF EXISTS tag_target",
        "DROP TABLE IF EXISTS tag",
        "DROP TABLE IF EXISTS task_user",
        "DROP TABLE IF EXISTS task",
        "DROP TABLE IF EXISTS department",
        "CREATE TABLE department ("
                + "dept_id INTEGER PRIMARY KEY, dept_name VARCHAR(64) NOT NULL, "
                + "leader_id BIGINT, status VARCHAR(16) NOT NULL, "
                + "created_at TIMESTAMP NOT NULL, updated_at TIMESTAMP NOT NULL)",
        "INSERT INTO department(dept_id, dept_name, leader_id, status, created_at, updated_at) "
                + "VALUES (10, 'test', 3, 'ENABLED', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP)",
        "CREATE TABLE task ("
                + "id INTEGER PRIMARY KEY AUTOINCREMENT, "
                + "name VARCHAR(200) NOT NULL, detail TEXT, "
                + "creator_id BIGINT NOT NULL, department_id INTEGER NOT NULL, "
                + "responsible_user_id BIGINT NOT NULL, "
                + "start_time TIMESTAMP NOT NULL, end_time TIMESTAMP NOT NULL, "
                + "completed_time TIMESTAMP, "
                + "status VARCHAR(16) NOT NULL, "
                + "all_day BOOLEAN NOT NULL DEFAULT 0, "
                + "effective_end_time TIMESTAMP NOT NULL, "
                + "notification_revision BIGINT NOT NULL DEFAULT 0, active_request_notification_id BIGINT, "
                + "created_time TIMESTAMP NOT NULL)",
        "CREATE TABLE task_user ("
                + "id INTEGER PRIMARY KEY AUTOINCREMENT, "
                + "task_id BIGINT NOT NULL, user_id BIGINT NOT NULL, "
                + "display_order INTEGER, disabled BOOLEAN NOT NULL DEFAULT 0, "
                + "UNIQUE (task_id, user_id), UNIQUE (user_id, display_order))",
        "CREATE TABLE tag ("
                + "tag_id INTEGER PRIMARY KEY AUTOINCREMENT, "
                + "content TEXT NOT NULL, color_tag_HEX VARCHAR(7) NOT NULL, "
                + "disabled BOOLEAN NOT NULL DEFAULT 0)",
        "CREATE TABLE tag_target ("
                + "id INTEGER PRIMARY KEY AUTOINCREMENT, "
                + "tag_id BIGINT NOT NULL, target_type VARCHAR(16) NOT NULL, "
                + "target_id BIGINT NOT NULL, selection_order BIGINT NOT NULL, "
                + "disabled BOOLEAN NOT NULL DEFAULT 0)"
})
@Transactional(propagation = Propagation.NOT_SUPPORTED)
public class TaskInitialTagSqliteTest {
    @org.springframework.test.context.bean.override.mockito.MockitoBean
    com.pandora.server.services.shared.ConditionalReadRevisions revisions;


    private static final long EMPLOYEE = 5L;
    private static final String DATABASE_URL = "jdbc:sqlite:file:task-initial-tags-"
            + UUID.randomUUID() + "?mode=memory&cache=shared&busy_timeout=10000";

    @DynamicPropertySource
    static void sqliteDatabase(DynamicPropertyRegistry registry) {
        registry.add("spring.datasource.url", () -> DATABASE_URL);
        registry.add("spring.datasource.driver-class-name", () -> "org.sqlite.JDBC");
    }

    @Autowired TaskService service;
    @Autowired TagRepository tags;
    @Autowired JdbcTemplate jdbc;
    @Autowired PlatformTransactionManager transactions;
    @Autowired EntityManager em;

    @Test
    void uniqueTagTargetRepositoryRunsItsQueriesOnSqlite() {
        new TransactionTemplate(transactions).executeWithoutResult(status -> {
            Tag tag = tags.save(new Tag("唯一关系仓储", "#123456"));
            TagTargetRepository targetRepository = new TagTargetRepository(em);
            targetRepository.save(new TagTarget(tag.getId(), TargetType.TASK, 999L, 1));
            em.flush();

            assertEquals(1, targetRepository.lockRelations(TargetType.TASK, 999L).size());
            assertEquals(List.of(TagView.of(tag)),
                    targetRepository.forTargets(TargetType.TASK, List.of(999L)).get(999L));

            targetRepository.disableRelations(tag.getId());
            em.flush();
            assertEquals(0, targetRepository.forTargets(TargetType.TASK, List.of(999L)).size());
        });
    }

    @Test
    void relationWriteFailureRollsBackTaskAndTagTarget() {
        Tag tag = new TransactionTemplate(transactions)
                .execute(status -> tags.save(new Tag("回滚标签", "#123456")));
        long taskBefore = jdbc.queryForObject("select count(*) from task", Long.class);
        long relationBefore = jdbc.queryForObject("select count(*) from tag_target", Long.class);

        assertThrows(IllegalStateException.class, () -> service.create(EMPLOYEE,
                TaskFixture.createRequestWithInitialTags("关系失败任务", List.of(tag.getId()))));

        assertEquals(taskBefore, jdbc.queryForObject("select count(*) from task", Long.class));
        assertEquals(relationBefore,
                jdbc.queryForObject("select count(*) from tag_target", Long.class));
    }

    /** 保存标签后让关系写入必败；不实际写 tag_target。 */
    static final class FailingTagRepository extends TagRepository {
        private final List<Tag> saved = new ArrayList<>();

        FailingTagRepository(EntityManager em) {
            super(em);
        }

        @Override
        public Tag save(Tag tag) {
            Tag stored = super.save(tag);
            saved.add(stored);
            return stored;
        }

        @Override
        public List<Tag> findEnabledByIdsForUpdate(Collection<Long> ids) {
            return saved.stream().filter(tag -> ids.contains(tag.getId())).toList();
        }

        @Override
        public void flush() {
            // 事务回滚由服务调用触发；这里无需额外 flush。
        }
    }

    /** tag_target 的唯一仓储替身：关系写入必败，事务回滚由真实 SQLite 验证。 */
    static final class FailingTagTargetRepository extends TagTargetRepository {
        FailingTagTargetRepository() {
            super(null);
        }

        @Override
        public void save(TagTarget relation) {
            throw new IllegalStateException("测试注入的标签关系写入失败");
        }
    }

    @TestConfiguration(proxyBeanMethods = false)
    static class Beans {
        @Bean AdminAuditRecorder adminAuditRecorder() { return AdminAuditRecorder.NOOP; }
        @Bean com.pandora.server.services.NotificationModule.OrganizationFactCorrection factCorrection() {
            return mock(com.pandora.server.services.NotificationModule.OrganizationFactCorrection.class);
        }
        @Bean com.pandora.server.repositories.shared.PersistenceContextRepository persistenceContext(jakarta.persistence.EntityManager em) {
            return new com.pandora.server.repositories.shared.PersistenceContextRepository(em);
        }
        @Bean com.pandora.server.services.TaskModule.TaskHandoverOperations taskHandoverOperations() {
            return mock(com.pandora.server.services.TaskModule.TaskHandoverOperations.class);
        }

        @Bean
        com.pandora.server.services.UserModule.UserLifecycleLockPort userLifecycleLock() {
            return ignored -> { };
        }

        @Bean
        FakeTaskOrganizationFacts taskOrganizationFacts() {
            return new FakeTaskOrganizationFacts()
                    .person(1L, com.pandora.server.schema.Role.FOUNDER, true, null, null)
                    .person(3L, com.pandora.server.schema.Role.DEPARTMENT_HEAD, true, 10, null)
                    .person(EMPLOYEE, com.pandora.server.schema.Role.EMPLOYEE, true, 10, null)
                    .department(10, 3L, true);
        }

        @Bean
        OrganizationHierarchy organizationHierarchy(FakeTaskOrganizationFacts facts) {
            return new OrganizationHierarchy(facts);
        }

        @Bean
        @Primary
        TagRepository failingTagRepository(EntityManager em) {
            return new FailingTagRepository(em);
        }

        @Bean
        @Primary
        TagTargetRepository failingTagTargetRepository() {
            return new FailingTagTargetRepository();
        }

        @Bean
        TaskWriteDepartmentLock taskWriteDepartmentLock(TaskRepository tasks,
                                                        DepartmentRepository departments) {
            return new TaskWriteDepartmentLock(tasks, departments);
        }

        @Bean
        TaskService taskService(TaskRepository tasks, TagRepository tags,
                                TagTargetRepository tagTargets,
                                TaskWriteDepartmentLock writeLock, FakeTaskOrganizationFacts facts,
                                OrganizationHierarchy hierarchy) {
            TaskPermission permission = mock(TaskPermission.class);
            when(permission.canCreate(EMPLOYEE)).thenReturn(true);
            return new TaskService(new com.pandora.server.services.TaskModule.TaskOperations(
                    tasks,
                    permission,
                    facts,
                    hierarchy,
                    new com.pandora.server.services.TaskModule.TaskReviewerResolver(facts, hierarchy),
                    mock(com.pandora.server.services.TaskUserModule.TaskUserOperations.class),
                    new BusinessTime(
                            Clock.fixed(Instant.parse("2026-10-16T02:00:00Z"), ZoneId.of("+08:00")),
                            ZoneId.of("+08:00")),
                    new TagProjection(tagTargets),
                    tags,
                    tagTargets,
                    AdminAuditRecorder.NOOP,
                    mock(NotificationOperations.class),
                    writeLock));
        }
    }
}
