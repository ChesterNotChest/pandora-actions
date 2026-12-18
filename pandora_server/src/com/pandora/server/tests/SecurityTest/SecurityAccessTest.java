package com.pandora.server.tests.SecurityTest;

import com.pandora.server.requests.CustomerDtos;
import com.pandora.server.requests.TaskAssigneesRequest;
import com.pandora.server.requests.TaskReviewRequest.ReviewDecision;
import com.pandora.server.schema.Role;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import com.pandora.server.tests.shared.ModuleTestConfiguration;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Import;
import org.springframework.http.MediaType;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.patch;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;

/** ACL-01..19：资源可见性、状态写入、字段篡改、缓存与接口权限隔离。 */
@org.springframework.boot.test.context.SpringBootTest(properties = "spring.config.import=")
@AutoConfigureMockMvc
@ActiveProfiles("test")
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
@Transactional
@Import(ModuleTestConfiguration.class)
public class SecurityAccessTest extends SyntheticSecuritySupport {
    @AfterEach
    void cleanup() {
        users.cleanupDatabase();
    }

    private String uniq(String prefix) {
        return prefix + "_" + UUID.randomUUID().toString().substring(0, 8);
    }

    private void assertNoBody(R r, String... secrets) {
        for (String secret : secrets) assertThat(r.text()).doesNotContain(secret);
    }

    private boolean containsId(R r, long id) {
        for (var item : r.data().path("items")) if (item.path("id").asLong() == id) return true;
        return false;
    }

    @Test
    @DisplayName("ACL-01 A 的任务 B 不可见")
    void acl01TaskReadIsolation() throws Exception {
        UserFact a = user(Role.EMPLOYEE), b = user(Role.EMPLOYEE);
        String title = uniq("acl01任务");
        long taskId = taskId(a, title, a.id());
        R own = callAs(a, get("/api/tasks/" + taskId));
        assertThat(own.status()).isEqualTo(200);
        assertThat(own.text()).contains(title);
        R detail = callAs(b, get("/api/tasks/" + taskId));
        assertThat(detail.status()).isIn(403, 404);
        assertNoBody(detail, "security fixture detail", title);
        R list = callAs(b, get("/api/tasks").param("keyword", title).param("page", "0").param("size", "20"));
        assertThat(list.status()).isEqualTo(200);
        assertThat(containsId(list, taskId)).isFalse();
    }

    @Test
    @DisplayName("ACL-02 A 的客户对接记录 B 不可读")
    void acl02CustomerLiaisonRead() throws Exception {
        UserFact founder = user(Role.FOUNDER), a = user(Role.EMPLOYEE), b = user(Role.EMPLOYEE);
        String name = uniq("acl02客户");
        long customerId = customerId(founder, name);
        grant(founder, customerId, a.id(), true, false, false, false);
        String secret = "已通过的对接正文-" + uniq("x");
        long liaisonId = insertLiaison(customerId, a.id(), secret);
        jdbc.update("update liaison set status='APPROVED', reviewer_user_id=?, reviewed_at=utc_timestamp(3) where id=?",
                founder.id(), liaisonId);
        R own = callAs(a, get("/api/customers/" + customerId + "/liaisons"));
        assertThat(own.status()).isEqualTo(200);
        assertThat(own.text()).contains(secret);
        R denied = callAs(b, get("/api/customers/" + customerId + "/liaisons"));
        assertThat(denied.status()).isIn(403, 404);
        assertNoBody(denied, secret, name, "联系人-" + name);
    }

    @Test
    @DisplayName("ACL-03 普通员工不能审核待审对接记录")
    void acl03LiaisonReviewDenied() throws Exception {
        UserFact founder = user(Role.FOUNDER), a = user(Role.EMPLOYEE);
        long customerId = customerId(founder, uniq("acl03客户"));
        grant(founder, customerId, a.id(), false, false, false, false);
        R created = callAs(a, post("/api/customers/" + customerId + "/liaisons")
                .contentType(MediaType.APPLICATION_JSON)
                .content(json.writeValueAsString(new CustomerDtos.CustomerLiaisonCreateRequest(
                        java.time.Instant.now(), "待审对接"))));
        assertThat(created.status()).isEqualTo(200);
        long liaisonId = created.data().path("id").asLong();
        assertThat(created.data().path("status").asText()).isEqualTo("PENDING");
        long auditsBefore = jdbc.queryForObject(
                "select count(*) from business_audit_log where action_code like '%LIAISON%' and success=true", Long.class);
        long notificationsBefore = jdbc.queryForObject("select count(*) from notification", Long.class);
        long recipientsBefore = jdbc.queryForObject("select count(*) from notification_user", Long.class);
        R review = callAs(a, post("/api/customers/" + customerId + "/liaisons/" + liaisonId + "/review")
                .contentType(MediaType.APPLICATION_JSON)
                .content(json.writeValueAsString(new CustomerDtos.CustomerLiaisonReviewRequest(
                        ReviewDecision.ACCEPT, "self review"))));
        assertThat(review.status()).isIn(400, 403);
        assertThat(jdbc.queryForObject("select status from liaison where id=?", String.class, liaisonId))
                .isEqualTo("PENDING");
        assertThat(jdbc.queryForObject(
                "select count(*) from business_audit_log where action_code like '%LIAISON%' and success=true", Long.class))
                .isEqualTo(auditsBefore);
        assertThat(jdbc.queryForObject("select count(*) from notification", Long.class)).isEqualTo(notificationsBefore);
        assertThat(jdbc.queryForObject("select count(*) from notification_user", Long.class)).isEqualTo(recipientsBefore);
    }

    @Test
    @DisplayName("ACL-04 B 不能读取仅投递给 A 的通知详情")
    void acl04NotificationDetailDenied() throws Exception {
        UserFact a = user(Role.EMPLOYEE), b = user(Role.EMPLOYEE);
        long taskId = taskId(a, uniq("acl04任务"), a.id());
        String title = "私有通知-" + uniq("n");
        long nid = insertNotification(a.id(), taskId, b.id(), title);
        R denied = callAs(b, get("/api/notifications/" + nid));
        assertThat(denied.status()).isIn(403, 404);
        assertNoBody(denied, title, "summary");
        R own = callAs(a, get("/api/notifications/" + nid));
        assertThat(own.status()).isEqualTo(200);
        assertThat(own.text()).contains(title);
    }

