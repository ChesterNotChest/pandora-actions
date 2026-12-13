package com.pandora.server.tests.NotificationTest;

import com.pandora.server.tests.integration.TaskPersonnelBusinessPathsMysqlTest;

import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import java.util.List;
import java.util.Map;
import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;

/** 复用真实 HTTP/MySQL 组织及登录 fixture，检查交接通知的当前资格。 */
class TaskHandoverNotificationMysqlTest extends TaskPersonnelBusinessPathsMysqlTest {
    @Test
    void 交接请求仅给当前审核人() throws Exception {
        beginTest(); World w = world(true);
        Person target = createPerson("handover-recipient-target");
        assignDepartment(target, w.deptId());
        long task = createTask(w.employee(), "handover-recipient", List.of(w.employee().id()));
        approveTaskForHandover(w, task);
        ok(post("/api/tasks/"+task+"/handover-requests").header("Authorization",token(w.employee())),
                Map.of("targetResponsibleUserId",target.id(),"idempotencyKey","only-reviewer-"+task));
        long event = findNotificationId(task,w.lead(),"TASK_HANDOVER_REQUESTED");
        String summary = ok(get("/api/notifications/" + event).header("Authorization", token(w.lead())), null)
                .path("summary").asText();
        assertThat(summary).contains(
                jdbc.queryForObject("select real_name from app_user where user_id=?", String.class, w.employee().id()),
                jdbc.queryForObject("select real_name from app_user where user_id=?", String.class, target.id()));
        ok(get("/api/tasks/"+task).header("Authorization", token(w.lead())), null);
        exchange(get("/api/tasks/"+task),token(target),null,403);
        assertThat(jdbc.queryForList("select user_id from notification_user where notification_id=?",Long.class,event))
                .containsExactly(w.lead().id());
        assertThat(pageContainsNotification(w.head(),event)).isFalse();
        assertThat(pageContainsNotification(w.employee(),event)).isFalse();
    }

    @Test
    void 驳回后集合与计数一致收束() throws Exception {
        beginTest(); World w = world(true);
        long task = createTask(w.employee(), "handover-rejected-inbox", List.of(w.employee().id()));
        approveTaskForHandover(w, task);
        String path="/api/tasks/"+task+"/handover-requests";
        var submitted=ok(post(path).header("Authorization",token(w.employee())),
                Map.of("targetResponsibleUserId",w.head().id(),"idempotencyKey","reject-inbox-"+task));
        long handover=submitted.path("handoverRequest").path("id").asLong();
        long event=findNotificationId(task,w.lead(),"TASK_HANDOVER_REQUESTED");
        long allBefore=pageTotal(w.lead(),"ALL"), pendingBefore=pageTotal(w.lead(),"PENDING");
        long unreadBefore=ok(get("/api/notifications/unread-count").header("Authorization",token(w.lead())),null).path("unreadCount").asLong();
        long eventCount=jdbc.queryForObject("select count(*) from notification where target_type='TASK' and target_id=?",Long.class,task);
        var result=ok(post(path+"/"+handover+"/review").header("Authorization",token(w.lead())),
                Map.of("decision","REJECT","requestNotificationId",event));
        assertThat(result.path("handoverRequest").isNull()).isTrue();
        assertThat(ok(get("/api/tasks/"+task).header("Authorization",token(w.employee())),null)
                .path("handoverRequest").isNull()).isTrue();
        assertThat(pageContainsNotification(w.lead(),event)).isFalse();
        assertThat(pageTotal(w.lead(),"ALL")).isEqualTo(allBefore-1);
        assertThat(pageTotal(w.lead(),"PENDING")).isEqualTo(pendingBefore-1);
        assertThat(ok(get("/api/notifications/unread-count").header("Authorization",token(w.lead())),null).path("unreadCount").asLong()).isEqualTo(unreadBefore-1);
        assertThat(jdbc.queryForObject("select count(*) from notification where target_type='TASK' and target_id=?",Long.class,task)).isEqualTo(eventCount);
        assertThat(jdbc.queryForObject("select status from task_handover_request where id=?",String.class,handover)).isEqualTo("REJECTED");
    }

