package com.pandora.server.tests.SecurityTest;

import com.pandora.server.requests.CustomerDtos;
import com.pandora.server.requests.TaskCreateRequest;
import com.pandora.server.schema.Role;
import com.pandora.server.services.CustomerLiaisonService;
import com.pandora.server.services.CustomerService;
import com.pandora.server.services.CustomerUserService;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.services.TaskService;
import com.pandora.server.tests.shared.ModuleTestConfiguration;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.MediaType;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;

import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.util.List;
import java.util.Map;

/** 使用 ModuleTestConfiguration 合成身份与真实 MySQL 的共享夹具。 */
abstract class SyntheticSecuritySupport extends SecuritySupport {
    @Autowired protected ModuleTestConfiguration.TestUsers users;
    @Autowired protected CustomerService customers;
    @Autowired protected CustomerUserService customerUsers;
    @Autowired protected CustomerLiaisonService liaisons;
    @Autowired protected TaskService tasks;
    private PermissionEvaluator.UserFact taskFixtureFounder;

    protected String auth(PermissionEvaluator.UserFact user) {
        return users.authorization(user);
    }

    protected R callAs(PermissionEvaluator.UserFact user, MockHttpServletRequestBuilder request) throws Exception {
        return perform(request.header("Authorization", auth(user)));
    }

    protected R jsonCallAs(PermissionEvaluator.UserFact user, MockHttpServletRequestBuilder request, Object body) throws Exception {
        return perform(request.header("Authorization", auth(user))
                .contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsString(body)));
    }

    protected long customerId(PermissionEvaluator.UserFact actor, String name, String phone, String address, String notes) {
        Map<String, Object> created = customers.create(actor, new CustomerDtos.CreateRequest(
                name, "ENTERPRISE", "联系人-" + name, phone, address, notes));
        return ((Number) created.get("id")).longValue();
    }

    protected long customerId(PermissionEvaluator.UserFact actor, String name) {
        return customerId(actor, name, null, null, null);
    }

    protected void grant(PermissionEvaluator.UserFact actor, long customerId, long userId,
                         boolean contact, boolean address, boolean notes, boolean membership) {
        customerUsers.create(actor, customerId, new CustomerDtos.CustomerUserCreateRequest(
                userId, contact, address, notes, membership, false, false, null));
    }

    protected long taskId(PermissionEvaluator.UserFact actor, String name, List<Long> assignees) {
        if (taskFixtureFounder == null) taskFixtureFounder = users.create(Role.FOUNDER);
        OffsetDateTime start = OffsetDateTime.of(2031, 7, 1, 0, 0, 0, 0, ZoneOffset.UTC);
        TaskCreateRequest req = users.inDepartment(actor.id(), new TaskCreateRequest(
                name, "security fixture detail", start, start.plusHours(2), assignees,
                null, false, null, null));
        return tasks.create(actor.id(), req).task().id();
    }

    protected long taskId(PermissionEvaluator.UserFact actor, String name, long assignee) {
        return taskId(actor, name, List.of(assignee));
    }

    protected long insertLiaison(long customerId, long authorId, String content) {
        return insert("insert into liaison(customer_id, author_user_id, liaison_at, content) values (?,?,utc_timestamp(3),?)",
                customerId, authorId, content);
    }

    protected long insertJournalRaw(long creatorId, String content, LocalDate date) {
        return insert("insert into journal(content,creator_id,business_date,disabled) values (?,?,?,0)",
                content, creatorId, date);
    }

    protected long insertNotification(long recipientId, long taskId, long actorId, String title) {
        long eventId = insert("insert into notification(event_type,target_id,target_type,occurred_at,"
                        + "actor_id,actor_name_snapshot,title,body_summary,target_name_snapshot,"
                        + "task_revision,resolution_state,created_at) values('TASK_CONTENT_UPDATED',?,'TASK',now(3),?,"
                        + "'actor',?,'summary','task',1,'NOT_REQUIRED',now(3))",
                taskId, actorId, title);
        jdbc.update("insert into notification_user(notification_id,user_id,delivered_at,read_at) values (?,?,now(3),null)",
                eventId, recipientId);
        return eventId;
    }

    /** 新建一个独立角色身份（保留真实组织行）。 */
    protected PermissionEvaluator.UserFact user(Role role) {
        return users.create(role);
    }

    protected boolean denied(R r) {
        return r.status() == 401 || r.status() == 403 || r.status() == 404 || r.status() == 409 || r.status() == 400;
    }
}