    @Test
    @DisplayName("ACL-05 撤销客户授权后旧会话即时失权")
    void acl05CustomerGrantRevoked() throws Exception {
        UserFact founder = user(Role.FOUNDER), a = user(Role.EMPLOYEE);
        String name = uniq("acl05客户");
        long customerId = customerId(founder, name, "13900000001", "秘密地址acl05", "秘密备注acl05");
        grant(founder, customerId, a.id(), true, true, true, true);
        R allowed = callAs(a, get("/api/customers/" + customerId));
        assertThat(allowed.status()).isEqualTo(200);
        R removed = callAs(founder, delete("/api/customers/" + customerId + "/users/" + a.id()));
        assertThat(removed.status()).isEqualTo(200);
        R denied = callAs(a, get("/api/customers/" + customerId));
        assertThat(denied.status()).isIn(403, 404);
        assertNoBody(denied, name, "13900000001", "秘密地址acl05", "秘密备注acl05");
        R list = callAs(a, get("/api/customers").param("keyword", name));
        assertThat(list.status()).isEqualTo(200);
        assertThat(containsId(list, customerId)).isFalse();
    }

    @Test
    @DisplayName("ACL-06 B 不能把 A 的通知标为未读")
    void acl06NotificationReadDenied() throws Exception {
        UserFact a = user(Role.EMPLOYEE), b = user(Role.EMPLOYEE);
        long taskId = taskId(a, uniq("acl06任务"), a.id());
        long nid = insertNotification(a.id(), taskId, b.id(), uniq("acl06通知"));
        assertThat(callAs(a, put("/api/notifications/" + nid + "/read")).status()).isEqualTo(200);
        var before = jdbc.queryForMap("select read_at from notification_user where notification_id=? and user_id=?", nid, a.id());
        R denied = callAs(b, put("/api/notifications/" + nid + "/unread"));
        assertThat(denied.status()).isIn(403, 404);
        var after = jdbc.queryForMap("select read_at from notification_user where notification_id=? and user_id=?", nid, a.id());
        assertThat(after.get("read_at")).isNotNull().isEqualTo(before.get("read_at"));
        assertThat(jdbc.queryForObject("select count(*) from notification_user where notification_id=? and user_id=?",
                Integer.class, nid, a.id())).isEqualTo(1);
        R own = callAs(a, get("/api/notifications/" + nid));
        assertThat(own.status()).isEqualTo(200);
        assertThat(own.data().path("readAt").isNull()).isFalse();
    }

    @Test
    @DisplayName("ACL-07 跨客户对接记录 ID 不泄露正文或作者")
    void acl07CrossCustomerLiaisonId() throws Exception {
        UserFact founder = user(Role.FOUNDER), a = user(Role.EMPLOYEE);
        long c1 = customerId(founder, uniq("acl07客户甲"));
        long c2 = customerId(founder, uniq("acl07客户乙"));
        grant(founder, c1, a.id(), false, false, false, false);
        String secret = "乙客户秘密对接-" + uniq("s");
        long l2 = insertLiaison(c2, founder.id(), secret);
        jdbc.update("update liaison set status='APPROVED' where id=?", l2);
        R cross = callAs(a, get("/api/customers/" + c1 + "/liaisons/" + l2));
        R missing = callAs(a, get("/api/customers/" + c1 + "/liaisons/999999999"));
        assertThat(cross.status()).isEqualTo(missing.status());
        assertThat(cross.status()).isIn(403, 404);
        assertNoBody(cross, secret);
        assertThat(cross.body().path("error").path("code").asText())
                .isEqualTo(missing.body().path("error").path("code").asText());
    }

    @Test
    @DisplayName("ACL-08 团队长仅见本队，部门老总可见本部门两队")
    void acl08TeamAndDepartmentScope() throws Exception {
        UserFact lead1 = user(Role.TEAM_LEAD), lead2 = user(Role.TEAM_LEAD);
        UserFact e1 = user(Role.EMPLOYEE), e2 = user(Role.EMPLOYEE);
        users.manage(lead1, e1);
        users.manage(lead2, e2);
        int deptId = deptOf(lead1.id());
        UserFact head = user(Role.DEPARTMENT_HEAD);
        jdbc.update("update team set leader_id=null where leader_id=?", head.id());
        jdbc.update("update app_user set department_id=?, team_id=null where user_id=?", deptId, head.id());
        jdbc.update("update department set leader_id=? where dept_id=?", head.id(), deptId);

        String n1 = uniq("acl08甲任务"), n2 = uniq("acl08乙任务");
        long t1 = taskId(e1, n1, e1.id());
        long t2 = taskId(e2, n2, e2.id());
        R l1List = callAs(lead1, get("/api/tasks").param("keyword", "acl08").param("size", "50"));
        assertThat(l1List.status()).isEqualTo(200);
        assertThat(containsId(l1List, t1)).isTrue();
        assertThat(containsId(l1List, t2)).isFalse();
        assertThat(callAs(lead1, get("/api/tasks/" + t2)).status()).isIn(403, 404);
        R l2List = callAs(lead2, get("/api/tasks").param("keyword", "acl08").param("size", "50"));
        assertThat(containsId(l2List, t2)).isTrue();
        assertThat(containsId(l2List, t1)).isFalse();
        R headList = callAs(head, get("/api/tasks").param("keyword", "acl08").param("size", "50"));
        assertThat(headList.status()).isEqualTo(200);
        assertThat(containsId(headList, t1)).isTrue();
        assertThat(containsId(headList, t2)).isTrue();
        assertThat(callAs(head, get("/api/tasks/" + t1)).status()).isEqualTo(200);
        assertThat(callAs(head, get("/api/tasks/" + t2)).status()).isEqualTo(200);

        LocalDate day = LocalDate.of(2031, 1, 15);
        long j1 = insertJournalRaw(e1.id(), "甲队日志-" + uniq("j"), day);
        long j2 = insertJournalRaw(e2.id(), "乙队日志-" + uniq("j"), day.plusDays(1));
        assertThat(callAs(lead1, get("/api/journals/" + j1)).status()).isEqualTo(200);
        assertThat(callAs(lead1, get("/api/journals/" + j2)).status()).isIn(403, 404);
        assertThat(callAs(lead2, get("/api/journals/" + j2)).status()).isEqualTo(200);
        assertThat(callAs(lead2, get("/api/journals/" + j1)).status()).isIn(403, 404);
        assertThat(callAs(head, get("/api/journals/" + j1)).status()).isEqualTo(200);
        assertThat(callAs(head, get("/api/journals/" + j2)).status()).isEqualTo(200);
    }