    @Test
    void 不混用其他轮次() throws Exception {
        beginTest(); World w = world(true);
        long task=createTask(w.employee(),"handover-source",List.of(w.employee().id()));
        approveTaskForHandover(w, task);
        String path="/api/tasks/"+task+"/handover-requests";
        var submitted=ok(post(path).header("Authorization",token(w.employee())),
                Map.of("targetResponsibleUserId",w.head().id(),"idempotencyKey","wrong-source-"+task));
        long handover=submitted.path("handoverRequest").path("id").asLong();
        String taskName = jdbc.queryForObject("select name from task where id=?", String.class, task);
        ok(put("/api/tasks/" + task).header("Authorization", token(w.employee())),
                Map.of("name", taskName, "detail", "changed",
                        "startTime", "2026-12-01T09:00:00+08:00", "endTime", "2026-12-02T18:00:00+08:00"));
        long content=jdbc.queryForObject("select active_request_notification_id from task where id=?",Long.class,task);
        long event=findNotificationId(task,w.lead(),"TASK_HANDOVER_REQUESTED");
        exchange(post(path+"/"+handover+"/review"),token(w.lead()),Map.of("decision","ACCEPT","requestNotificationId",content),409);
        assertThat(jdbc.queryForObject("select responsible_user_id from task where id=?",Long.class,task)).isEqualTo(w.employee().id());
        assertThat(jdbc.queryForObject("select status from task_handover_request where id=?",String.class,handover)).isEqualTo("PENDING");
        ok(post(path+"/"+handover+"/review").header("Authorization",token(w.lead())),Map.of("decision","ACCEPT","requestNotificationId",event));
        assertThat(jdbc.queryForObject("select status from task where id=?",String.class,task)).isEqualTo("PENDING_REVIEW");
        assertThat(jdbc.queryForObject("select resolution_state from notification where id=?",String.class,content)).isEqualTo("OPEN");
        exchange(post(path+"/"+handover+"/review"),token(w.lead()),Map.of("decision","ACCEPT","requestNotificationId",content),409);
    }

    @Test
    void 归档不做交接自动工作() throws Exception {
        beginTest(); World w = world(true);
        long task=createTask(w.employee(),"handover-archive",List.of(w.employee().id()));
        approveTaskForHandover(w, task);
        var submitted=ok(post("/api/tasks/"+task+"/handover-requests").header("Authorization",token(w.employee())),
                Map.of("targetResponsibleUserId",w.head().id(),"idempotencyKey","archive-"+task));
        long handover=submitted.path("handoverRequest").path("id").asLong();
        long event=findNotificationId(task,w.lead(),"TASK_HANDOVER_REQUESTED");
        long versions=jdbc.queryForObject("select count(*) from task_version where task_id=?",Long.class,task);
        long notifications=jdbc.queryForObject("select count(*) from notification where target_type='TASK' and target_id=?",Long.class,task);
        long recipients=jdbc.queryForObject("select count(*) from notification_user where notification_id=?",Long.class,event);
        archiveDepartment(w.deptId());
        assertThat(pageContainsNotification(w.lead(),event)).isFalse();
        exchange(get("/api/notifications/"+event),token(w.lead()),null,403);
        exchange(org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put("/api/notifications/"+event+"/read"),token(w.lead()),null,403);
        assertThat(ok(get("/api/notifications/unread-count").header("Authorization",token(w.lead())),null)
                .path("unreadCount").asLong()).isZero();
        assertThat(pageTotal(w.lead(),"ALL")).isZero();
        assertThat(pageTotal(w.lead(),"PENDING")).isZero();
        assertThat(jdbc.queryForObject("select status from task_handover_request where id=?",String.class,handover)).isEqualTo("PENDING");
        assertThat(jdbc.queryForObject("select count(*) from task_version where task_id=?",Long.class,task)).isEqualTo(versions);
        assertThat(jdbc.queryForObject("select count(*) from notification where target_type='TASK' and target_id=?",Long.class,task)).isEqualTo(notifications);
        assertThat(jdbc.queryForObject("select count(*) from notification_user where notification_id=?",Long.class,event)).isEqualTo(recipients);
        assertThat(jdbc.queryForObject("select responsible_user_id from task where id=?",Long.class,task)).isEqualTo(w.employee().id());
    }

