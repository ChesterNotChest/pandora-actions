package com.pandora.server.tests.TaskUserTest;
import com.pandora.server.tests.TaskTest.FakeTaskOrganizationFacts;
import com.pandora.server.tests.TaskTest.TestTaskWriteLocks;




import com.pandora.server.repositories.TaskUserRepository.TaskUserRepository;

import java.util.Optional;

import com.pandora.server.controller.GlobalExceptionHandler;
import com.pandora.server.controller.TaskPinController;
import com.pandora.server.controller.UserRequestJsonStrictness;
import com.pandora.server.services.UserModule.UserLifecycleLockPort;
import com.pandora.server.repositories.TagRepository.TagRepository;
import com.pandora.server.repositories.TagTargetRepository.TagTargetRepository;
import com.pandora.server.repositories.TaskUserRepository.TaskPinRepository;
import com.pandora.server.repositories.TaskRepository.TaskRepository;
import com.pandora.server.requests.PageResult;
import com.pandora.server.requests.TaskSummaryResponse;
import com.pandora.server.schema.TaskPin;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.services.AdminAuditLogModule.AdminAuditRecorder;
import com.pandora.server.services.shared.BusinessTime;
import com.pandora.server.services.RolePermissionModule.OrganizationHierarchy;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.services.PermissionService;
import com.pandora.server.services.TagTargetModule.TagProjection;
import com.pandora.server.services.NotificationModule.NotificationOperations;
import com.pandora.server.services.TaskModule.TaskPermission;
import com.pandora.server.services.TaskPinService;
import com.pandora.server.services.TaskModule.TaskReviewerResolver;
import com.pandora.server.services.TaskService;
import com.pandora.server.services.TaskUserService;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.data.jpa.test.autoconfigure.DataJpaTest;
import org.springframework.boot.jdbc.test.autoconfigure.AutoConfigureTestDatabase;
import org.springframework.http.MediaType;
import org.springframework.http.converter.json.JacksonJsonHttpMessageConverter;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.jdbc.Sql;
import org.springframework.test.util.ReflectionTestUtils;
import org.springframework.test.web.servlet.setup.MockMvcBuilders;
import tools.jackson.databind.json.JsonMapper;

import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyLong;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.ArgumentMatchers.isNull;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;
import com.pandora.server.services.shared.ApiException;
import com.pandora.server.schema.Role;
import com.pandora.server.services.TaskModule.TaskOperations;
import com.pandora.server.services.TaskUserModule.TaskUserOperations;

/**
 * 个人置顶的真实 SQLite 持久化与排序回归。
 *
 * <p>保留原 isolatedPersistence / authorizationAndValidation / filteredPagination /
 * otherViewsUnchanged 四个集成测试，只按新任务归属列、归档派生和统一四键排序适配。
 */
@DataJpaTest(properties = {
        "spring.config.import=",
        "spring.flyway.enabled=false",
        "spring.jpa.hibernate.ddl-auto=none",
        "spring.jpa.database-platform=org.hibernate.community.dialect.SQLiteDialect",
        "spring.datasource.hikari.maximum-pool-size=2",
        "spring.datasource.hikari.minimum-idle=1",
        "spring.datasource.hikari.pool-name=pandora-task-pins-sqlite-pool"
})
@AutoConfigureTestDatabase(replace = AutoConfigureTestDatabase.Replace.NONE)
@Sql(statements = {
        "DROP TABLE IF EXISTS task_pin",
        "CREATE TABLE task_pin (id INTEGER PRIMARY KEY AUTOINCREMENT,user_id BIGINT NOT NULL,"
                + "task_id BIGINT NOT NULL,disabled BOOLEAN NOT NULL DEFAULT 0,UNIQUE(user_id,task_id))",
        "DROP TABLE IF EXISTS task_user",
        "DROP TABLE IF EXISTS app_user",
        "DROP TABLE IF EXISTS task",
        "DROP TABLE IF EXISTS department",
        "CREATE TABLE app_user (user_id BIGINT PRIMARY KEY, real_name TEXT, username TEXT, "
                + "status TEXT, phone TEXT)",
        "CREATE TABLE department (dept_id INTEGER PRIMARY KEY, dept_name TEXT, leader_id BIGINT, "
                + "status TEXT, created_at TIMESTAMP, updated_at TIMESTAMP)",
        "INSERT INTO department(dept_id,dept_name,status) VALUES (10,'任务部','ENABLED')",
        "INSERT INTO department(dept_id,dept_name,status) VALUES (11,'归档部','DISABLED')",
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
                + "id INTEGER PRIMARY KEY AUTOINCREMENT, task_id BIGINT NOT NULL, "
                + "user_id BIGINT NOT NULL, display_order INTEGER, "
                + "disabled BOOLEAN NOT NULL DEFAULT 0, "
                + "UNIQUE (task_id, user_id), UNIQUE (user_id, display_order))"
})
public class TaskPinTest {
    @org.springframework.test.context.bean.override.mockito.MockitoBean
    com.pandora.server.services.shared.ConditionalReadRevisions revisions;