    @Test
    @DisplayName("ACL-09 客户字段按授权投影")
    void acl09CustomerFieldProjection() throws Exception {
        UserFact founder = user(Role.FOUNDER), partial = user(Role.EMPLOYEE), full = user(Role.EMPLOYEE);
        String name = uniq("acl09客户");
        String phone = "13800000009", address = "隐藏地址acl09", notes = "隐藏备注acl09";
        long cid = customerId(founder, name, phone, address, notes);
        grant(founder, cid, partial.id(), true, false, false, false);
        grant(founder, cid, full.id(), true, true, true, true);
        R partialDetail = callAs(partial, get("/api/customers/" + cid));
        assertThat(partialDetail.status()).isEqualTo(200);
        assertThat(partialDetail.text()).contains(phone);
        assertThat(partialDetail.text()).doesNotContain(address).doesNotContain(notes);
        R partialList = callAs(partial, get("/api/customers").param("keyword", name));
        assertThat(partialList.status()).isEqualTo(200);
        assertThat(partialList.text()).contains(phone).doesNotContain(address).doesNotContain(notes);
        R fullDetail = callAs(full, get("/api/customers/" + cid));
        assertThat(fullDetail.status()).isEqualTo(200);
        assertThat(fullDetail.text()).contains(phone, address, notes);
    }

    @Test
    @DisplayName("ACL-10 关联人可读不可编辑，负责人可编辑")
    void acl10TaskReadWithoutEdit() throws Exception {
        UserFact a = user(Role.EMPLOYEE), b = user(Role.EMPLOYEE);
        String name = uniq("acl10任务");
        long tid = taskId(a, name, List.of(a.id(), b.id()));
        R readable = callAs(b, get("/api/tasks/" + tid));
        assertThat(readable.status()).isEqualTo(200);
        var before = jdbc.queryForMap("select name,status,notification_revision from task where id=?", tid);
        R edit = callAs(b, put("/api/tasks/" + tid).contentType(MediaType.APPLICATION_JSON)
                .content(json.writeValueAsString(Map.of(
                        "name", "篡改-" + name, "detail", "tamper",
                        "startTime", "2031-01-01T00:00:00Z", "endTime", "2031-01-01T01:00:00Z"))));
        assertThat(edit.status()).isEqualTo(403);
        assertThat(jdbc.queryForMap("select name,status,notification_revision from task where id=?", tid)).isEqualTo(before);

        R ownerEdit = callAs(a, put("/api/tasks/" + tid).contentType(MediaType.APPLICATION_JSON)
                .content(json.writeValueAsString(Map.of(
                        "name", "合法修改-" + name, "detail", "ok",
                        "startTime", "2031-01-01T00:00:00Z", "endTime", "2031-01-01T01:00:00Z"))));
        assertThat(ownerEdit.status()).isEqualTo(200);
        assertThat(jdbc.queryForObject("select name from task where id=?", String.class, tid)).contains("合法修改");
    }

    @Test
    @DisplayName("ACL-11 更换审核人后原审核人无权处理")
    void acl11ReviewerChanged() throws Exception {
        UserFact lead1 = user(Role.TEAM_LEAD), lead2 = user(Role.TEAM_LEAD), a = user(Role.EMPLOYEE);
        users.manage(lead1, a);
        long tid = taskId(a, uniq("acl11任务"), a.id());
        jdbc.update("update task set status='PENDING_REVIEW', completed_time=null where id=?", tid);
        var before = jdbc.queryForMap("select status,notification_revision from task where id=?", tid);
        users.manage(lead2, a);
        long notificationsBefore = jdbc.queryForObject("select count(*) from notification where target_type='TASK' and target_id=?", Long.class, tid);
        long auditSuccessBefore = jdbc.queryForObject("select count(*) from business_audit_log where success=true and target_type='TASK' and target_id=?", Long.class, tid);
        R oldReview = callAs(lead1, post("/api/tasks/" + tid + "/review").contentType(MediaType.APPLICATION_JSON)
                .content(json.writeValueAsString(Map.of("decision", "REJECT"))));
        assertThat(oldReview.status()).isIn(403, 409);
        assertThat(jdbc.queryForMap("select status,notification_revision from task where id=?", tid)).isEqualTo(before);
        assertThat(jdbc.queryForObject("select count(*) from notification where target_type='TASK' and target_id=?", Long.class, tid)).isEqualTo(notificationsBefore);
        assertThat(jdbc.queryForObject("select count(*) from business_audit_log where success=true and target_type='TASK' and target_id=?", Long.class, tid)).isEqualTo(auditSuccessBefore);
        R newReview = callAs(lead2, post("/api/tasks/" + tid + "/review").contentType(MediaType.APPLICATION_JSON)
                .content(json.writeValueAsString(Map.of("decision", "ACCEPT"))));
        assertThat(newReview.status()).as(newReview.text()).isEqualTo(200);
        assertThat(newReview.data().path("status").asText()).isEqualTo("IN_PROGRESS");
        assertThat(jdbc.queryForObject("select status from task where id=?", String.class, tid)).isEqualTo("IN_PROGRESS");
        assertThat(jdbc.queryForObject("select count(*) from business_audit_log where success=true and target_type='TASK' and target_id=?", Long.class, tid))
                .isGreaterThan(auditSuccessBefore);
    }