    private long pageTotal(Person person, String filter) throws Exception {
        return ok(get("/api/notifications").header("Authorization",token(person)).param("filter",filter).param("page","0").param("size","100"),null).path("total").asLong();
    }
    @Test
    @DisplayName("交接审核人迁移保留已读与个人删除")
    void 审核人变化沿用原交接请求() throws Exception {
        beginTest();
        World w = world(true);
        long task = createTask(w.employee(), "handover-notification-reviewer", List.of(w.employee().id()));
        approveTaskForHandover(w, task);
        ok(post("/api/tasks/" + task + "/handover-requests").header("Authorization", token(w.employee())),
                Map.of("targetResponsibleUserId", w.head().id(), "idempotencyKey", "reviewer-change-" + task));
        long event = findNotificationId(task, w.lead(), "TASK_HANDOVER_REQUESTED");
        readNotification(event, w.lead());
        var originalRead = jdbc.queryForObject("select read_at from notification_user where notification_id=? and user_id=?",
                java.sql.Timestamp.class, event, w.lead().id());
        assertThat(originalRead).isNotNull();
        clearTeamLeader(w.teamId());
        assertThat(pageContainsNotification(w.lead(), event)).isFalse();
        assertThat(pageContainsNotification(w.head(), event)).isTrue();
        deleteNotification(event, w.head());
        appointTeamLeader(w.teamId(), w.lead());
        assertThat(pageContainsNotification(w.lead(), event)).isTrue();
        assertThat(jdbc.queryForObject("select read_at from notification_user where notification_id=? and user_id=?",
                java.sql.Timestamp.class, event, w.lead().id())).isEqualTo(originalRead);
        clearTeamLeader(w.teamId());
        assertThat(pageContainsNotification(w.head(), event)).isFalse();
        assertThat(jdbc.queryForObject("select count(*) from notification_user where notification_id=? and user_id=? and deleted_at is not null",
                Long.class, event, w.head().id())).isEqualTo(1L);
    }