    private static final String URL = "jdbc:sqlite:file:task-pins-" + UUID.randomUUID()
            + "?mode=memory&cache=shared";

    @DynamicPropertySource
    static void db(DynamicPropertyRegistry registry) {
        registry.add("spring.datasource.url", () -> URL);
        registry.add("spring.datasource.driver-class-name", () -> "org.sqlite.JDBC");
    }

    @Autowired TaskRepository tasks;
    @Autowired TaskPinRepository pins;
    @Autowired JdbcTemplate jdbc;
    final TaskPermission permission = mock(TaskPermission.class);
    final UserLifecycleLockPort users = mock(UserLifecycleLockPort.class);
    final FakeTaskOrganizationFacts orgFacts = new FakeTaskOrganizationFacts()
            .person(1L, com.pandora.server.schema.Role.EMPLOYEE, true, 10, null)
            .person(2L, com.pandora.server.schema.Role.EMPLOYEE, true, 10, null)
            .person(9L, com.pandora.server.schema.Role.EMPLOYEE, true, 10, null)
            .department(10, null, true);
    final OrganizationHierarchy hierarchy = new OrganizationHierarchy(orgFacts);
    final TaskReviewerResolver reviewers = new TaskReviewerResolver(orgFacts, hierarchy);

    private long task(String name, String status, int due, long creator) {
        jdbc.update("INSERT INTO task(name,detail,creator_id,department_id,responsible_user_id,"
                        + "start_time,end_time,effective_end_time,status,all_day,created_time,notification_revision) "
                        + "VALUES (?,?,?,10,?,?,?,?,?,0,?,0)",
                name, "body", creator, creator,
                java.sql.Timestamp.from(at(1)), java.sql.Timestamp.from(at(due)),
                java.sql.Timestamp.from(at(due)), status, java.sql.Timestamp.from(at(1)));
        return jdbc.queryForObject("SELECT MAX(id) FROM task", Long.class);
    }

    private Instant at(int day) {
        return LocalDate.of(2026, 11, day).atStartOfDay(ZoneOffset.UTC).toInstant();
    }

    private TaskPinService writer() {
        return new TaskPinService(pins, tasks, permission, users, TestTaskWriteLocks.with(tasks));
    }

    private TaskService reader() {
        TagRepository tagRepo = mock(TagRepository.class);
        TagTargetRepository tagTargetRepo = mock(TagTargetRepository.class);
        TaskService service = new TaskService(new com.pandora.server.services.TaskModule.TaskOperations(tasks, permission, orgFacts, hierarchy, reviewers,
                mock(com.pandora.server.services.TaskUserModule.TaskUserOperations.class),
                new BusinessTime(Clock.fixed(Instant.parse("2026-11-16T02:00:00Z"), ZoneOffset.UTC),
                        ZoneOffset.UTC),
                new TagProjection(tagTargetRepo), tagRepo, tagTargetRepo, AdminAuditRecorder.NOOP,
                mock(NotificationOperations.class), TestTaskWriteLocks.with(tasks)));
        ReflectionTestUtils.setField(ReflectionTestUtils.getField(service, "operations"), "pins", pins);
        when(permission.viewScope(anyLong())).thenReturn(TaskPermission.TaskViewScope.all(1L));
        when(permission.canViewPersonCalendar(anyLong(), anyLong())).thenReturn(true);
        when(permission.targetAssociationScope(anyLong()))
                .thenReturn(TaskPermission.TargetAssociationScope.department(10));
        return service;
    }