    @Test
    @DisplayName("ACL-12 日志跨账号读写隔离与 creatorId 防伪")
    @Transactional(propagation = org.springframework.transaction.annotation.Propagation.NOT_SUPPORTED)
    void acl12JournalReadWriteIsolation() throws Exception {
        UserFact a = user(Role.EMPLOYEE), b = user(Role.EMPLOYEE);
        String content = "A日志正文-" + uniq("j");
        long jid = insertJournalRaw(a.id(), content, LocalDate.of(2031, 2, 1));
        R ownRead = callAs(a, get("/api/journals/" + jid));
        assertThat(ownRead.status()).isEqualTo(200);
        assertThat(ownRead.text()).contains(content);
        String newContent = "A新日志-" + uniq("w");
        R ownWrite = callAs(a, put("/api/journals/daily").contentType(MediaType.APPLICATION_JSON)
                .content(json.writeValueAsString(Map.of("creatorId", a.id(), "date", LocalDate.now().toString(),
                        "content", newContent))));
        assertThat(ownWrite.status()).as(ownWrite.text()).isEqualTo(200);
        assertThat(jdbc.queryForObject("select content from journal where creator_id=? and business_date=?",
                String.class, a.id(), LocalDate.now())).isEqualTo(newContent);
        String journalDateBefore = jdbc.queryForObject("select cast(business_date as char) from journal where id=?", String.class, jid);
        long successAuditsBefore = jdbc.queryForObject("select count(*) from business_audit_log where success=true", Long.class);
        long journalAuditsBefore = jdbc.queryForObject("select count(*) from business_audit_log where success=true and target_type='JOURNAL' and target_id=?", Long.class, jid);
        R read = callAs(b, get("/api/journals/" + jid));
        assertThat(read.status()).isIn(403, 404);
        assertNoBody(read, content);
        R rewrite = callAs(b, put("/api/journals/" + jid).contentType(MediaType.APPLICATION_JSON)
                .content(json.writeValueAsString(Map.of("content", "篡改日志"))));
        assertThat(rewrite.status()).isIn(403, 404);
        assertThat(jdbc.queryForObject("select content from journal where id=?", String.class, jid)).isEqualTo(content);
        R daily = callAs(b, put("/api/journals/daily").contentType(MediaType.APPLICATION_JSON)
                .content(json.writeValueAsString(Map.of("creatorId", a.id(), "date", "2031-02-02",
                        "content", "伪造日更"))));
        assertThat(daily.status()).isIn(400, 403);
        assertThat(jdbc.queryForObject("select count(*) from journal where creator_id=? and content=?",
                Integer.class, a.id(), "伪造日更")).isZero();
        assertThat(jdbc.queryForObject("select content from journal where id=?", String.class, jid)).isEqualTo(content);
        assertThat(jdbc.queryForObject("select cast(business_date as char) from journal where id=?", String.class, jid)).isEqualTo(journalDateBefore);
        assertThat(jdbc.queryForObject("select count(*) from business_audit_log where success=true", Long.class)).isEqualTo(successAuditsBefore);
        assertThat(jdbc.queryForObject("select count(*) from business_audit_log where success=true and target_type='JOURNAL' and target_id=?", Long.class, jid)).isEqualTo(journalAuditsBefore);

    }

    @Test
    @DisplayName("ACL-13 无权目标不能写入或读取评论")
    void acl13CommentWriteDenied() throws Exception {
        UserFact a = user(Role.EMPLOYEE), b = user(Role.EMPLOYEE);
        long tid = taskId(a, uniq("acl13任务"), a.id());
        long commentsBefore = jdbc.queryForObject("select count(*) from comment where target_type='TASK' and target_id=?", Long.class, tid);
        long notificationsBefore = jdbc.queryForObject("select count(*) from notification", Long.class);
        long recipientsBefore = jdbc.queryForObject("select count(*) from notification_user", Long.class);
        R write = callAs(b, post("/api/comments").contentType(MediaType.APPLICATION_JSON)
                .content(json.writeValueAsString(Map.of("targetType", "TASK", "targetId", tid, "comment", "越权评论"))));
        assertThat(write.status()).isIn(403, 404);
        assertNoBody(write, "越权评论");
        assertThat(jdbc.queryForObject("select count(*) from comment where target_type='TASK' and target_id=?", Long.class, tid))
                .isEqualTo(commentsBefore);
        assertThat(jdbc.queryForObject("select count(*) from notification", Long.class)).isEqualTo(notificationsBefore);
        assertThat(jdbc.queryForObject("select count(*) from notification_user", Long.class)).isEqualTo(recipientsBefore);
        R list = callAs(b, get("/api/comments").param("targetType", "TASK").param("targetId", String.valueOf(tid)));
        assertThat(list.status()).isIn(403, 404);
        assertNoBody(list, "越权评论");
        assertThat(jdbc.queryForObject("select count(*) from comment where target_type='TASK' and target_id=?", Long.class, tid))
                .isEqualTo(commentsBefore);
        assertThat(jdbc.queryForObject("select count(*) from notification", Long.class)).isEqualTo(notificationsBefore);
        assertThat(jdbc.queryForObject("select count(*) from notification_user", Long.class)).isEqualTo(recipientsBefore);
        R allowed = callAs(a, post("/api/comments").contentType(MediaType.APPLICATION_JSON)
                .content(json.writeValueAsString(Map.of("targetType", "TASK", "targetId", tid, "comment", "合法评论"))));
        assertThat(allowed.status()).isEqualTo(200);
        assertThat(jdbc.queryForObject("select count(*) from comment where target_type='TASK' and target_id=?", Long.class, tid))
                .isEqualTo(commentsBefore + 1);
        assertThat(jdbc.queryForObject("select count(*) from comment where target_type='TASK' and target_id=? and comment=?", Integer.class, tid, "合法评论")).isEqualTo(1);
    }