    @Test
    @DisplayName("停用团队后开放交接转交当前审核人且不重置历史读态")
    void teamDisableRefreshesHandoverReviewer() throws Exception {
        beginTest();
        World w = world(true);
        long task = createTask(w.employee(), "handover-team-disable", List.of(w.employee().id(), w.head().id()));
        // 创建后处于待审核：先驳回取得历史结果事件（REJECTED），再按原内容重提并由团队长通过回到进行中，
        // 交接申请才具备 IN_PROGRESS 前提。
        ok(post("/api/tasks/" + task + "/review").header("Authorization", token(w.lead())), Map.of("decision", "REJECT"));
        Map<String, Object> resubmit = new java.util.LinkedHashMap<>(jdbc.queryForMap("select name,detail from task where id=?", task));
        resubmit.put("startTime", "2026-12-01T09:00:00+08:00");
        resubmit.put("endTime", "2026-12-02T18:00:00+08:00");
        ok(post("/api/tasks/" + task + "/resubmit").header("Authorization", token(w.employee())), resubmit);
        ok(post("/api/tasks/" + task + "/review").header("Authorization", token(w.lead())), Map.of("decision", "ACCEPT"));
        long result = findNotificationId(task, w.head(), "TASK_REVIEW_REJECTED");
        ok(post("/api/comments").header("Authorization", token(w.employee())),
                Map.of("targetType", "TASK", "targetId", task, "comment", "团队停用前评论"));
        long comment = findNotificationId(task, w.head(), "TASK_COMMENT_CREATED");
        ok(post("/api/tasks/" + task + "/handover-requests").header("Authorization", token(w.employee())),
                Map.of("targetResponsibleUserId", w.head().id(), "idempotencyKey", "team-disable-" + task));
        long event = findNotificationId(task, w.lead(), "TASK_HANDOVER_REQUESTED");
        readNotification(event, w.lead());
        var taskBefore = jdbc.queryForMap("select status,department_id,responsible_user_id,creator_id from task where id=?", task);
        var taskRelations = jdbc.queryForList("select id,task_id,user_id,disabled from task_user where task_id=? order by id", task);
        var history = jdbc.queryForList("select id,task_id,version_no,content_hash from task_version where task_id=? order by id", task);
        var comments = jdbc.queryForList("select * from comment where target_type='TASK' and target_id=? order by comment_id", task);
        var oldEvents = jdbc.queryForList("select id,event_type,resolution_state,processed_by,processed_at from notification where id in (?,?) order by id", result, comment);
        var oldRecipients = jdbc.queryForList("select * from notification_user where notification_id in (?,?) order by notification_id,user_id", result, comment);
        deleteTeam(w.teamId());
        assertThat(jdbc.queryForObject("select leader_id from team where team_id=?",Long.class,w.teamId())).isNull();
        assertThat(jdbc.queryForObject("select team_id from app_user where user_id=?",Integer.class,w.employee().id())).isNull();
        assertThat(jdbc.queryForObject("select department_id from app_user where user_id=?",Integer.class,w.employee().id())).isEqualTo((int)w.deptId());
        ok(get("/api/tasks/"+task).header("Authorization",admin),null);
        exchange(get("/api/admin/tasks/archive/"+task),admin,null,404);
        assertThat(pageContainsNotification(w.lead(), event)).isFalse();
        assertThat(pageContainsNotification(w.head(), event)).isTrue();
        assertThat(jdbc.queryForObject("select count(*) from notification where id=?", Long.class, event)).isEqualTo(1L);
        assertThat(jdbc.queryForObject("select count(*) from notification_user where notification_id=? and user_id=? and read_at is not null",
                Long.class, event, w.lead().id())).isEqualTo(1L);
        assertThat(jdbc.queryForMap("select status,department_id,responsible_user_id,creator_id from task where id=?", task)).isEqualTo(taskBefore);
        assertThat(jdbc.queryForList("select id,task_id,user_id,disabled from task_user where task_id=? order by id", task)).isEqualTo(taskRelations);
        assertThat(jdbc.queryForList("select id,task_id,version_no,content_hash from task_version where task_id=? order by id", task)).isEqualTo(history);
        assertThat(jdbc.queryForList("select * from comment where target_type='TASK' and target_id=? order by comment_id", task)).isEqualTo(comments);
        assertThat(jdbc.queryForList("select id,event_type,resolution_state,processed_by,processed_at from notification where id in (?,?) order by id", result, comment)).isEqualTo(oldEvents);
        assertThat(jdbc.queryForList("select * from notification_user where notification_id in (?,?) order by notification_id,user_id", result, comment)).isEqualTo(oldRecipients);
        var settledRecipients = jdbc.queryForList("select * from notification_user where notification_id=? order by user_id",event);
        var settledEvent = jdbc.queryForMap("select * from notification where id=?",event);
        deleteTeam(w.teamId());
        assertThat(jdbc.queryForList("select * from notification_user where notification_id=? order by user_id",event)).isEqualTo(settledRecipients);
        assertThat(jdbc.queryForMap("select * from notification where id=?",event)).isEqualTo(settledEvent);
        assertThat(jdbc.queryForObject("select count(*) from notification_user where notification_id=? and user_id=?",
                Long.class, event, w.head().id())).isEqualTo(1L);
    }
}