    private PageResult<TaskSummaryResponse> read(TaskService service, long user,
                                                  boolean personal, int page, int size) {
        return service.list(user, List.of(TaskStatus.values()), null, null, null,
                false, null, false, personal, null, null, page, size);
    }

    @Test
    void isolatedPersistence() {
        long id = task("keep", "IN_PROGRESS", 2, 1);
        jdbc.update("INSERT INTO task_user(task_id,user_id,display_order,disabled) VALUES (?,1,3,0)", id);
        when(permission.canView(eq(1L), anyLong(), any(), anyLong())).thenReturn(true);
        var before = jdbc.queryForList("SELECT * FROM task");
        var relation = jdbc.queryForList("SELECT * FROM task_user");
        writer().setPinned(1, id, true);
        writer().setPinned(1, id, true);
        assertEquals(1, jdbc.queryForObject("SELECT COUNT(*) FROM task_pin", Integer.class));
        var service = reader();
        assertTrue(read(service, 1, true, 0, 20).items().get(0).pinned());
        assertFalse(read(service, 2, true, 0, 20).items().get(0).pinned());
        writer().setPinned(1, id, false);
        writer().setPinned(1, id, false);
        assertTrue(pins.findByUserIdAndTaskId(1L, id).orElseThrow().isDisabled());
        assertFalse(read(reader(), 1, true, 0, 20).items().get(0).pinned());
        assertEquals(1, jdbc.queryForObject("SELECT COUNT(*) FROM task_pin", Integer.class));
        assertEquals(before, jdbc.queryForList("SELECT * FROM task"));
        assertEquals(relation, jdbc.queryForList("SELECT * FROM task_user"));
    }

    @Test
    void authorizationAndValidation() throws Exception {
        long id = task("private", "IN_PROGRESS", 2, 1);
        assertThrows(com.pandora.server.services.shared.ApiException.class,
                () -> writer().setPinned(2, id, true));
        jdbc.update("UPDATE task SET department_id=11 WHERE id=?", id);
        assertThrows(com.pandora.server.services.shared.ApiException.class,
                () -> writer().setPinned(1, id, true));
        assertEquals(0, jdbc.queryForObject("SELECT COUNT(*) FROM task_pin", Integer.class));

        var auth = mock(PermissionService.class);
        when(auth.currentActor(isNull())).thenThrow(com.pandora.server.services.shared.ApiException.unauthenticated());
        when(auth.currentActor("valid")).thenReturn(
                new PermissionEvaluator.UserFact(1, com.pandora.server.schema.Role.EMPLOYEE));
        var service = mock(TaskPinService.class);
        var mapper = JsonMapper.builder().findAndAddModules();
        UserRequestJsonStrictness.configure(mapper);
        var mvc = MockMvcBuilders.standaloneSetup(
                        new TaskPinController(service, auth))
                .setControllerAdvice(new GlobalExceptionHandler())
                .setMessageConverters(new JacksonJsonHttpMessageConverter(mapper)).build();
        mvc.perform(put("/api/tasks/1/pin").contentType(MediaType.APPLICATION_JSON)
                        .content("{\"pinned\":true}"))
                .andExpect(status().isUnauthorized());
        for (String body : List.of("{}", "{\"pinned\":null}", "{\"pinned\":true,\"userId\":2}")) {
            mvc.perform(put("/api/tasks/1/pin").header("Authorization", "valid")
                            .contentType(MediaType.APPLICATION_JSON).content(body))
                    .andExpect(status().isBadRequest());
        }
        verifyNoInteractions(service);
    }