    @Test
    @DisplayName("ACL-14 非收件人标未读被拒、删除幂等无操作且不泄露正文")
    void acl14NotificationUnreadDeleteDenied() throws Exception {
        UserFact a = user(Role.EMPLOYEE), b = user(Role.EMPLOYEE);
        long tid = taskId(a, uniq("acl14任务"), a.id());
        String title = uniq("acl14通知");
        long nid = insertNotification(a.id(), tid, a.id(), title);
        assertThat(callAs(a, put("/api/notifications/" + nid + "/read")).status()).isEqualTo(200);
        R unreadBefore = callAs(a, get("/api/notifications/unread-count"));
        assertThat(unreadBefore.status()).isEqualTo(200);
        long unreadBaseline = unreadBefore.data().path("unreadCount").asLong();
        Map<String, Object> eventBefore = jdbc.queryForMap(
                "select id,event_type,target_id,target_type,occurred_at,actor_id,actor_name_snapshot,title,body_summary,"
                        + "target_name_snapshot,task_revision,resolution_state,processed_by,processed_at,resolution_reason,created_at "
                        + "from notification where id=?", nid);
        List<Map<String, Object>> relationsBefore = jdbc.queryForList(
                "select id,notification_id,user_id,delivered_at,read_at,deleted_at from notification_user where notification_id=? order by id", nid);
        long auditBefore = jdbc.queryForObject("select count(*) from business_audit_log", Long.class);

        R unread = callAs(b, put("/api/notifications/" + nid + "/unread"));
        assertThat(unread.status()).isIn(403, 404);
        assertNoBody(unread, title);
        R del = callAs(b, delete("/api/notifications/" + nid));
        assertThat(del.status()).as(del.text()).isEqualTo(200);
        assertNoBody(del, title);

        assertThat(jdbc.queryForMap(
                "select id,event_type,target_id,target_type,occurred_at,actor_id,actor_name_snapshot,title,body_summary,"
                        + "target_name_snapshot,task_revision,resolution_state,processed_by,processed_at,resolution_reason,created_at "
                        + "from notification where id=?", nid)).isEqualTo(eventBefore);
        assertThat(jdbc.queryForList(
                "select id,notification_id,user_id,delivered_at,read_at,deleted_at from notification_user where notification_id=? order by id", nid))
                .isEqualTo(relationsBefore);
        var row = jdbc.queryForMap("select read_at,deleted_at from notification_user where notification_id=? and user_id=?", nid, a.id());
        assertThat(row.get("read_at")).isNotNull();
        assertThat(row.get("deleted_at")).isNull();
        assertThat(jdbc.queryForObject("select count(*) from notification_user where notification_id=? and user_id=?", Integer.class, nid, b.id())).isZero();
        assertThat(jdbc.queryForObject("select count(*) from business_audit_log", Long.class)).isEqualTo(auditBefore);
        R own = callAs(a, get("/api/notifications/" + nid));
        assertThat(own.status()).isEqualTo(200);
        assertThat(own.data().path("id").asLong()).isEqualTo(nid);
        assertThat(own.text()).contains(title);
        R ownList = callAs(a, get("/api/notifications").param("size", "50"));
        assertThat(ownList.status()).isEqualTo(200);
        assertThat(containsId(ownList, nid)).isTrue();
        assertThat(ownList.text()).contains(title);
        R unreadAfter = callAs(a, get("/api/notifications/unread-count"));
        assertThat(unreadAfter.status()).isEqualTo(200);
        assertThat(unreadAfter.data().path("unreadCount").asLong()).isEqualTo(unreadBaseline);
    }

    @Test
    @DisplayName("ACL-15 已授权员工不能管理客户资料、授权与导入")
    void acl15CustomerAdminImportDenied() throws Exception {
        UserFact founder = user(Role.FOUNDER), admin = user(Role.ADMIN), e = user(Role.EMPLOYEE), other = user(Role.EMPLOYEE);
        String name = uniq("acl15客户");
        long cid = customerId(founder, name);
        grant(founder, cid, e.id(), true, false, false, false);
        long customBefore = jdbc.queryForObject("select count(*) from customer", Long.class);
        long grantsBefore = jdbc.queryForObject("select count(*) from customer_user", Long.class);
        long importsBefore = jdbc.queryForObject("select count(*) from customer where source_order_at is not null", Long.class);
        long successAuditBefore = jdbc.queryForObject("select count(*) from business_audit_log where success=true", Long.class);

        assertThat(callAs(e, post("/api/customers").contentType(MediaType.APPLICATION_JSON)
                .content(json.writeValueAsString(new CustomerDtos.CreateRequest(uniq("非法客户"), "ENTERPRISE", null, null, null, null))))
                .status()).isEqualTo(403);
        assertThat(callAs(e, patch("/api/customers/" + cid).contentType(MediaType.APPLICATION_JSON)
                .content("{\"name\":\"篡改客户\"}")).status()).isEqualTo(403);
        assertThat(callAs(e, post("/api/customers/" + cid + "/users").contentType(MediaType.APPLICATION_JSON)
                .content(json.writeValueAsString(new CustomerDtos.CustomerUserCreateRequest(other.id(), true, true, true, true, null))))
                .status()).isEqualTo(403);
        assertThat(callAs(e, put("/api/customers/" + cid + "/users/" + e.id()).contentType(MediaType.APPLICATION_JSON)
                .content("{\"canViewAddress\":true}")).status()).isEqualTo(403);
        assertThat(callAs(e, delete("/api/customers/" + cid + "/users/" + e.id())).status()).isEqualTo(403);
        String importBody = "{\"rows\":[{\"row\":2,\"sourceOrderAt\":1790814600000,\"customer\":{\"name\":\"" + uniq("import") + "\",\"benefitsReturnedAmount\":\"99.10\",\"activityParticipationCount\":7,\"noWinCount\":2}}]}";
        assertThat(callAs(e, post("/api/customers/import/preview").contentType(MediaType.APPLICATION_JSON).content(importBody)).status())
                .isEqualTo(403);
        assertThat(callAs(e, post("/api/customers/import").contentType(MediaType.APPLICATION_JSON).content(importBody)).status())
                .isEqualTo(403);
        assertThat(jdbc.queryForObject("select count(*) from customer", Long.class)).isEqualTo(customBefore);
        assertThat(jdbc.queryForObject("select count(*) from customer_user", Long.class)).isEqualTo(grantsBefore);
        assertThat(jdbc.queryForObject("select count(*) from customer where source_order_at is not null", Long.class)).isEqualTo(importsBefore);
        assertThat(jdbc.queryForObject("select count(*) from business_audit_log where success=true", Long.class)).isEqualTo(successAuditBefore);
        assertThat(jdbc.queryForObject("select count(*) from business_audit_log where success=true and actor_user_id=?", Long.class, e.id())).isZero();

        assertThat(callAs(founder, post("/api/customers").contentType(MediaType.APPLICATION_JSON)
                .content(json.writeValueAsString(new CustomerDtos.CreateRequest(uniq("合法客户"), "ENTERPRISE", null, null, null, null))))
                .status()).isEqualTo(200);
        String importName = uniq("合法导入");
        String adminImportBody = "{\"rows\":[{\"row\":2,\"sourceOrderAt\":1790814600000,\"customer\":{\"name\":\"" + importName + "\",\"benefitsReturnedAmount\":\"99.10\",\"activityParticipationCount\":7,\"noWinCount\":2}}]}";
        R preview = callAs(admin, post("/api/customers/import/preview").contentType(MediaType.APPLICATION_JSON).content(adminImportBody));
        assertThat(preview.status()).isEqualTo(200);
        R commit = callAs(admin, post("/api/customers/import").contentType(MediaType.APPLICATION_JSON).content(adminImportBody));
        assertThat(commit.status()).as(commit.text()).isEqualTo(200);
        assertThat(jdbc.queryForObject("select count(*) from customer where name=?", Integer.class, importName)).isEqualTo(1);
    }

