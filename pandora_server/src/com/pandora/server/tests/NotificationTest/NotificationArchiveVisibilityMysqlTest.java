package com.pandora.server.tests.NotificationTest;

import com.pandora.server.schema.Role;
import com.pandora.server.services.NotificationModule.NotificationOperations;
import com.pandora.server.services.TaskService;
import com.pandora.server.services.shared.ApiException;
import com.pandora.server.tests.TaskTest.TaskFixture;
import com.pandora.server.tests.shared.ModuleTestConfiguration;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.annotation.Import;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;

import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;

/**
 * 归档后历史未读关系不进入查询集合：列表、未读、详情与标读均按当前权限排除，
 * 且归档不清关系、不改读态、不新建事件/推送。
 *
 * <p>真实 MySQL/Flyway 测试；未设置 `PANDORA_MYSQL_TEST=true` 时跳过。
 */
@SpringBootTest
@ActiveProfiles("test")
@Import(ModuleTestConfiguration.class)
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
public class NotificationArchiveVisibilityMysqlTest {

    @Autowired TaskService tasks;
    @Autowired NotificationOperations notices;
    @Autowired ModuleTestConfiguration.TestUsers users;
    @Autowired JdbcTemplate jdbc;

    @BeforeEach
    void enableDatabaseIdentities() {
        users.enableDatabaseIdentities(jdbc);
    }

    @AfterEach
    void cleanupDatabaseIdentities() {
        users.cleanupDatabase();
    }

    @Test
    @DisplayName("archivedUnreadRelationExcludedFromInbox")
    void archivedUnreadRelationExcludedFromInbox() {
        var owner = users.create(Role.EMPLOYEE);
        var reviewer = users.create(Role.FOUNDER);
        long taskId = tasks.create(owner.id(), users.inDepartment(owner.id(),
                TaskFixture.createRequest("archive-notice-" + UUID.randomUUID(),
                        TaskFixture.at(1), TaskFixture.at(5)))).task().id();
        long notificationId = jdbc.queryForObject(
                "select active_request_notification_id from task where id=?", Long.class, taskId);

        assertEquals(1, notices.unread(reviewer.id()).unreadCount());
        var all = com.pandora.server.requests.NotificationDtos.InboxFilter.ALL;
        var unread = com.pandora.server.requests.NotificationDtos.InboxFilter.UNREAD;
        var pending = com.pandora.server.requests.NotificationDtos.InboxFilter.PENDING;
        var any = com.pandora.server.requests.NotificationDtos.EventCategory.ALL;
        assertEquals(1, notices.page(reviewer.id(), 0, 20, all, any).total());

        jdbc.update("update department set status='DISABLED' "
                + "where dept_id=(select department_id from task where id=?)", taskId);
        try {
            assertEquals(0, notices.page(reviewer.id(), 0, 20, all, any).total());
            assertEquals(0, notices.page(reviewer.id(), 0, 20, unread, any).total());
            assertEquals(0, notices.page(reviewer.id(), 0, 20, pending, any).total());
            assertEquals(0, notices.unread(reviewer.id()).unreadCount());
            assertThrows(ApiException.class, () -> notices.detail(reviewer.id(), notificationId));
            assertThrows(ApiException.class, () -> notices.read(reviewer.id(), notificationId));

            // 归档只派生读取资格，不改关系/读态/事件。
            assertEquals(1, jdbc.queryForObject(
                    "select count(*) from notification_user where notification_id=? and user_id=?",
                    Integer.class, notificationId, reviewer.id()));
            assertNull(jdbc.queryForObject(
                    "select read_at from notification_user where notification_id=? and user_id=?",
                    java.sql.Timestamp.class, notificationId, reviewer.id()));
            assertEquals(1, jdbc.queryForObject(
                    "select count(*) from notification where id=?", Integer.class, notificationId));
        } finally {
            jdbc.update("update department set status='ENABLED' "
                    + "where dept_id=(select department_id from task where id=?)", taskId);
        }
    }
}