    @Test
    void filteredPagination() {
        long first = task("match-one", "IN_PROGRESS", 2, 1);
        long second = task("match-two", "IN_PROGRESS", 3, 1);
        long pinned = task("match-three", "CLOSED", 4, 1);
        long wrong = task("exclude", "CLOSED", 5, 9);
        for (long id : List.of(pinned, wrong)) pins.save(TaskPin.create(1, id));
        var service = reader();
        assertEquals(pinned, read(service, 1, true, 0, 1).items().get(0).id());

        var ids = new ArrayList<Long>();
        for (int page = 0; page < 4; page++) {
            var result = read(service, 1, true, page, 1);
            assertEquals(4, result.total());
            ids.add(result.items().get(0).id());
        }
        assertEquals(List.of(pinned, wrong, first, second), ids,
                "置顶先在过滤集合内排序，再按原四键顺序分页");
        assertEquals(4, new HashSet<>(ids).size());

        var filtered = service.list(1, List.of(TaskStatus.CLOSED), "match", at(1), at(4),
                false, null, true, true, null, null, 0, 20);
        assertEquals(List.of(pinned), filtered.items().stream()
                .map(TaskSummaryResponse::id).toList());
        assertEquals(1, filtered.total());

        when(permission.viewScope(1)).thenReturn(TaskPermission.TaskViewScope.self(1L, 10));
        assertEquals(List.of(pinned, first, second), read(service, 1, true, 0, 20).items()
                .stream().map(TaskSummaryResponse::id).toList());
        jdbc.update("UPDATE task SET department_id=11 WHERE id=?", pinned);
        assertEquals(List.of(first, second), read(service, 1, true, 0, 20).items()
                .stream().map(TaskSummaryResponse::id).toList());
        when(permission.viewScope(1)).thenReturn(TaskPermission.TaskViewScope.none());
        assertTrue(read(service, 1, true, 0, 20).items().isEmpty());

        jdbc.update("INSERT INTO app_user(user_id,real_name,username,status,phone) "
                + "VALUES (7,'Alice','alice','ENABLED','13800138000')");
        jdbc.update("INSERT INTO task_user(task_id,user_id,disabled) VALUES (?,7,0)", first);
        when(permission.viewScope(1)).thenReturn(TaskPermission.TaskViewScope.all(1L));
        assertEquals(List.of(first), service.list(1, List.of(TaskStatus.IN_PROGRESS),
                        "1380", null, null, false, null, false, true, null, null, 0, 20)
                .items().stream().map(TaskSummaryResponse::id).toList());
    }

    @Test
    void otherViewsUnchanged() {
        long first = task("normal", "IN_PROGRESS", 2, 1);
        long last = task("pinned", "CLOSED", 4, 1);
        pins.save(TaskPin.create(1, last));
        jdbc.update("INSERT INTO task_user(task_id,user_id,display_order,disabled) "
                + "VALUES (?,1,2,0),(?,1,1,0)", first, last);
        var service = reader();
        assertEquals(List.of(first, last), read(service, 1, false, 0, 20).items()
                .stream().map(TaskSummaryResponse::id).toList());
        assertEquals(List.of(first, last), read(service, 2, true, 0, 20).items()
                .stream().map(TaskSummaryResponse::id).toList());
        for (var result : List.of(
                service.list(1, null, null, null, null, true, null, false, true, null, null, 0, 20),
                service.list(1, null, null, null, null, false, 1L, false, true, null, null, 0, 20),
                read(service, 1, false, 0, 20))) {
            assertEquals(List.of(first, last), result.items().stream()
                    .map(TaskSummaryResponse::id).toList());
            assertTrue(result.items().stream().noneMatch(TaskSummaryResponse::pinned));
        }
        assertEquals(List.of(last, first), jdbc.queryForList(
                "SELECT task_id FROM task_user ORDER BY display_order", Long.class));
    }
}