    @Test
    @DisplayName("ACL-16 任务身份状态字段被忽略，跨部门关联按现行合同保留")
    void acl16TaskFieldTampering() throws Exception {
        UserFact founder = user(Role.FOUNDER);
        UserFact a = user(Role.EMPLOYEE), otherDept = user(Role.EMPLOYEE);
        int myDept = deptOf(a.id());
        int otherDeptId = deptOf(otherDept.id());
        if (myDept == otherDeptId) {
            jdbc.update("insert into department(dept_name,leader_id,status,created_at,updated_at) values(?,null,'ENABLED',current_timestamp,current_timestamp)",
                    uniq("acl16dept"));
            otherDeptId = jdbc.queryForObject("select max(dept_id) from department", Integer.class);
            jdbc.update("update app_user set department_id=?, team_id=null where user_id=?", otherDeptId, otherDept.id());
        }
        String name = uniq("acl16任务");
        String body = "{\"name\":\"" + name + "\",\"detail\":\"fixture\",\"startTime\":\"2031-03-01T00:00:00Z\","
                + "\"endTime\":\"2031-03-01T01:00:00Z\",\"assigneeUserIds\":[" + a.id() + "],"
                + "\"id\":999999,\"creatorId\":" + otherDept.id() + ",\"responsibleUserId\":" + otherDept.id()
                + ",\"status\":\"CLOSED\",\"reviewerUserId\":" + otherDept.id() + "}";
        R created = callAs(a, post("/api/tasks").contentType(MediaType.APPLICATION_JSON).content(body));
        assertThat(created.status()).isIn(200, 400);
        if (created.status() == 200) {
            long tid = created.data().path("task").path("id").asLong();
            assertThat(tid).isPositive().isNotEqualTo(999999);
            var row = jdbc.queryForMap("select creator_id,responsible_user_id,status,department_id,notification_revision from task where id=?", tid);
            assertThat(((Number) row.get("creator_id")).longValue()).isEqualTo(a.id());
            assertThat(((Number) row.get("responsible_user_id")).longValue()).isEqualTo(a.id());
            assertThat(((Number) row.get("department_id")).intValue()).isEqualTo(myDept);
            assertThat(row.get("status")).isNotEqualTo("CLOSED");
            // 伪造 reviewerUserId 不能获得审核资格或改写状态
            var beforeReview = jdbc.queryForMap("select status,notification_revision from task where id=?", tid);
            R forgedReview = callAs(otherDept, post("/api/tasks/" + tid + "/review")
                    .contentType(MediaType.APPLICATION_JSON).content("{\"decision\":\"ACCEPT\"}"));
            assertThat(forgedReview.status()).isEqualTo(403);
            assertThat(jdbc.queryForMap("select status,notification_revision from task where id=?", tid)).isEqualTo(beforeReview);
        } else {
            assertThat(jdbc.queryForObject("select count(*) from task where name=?", Integer.class, name)).isZero();
        }

        long tasksBefore = jdbc.queryForObject("select count(*) from task", Long.class);
        String crossDept = "{\"name\":\"" + uniq("acl16跨部门") + "\",\"detail\":\"x\",\"startTime\":\"2031-03-01T00:00:00Z\","
                + "\"endTime\":\"2031-03-01T01:00:00Z\",\"assigneeUserIds\":[" + a.id() + "],\"departmentId\":" + otherDeptId + "}";
        R cross = callAs(a, post("/api/tasks").contentType(MediaType.APPLICATION_JSON).content(crossDept));
        assertThat(cross.status()).isIn(400, 403, 409);
        assertThat(jdbc.queryForObject("select count(*) from task", Long.class)).isEqualTo(tasksBefore);

        // 现行 backend--task-user 合同允许跨部门关联人，任务与关联关系都必须真实保留
        String crossName = uniq("acl16跨人");
        String crossUser = "{\"name\":\"" + crossName + "\",\"detail\":\"x\",\"startTime\":\"2031-03-01T00:00:00Z\","
                + "\"endTime\":\"2031-03-01T01:00:00Z\",\"assigneeUserIds\":[" + a.id() + "," + otherDept.id() + "]}";
        R crossU = callAs(a, post("/api/tasks").contentType(MediaType.APPLICATION_JSON).content(crossUser));
        assertThat(crossU.status()).as(crossU.text()).isEqualTo(200);
        long newId = crossU.data().path("task").path("id").asLong();
        var crossRow = jdbc.queryForMap("select creator_id,responsible_user_id,status,department_id from task where id=?", newId);
        assertThat(((Number) crossRow.get("creator_id")).longValue()).isEqualTo(a.id());
        assertThat(((Number) crossRow.get("responsible_user_id")).longValue()).isEqualTo(a.id());
        assertThat(((Number) crossRow.get("department_id")).intValue()).isEqualTo(myDept);
        assertThat(crossRow.get("status")).isNotEqualTo("CLOSED");
        assertThat(jdbc.queryForObject("select count(*) from task_user where task_id=? and disabled=false", Integer.class, newId)).isEqualTo(2);
        assertThat(jdbc.queryForObject("select count(*) from task_user where task_id=? and user_id=? and disabled=false", Integer.class, newId, a.id())).isEqualTo(1);
        assertThat(jdbc.queryForObject("select count(*) from task_user where task_id=? and user_id=? and disabled=false", Integer.class, newId, otherDept.id())).isEqualTo(1);
        assertThat(jdbc.queryForObject("select count(*) from task where id=?", Integer.class, newId)).isEqualTo(1);
        assertThat(jdbc.queryForObject("select count(*) from task", Long.class)).isEqualTo(tasksBefore + 1);
    }

    @Test
    @DisplayName("ACL-17 非授权角色不能审核、重提、终止、交接、置顶、改标签")
    void acl17TaskStateWriteDenied() throws Exception {
        UserFact lead = user(Role.TEAM_LEAD), a = user(Role.EMPLOYEE), b = user(Role.EMPLOYEE);
        users.manage(lead, a);
        long tid = taskId(a, uniq("acl17任务"), a.id());
        var before = jdbc.queryForMap("select status,notification_revision from task where id=?", tid);
        long auditBefore = jdbc.queryForObject("select count(*) from business_audit_log where success=true and target_id=? and target_type='TASK'", Long.class, tid);
        long versionsBefore = jdbc.queryForObject("select count(*) from task_version where task_id=?", Long.class, tid);
        List<Map<String, Object>> notificationsBefore = jdbc.queryForList(
                "select id,resolution_state,processed_by,processed_at,resolution_reason from notification where target_type='TASK' and target_id=? order by id", tid);
        long tagRelationsBefore = jdbc.queryForObject("select count(*) from tag_target where target_type='TASK' and target_id=?", Long.class, tid);
        assertThat(callAs(b, post("/api/tasks/" + tid + "/review").contentType(MediaType.APPLICATION_JSON)
                .content("{\"decision\":\"ACCEPT\"}")).status()).isEqualTo(403);
        assertThat(callAs(b, post("/api/tasks/" + tid + "/resubmit").contentType(MediaType.APPLICATION_JSON)
                .content(json.writeValueAsString(Map.of("name", "重提篡改", "detail", "x",
                        "startTime", "2031-04-01T00:00:00Z", "endTime", "2031-04-01T01:00:00Z")))).status()).isEqualTo(403);
        assertThat(callAs(b, post("/api/tasks/" + tid + "/terminate")).status()).isEqualTo(403);
        assertThat(callAs(b, post("/api/tasks/" + tid + "/handover-requests").contentType(MediaType.APPLICATION_JSON)
                .content("{\"targetResponsibleUserId\":" + b.id() + ",\"idempotencyKey\":\"" + uniq("k") + "\"}")).status())
                .isEqualTo(403);
        assertThat(callAs(b, put("/api/tasks/" + tid + "/pin").contentType(MediaType.APPLICATION_JSON)
                .content("{\"pinned\":true}")).status()).isEqualTo(403);
        UserFact founder = user(Role.FOUNDER);
        R tag = callAs(founder, post("/api/tags").contentType(MediaType.APPLICATION_JSON)
                .content(json.writeValueAsString(Map.of("content", uniq("标签"), "colorTagHex", "#FF0000"))));
        assertThat(tag.status()).isEqualTo(200);
        long tagId = tag.data().path("id").asLong();
        assertThat(callAs(b, put("/api/targets/TASK/" + tid + "/tags/" + tagId)).status()).isIn(403, 404);
        assertThat(callAs(b, delete("/api/targets/TASK/" + tid + "/tags/" + tagId)).status()).isIn(403, 404);
        assertThat(jdbc.queryForMap("select status,notification_revision from task where id=?", tid)).isEqualTo(before);
        assertThat(jdbc.queryForObject("select count(*) from business_audit_log where success=true and target_id=? and target_type='TASK'", Long.class, tid))
                .isEqualTo(auditBefore);
        assertThat(jdbc.queryForObject("select count(*) from task_pin where user_id=? and task_id=?", Integer.class, b.id(), tid)).isZero();
        assertThat(jdbc.queryForObject("select count(*) from task_version where task_id=?", Long.class, tid)).isEqualTo(versionsBefore);
        assertThat(jdbc.queryForList("select id,resolution_state,processed_by,processed_at,resolution_reason from notification where target_type='TASK' and target_id=? order by id", tid))
                .isEqualTo(notificationsBefore);
        assertThat(jdbc.queryForObject("select count(*) from tag_target where target_type='TASK' and target_id=?", Long.class, tid)).isEqualTo(tagRelationsBefore);
        R accept = callAs(lead, post("/api/tasks/" + tid + "/review").contentType(MediaType.APPLICATION_JSON)
                .content("{\"decision\":\"ACCEPT\"}"));
        assertThat(accept.status()).as(accept.text()).isEqualTo(200);
        assertThat(accept.data().path("status").asText()).isEqualTo("IN_PROGRESS");
        assertThat(jdbc.queryForObject("select status from task where id=?", String.class, tid)).isEqualTo("IN_PROGRESS");
        assertThat(jdbc.queryForObject("select count(*) from business_audit_log where success=true and target_id=? and target_type='TASK'", Long.class, tid))
                .isGreaterThan(auditBefore);
    }

    @Test
    @DisplayName("ACL-18 权限撤销后旧 ETag 不复用，客户接口无 304 合同")
    void acl18RevokedEtagCache() throws Exception {
        UserFact founder = user(Role.FOUNDER), a = user(Role.EMPLOYEE), b = user(Role.EMPLOYEE);
        String name = uniq("acl18客户");
        long cid = customerId(founder, name, "13900000018", "秘密地址acl18", "秘密备注acl18");
        grant(founder, cid, a.id(), true, true, true, true);
        long tid = taskId(b, uniq("acl18任务"), List.of(b.id(), a.id()));
        String notifTitle = uniq("acl18通知");
        long nid = insertNotification(a.id(), tid, b.id(), notifTitle);

        R taskList = callAs(a, get("/api/tasks").param("size", "20"));
        assertThat(taskList.status()).isEqualTo(200);
        String taskEtag = taskList.raw().getResponse().getHeader("ETag");
        assertThat(taskEtag).isNotBlank();
        R notifList = callAs(a, get("/api/notifications").param("size", "20"));
        assertThat(notifList.status()).isEqualTo(200);
        String notifEtag = notifList.raw().getResponse().getHeader("ETag");
        assertThat(notifEtag).isNotBlank();
        R customerGet = callAs(a, get("/api/customers/" + cid));
        assertThat(customerGet.status()).isEqualTo(200);
        assertThat(customerGet.raw().getResponse().getHeader("ETag")).isNull();
        R customerList = callAs(a, get("/api/customers").param("keyword", name));
        assertThat(customerList.status()).isEqualTo(200);
        assertThat(customerList.raw().getResponse().getHeader("ETag")).isNull();

        assertThat(callAs(founder, delete("/api/customers/" + cid + "/users/" + a.id())).status()).isEqualTo(200);
        assertThat(callAs(b, put("/api/tasks/" + tid + "/assignees").contentType(MediaType.APPLICATION_JSON)
                .content(json.writeValueAsString(new TaskAssigneesRequest(List.of(b.id()))))).status()).isEqualTo(200);
        assertThat(callAs(a, delete("/api/notifications/" + nid)).status()).isEqualTo(200);

        R taskAfter = callAs(a, get("/api/tasks").param("size", "20").header("If-None-Match", taskEtag));
        assertThat(taskAfter.status()).isIn(200, 401, 403);
        assertThat(containsId(taskAfter, tid)).isFalse();
        R notifAfter = callAs(a, get("/api/notifications").param("size", "20").header("If-None-Match", notifEtag));
        assertThat(notifAfter.status()).isIn(200, 401, 403);
        assertThat(notifAfter.text()).doesNotContain(notifTitle);
        R customerAfter = callAs(a, get("/api/customers/" + cid).header("If-None-Match", "*"));
        assertThat(customerAfter.status()).isIn(403, 404);
        assertNoBody(customerAfter, name, "13900000018", "秘密地址acl18", "秘密备注acl18");
        assertThat(customerAfter.raw().getResponse().getHeader("ETag")).isNull();
    }

    @Test
    @DisplayName("ACL-19 普通角色无法访问管理接口")
    void acl19AdminEndpointAccess() throws Exception {
        UserFact admin = user(Role.ADMIN), founder = user(Role.FOUNDER), emp = user(Role.EMPLOYEE), head = user(Role.DEPARTMENT_HEAD), lead = user(Role.TEAM_LEAD);
        UserFact target = user(Role.EMPLOYEE);
        String[] adminPaths = {
                "/api/audit-logs", "/api/admin/task-history",
                "/api/users/" + target.id() + "/employee-contracts"
        };
        R adminUsers = callAs(admin, get("/api/users").param("page", "0").param("size", "20"));
        assertThat(adminUsers.status()).isEqualTo(200);
        long adminUserTotal = adminUsers.data().path("total").asLong();
        long customersBefore = jdbc.queryForObject("select count(*) from customer", Long.class);
        for (UserFact actor : List.of(emp, head, lead)) {
            for (String path : adminPaths) {
                R r = callAs(actor, get(path));
                assertThat(r.status()).as(actor.role() + " GET " + path).isIn(401, 403);
                assertThat(r.text()).doesNotContain("initialPassword").doesNotContain("business_audit_log")
                        .doesNotContain("test-" + target.id());
            }
            // 人员查看权限矩阵为 mng，普通角色可按合同读取人员列表与同一计数
            R usersList = callAs(actor, get("/api/users").param("page", "0").param("size", "20"));
            assertThat(usersList.status()).as(actor.role() + " GET /api/users").isEqualTo(200);
            assertThat(usersList.data().path("items").isArray()).isTrue();
            assertThat(usersList.data().path("total").asLong()).isEqualTo(adminUserTotal);
            assertThat(usersList.text()).doesNotContain("initialPassword");
            String importName = uniq("acl19");
            String importBody = "{\"rows\":[{\"row\":2,\"sourceOrderAt\":1790814600000,\"customer\":{\"name\":\"" + importName + "\",\"benefitsReturnedAmount\":\"99.10\",\"activityParticipationCount\":7,\"noWinCount\":2}}]}";
            assertThat(callAs(actor, post("/api/customers/import/preview").contentType(MediaType.APPLICATION_JSON).content(importBody)).status())
                    .isEqualTo(403);
            assertThat(callAs(actor, post("/api/customers/import").contentType(MediaType.APPLICATION_JSON).content(importBody)).status())
                    .isEqualTo(403);
            assertThat(callAs(actor, put("/api/users/" + target.id()).contentType(MediaType.APPLICATION_JSON)
                    .content("{\"realName\":\"越权修改\"}")).status()).isIn(401, 403);
            assertThat(jdbc.queryForObject("select count(*) from business_audit_log where actor_user_id=? and success=true", Long.class, actor.id())).isZero();
        }
        assertThat(jdbc.queryForObject("select count(*) from customer", Long.class)).isEqualTo(customersBefore);
        assertThat(callAs(admin, get("/api/users")).status()).isEqualTo(200);
        assertThat(callAs(admin, get("/api/audit-logs")).status()).isEqualTo(200);
        assertThat(callAs(admin, get("/api/admin/task-history")).status()).isEqualTo(200);
        long before = jdbc.queryForObject("select count(*) from business_audit_log where actor_user_id=? and success=true", Long.class, emp.id());
        assertThat(before).isZero();
    }
}
