package com.pandora.server.tests.TaskTest;

import com.pandora.server.tests.integration.TaskPersonnelBusinessPathsMysqlTest;
import org.junit.jupiter.api.Test;
import java.util.List;
import java.util.Map;
import java.util.concurrent.*;
import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import org.springframework.http.MediaType;

/** Real MySQL handover serialization and transactional failure boundaries. */
class TaskResponsibilityHandoverMysqlTest extends TaskPersonnelBusinessPathsMysqlTest {
    private record Setup(World world, long task, long request, String reviewer, String path) {}
    private Setup pending(String label) throws Exception {
        beginTest();
        World w = world(true);
        long task = createTask(w.employee(), label, List.of(w.employee().id()));
        String path = "/api/tasks/" + task + "/handover-requests";
        var response = ok(post(path).header("Authorization", token(w.employee())),
                Map.of("targetResponsibleUserId", w.head().id(), "idempotencyKey", "mysql-" + task));
        return new Setup(w, task, response.path("handoverRequest").path("id").asLong(), token(w.lead()), path);
    }
    private int accept(Setup f) throws Exception {
        return mvc.perform(post(f.path()+"/"+f.request()+"/review").header("Authorization", f.reviewer())
                .contentType(MediaType.APPLICATION_JSON).content("{\"decision\":\"ACCEPT\"}"))
                .andReturn().getResponse().getStatus();
    }
    private long count(String table, String field, long id) {
        return jdbc.queryForObject("select count(*) from " + table + " where " + field + "=?", Long.class, id);
    }

    @Test void 创建固定部门与负责人() throws Exception {
        Setup f = pending("fixed-department-after-transfer");
        var created = jdbc.queryForMap("select creator_id,department_id,responsible_user_id from task where id=?", f.task());
        assertThat(((Number) created.get("creator_id")).longValue()).isEqualTo(f.world().employee().id());
        assertThat(((Number) created.get("responsible_user_id")).longValue()).isEqualTo(f.world().employee().id());
        assertThat(((Number) created.get("department_id")).longValue()).isEqualTo(f.world().deptId());
        assertThat(accept(f)).isEqualTo(200);
        long destination = createDepartment("creator-moves");
        assignDepartment(f.world().employee(), destination);
        var after = jdbc.queryForMap("select creator_id,department_id,responsible_user_id from task where id=?", f.task());
        assertThat(((Number) after.get("creator_id")).longValue()).isEqualTo(f.world().employee().id());
        assertThat(((Number) after.get("department_id")).longValue()).isEqualTo(f.world().deptId());
        assertThat(((Number) after.get("responsible_user_id")).longValue()).isEqualTo(f.world().head().id());
    }

    @Test void 编辑不能改部门或负责人() throws Exception {
        Setup f = pending("reject-owner-fields");
        var before = jdbc.queryForMap("select * from task where id=?", f.task());
        var relations = jdbc.queryForList("select * from task_user where task_id=? order by id", f.task());
        for (String field : List.of("departmentId", "responsibleUserId", "creatorId")) {
            var payload = new java.util.LinkedHashMap<String,Object>();
            payload.put("name", "Attempted update"); payload.put("detail", "unchanged");
            payload.put("startTime", "2026-12-01T09:00:00+08:00"); payload.put("endTime", "2026-12-02T18:00:00+08:00");
            payload.put(field, f.world().head().id());
            assertThat(exchange(put("/api/tasks/"+f.task()), token(f.world().employee()), payload, 400)
                    .path("error").path("code").asText()).isEqualTo("VALIDATION_FAILED");
            assertThat(jdbc.queryForMap("select * from task where id=?", f.task())).isEqualTo(before);
            assertThat(jdbc.queryForList("select * from task_user where task_id=? order by id", f.task())).isEqualTo(relations);
        }
    }

    @Test void 人工交接只经专用审核流程() throws Exception {
        Setup f = pending("only-dedicated-handover");
        assertThat(jdbc.queryForObject("select responsible_user_id from task where id=?", Long.class, f.task()))
                .isEqualTo(f.world().employee().id());
        assertThat(jdbc.queryForObject("select status from task_handover_request where id=?", String.class, f.request()))
                .isEqualTo("PENDING");
        var payload = Map.of("name", "Attempted update", "detail", "unchanged", "startTime", "2026-12-01T09:00:00+08:00",
                "endTime", "2026-12-02T18:00:00+08:00", "responsibleUserId", f.world().head().id());
        assertThat(exchange(put("/api/tasks/"+f.task()), token(f.world().employee()), payload, 400)
                .path("error").path("code").asText()).isEqualTo("VALIDATION_FAILED");
        assertThat(jdbc.queryForObject("select responsible_user_id from task where id=?", Long.class, f.task()))
                .isEqualTo(f.world().employee().id());
    }
    @org.springframework.beans.factory.annotation.Autowired
    private com.pandora.server.services.NotificationModule.OrganizationResourceRepairPort taskRepair;
    @org.springframework.beans.factory.annotation.Autowired
    private com.pandora.server.repositories.UserDepartmentRepository.OrganizationWriteGuardRepository taskGuard;

    @Test void 申请待审不转移责任() throws Exception {
        beginTest(); World w=world(true);
        Person target=createPerson("handover-peer"); assignDepartment(target,w.deptId());
        long task=createTask(w.employee(),"pending-facts",List.of(w.employee().id()));
        var original=jdbc.queryForMap("select * from task where id=?",task);
        var associations=jdbc.queryForList("select * from task_user where task_id=? order by id",task);
        var tags=jdbc.queryForList("select * from tag_target where target_type='TASK' and target_id=? order by id",task);
        long versions=count("task_version","task_id",task);
        String path="/api/tasks/"+task+"/handover-requests";
        var submitted=ok(post(path).header("Authorization",token(w.employee())),Map.of("targetResponsibleUserId",target.id(),"idempotencyKey","pending-"+task));
        long request=submitted.path("handoverRequest").path("id").asLong();
        assertThat(request).isPositive();
        assertThat(jdbc.queryForObject("select status from task_handover_request where id=?",String.class,request)).isEqualTo("PENDING");
        assertThat(jdbc.queryForObject("select count(*) from notification where handover_request_id=? and event_type='TASK_HANDOVER_REQUESTED'",Long.class,request)).isEqualTo(1);
        assertThat(jdbc.queryForMap("select * from task where id=?",task)).isEqualTo(original);
        assertThat(jdbc.queryForList("select * from task_user where task_id=? order by id",task)).isEqualTo(associations);
        assertThat(jdbc.queryForList("select * from tag_target where target_type='TASK' and target_id=? order by id",task)).isEqualTo(tags);
        assertThat(count("task_version","task_id",task)).isEqualTo(versions);
        assertThat(mvc.perform(get("/api/tasks/"+task).header("Authorization",token(target))).andReturn().getResponse().getStatus()).isEqualTo(403);
        assertThat(mvc.perform(put("/api/tasks/"+task).header("Authorization",token(target)).contentType(MediaType.APPLICATION_JSON)
                .content(json.writeValueAsString(Map.of("name","not allowed","detail","not allowed",
                        "startTime","2026-12-01T09:00:00+08:00","endTime","2026-12-02T18:00:00+08:00"))))
                .andReturn().getResponse().getStatus()).isEqualTo(403);

        long failedTask=createTask(w.employee(),"handover-request-rollback",List.of(w.employee().id()));
        var failedBefore=jdbc.queryForMap("select * from task where id=?",failedTask);
        long failedVersions=count("task_version","task_id",failedTask);
        long failedEvents=count("notification","target_id",failedTask);
        try {
            jdbc.execute("CREATE TRIGGER handover_request_failure BEFORE INSERT ON notification FOR EACH ROW SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='injected request notification failure'");
            int status=mvc.perform(post("/api/tasks/"+failedTask+"/handover-requests").header("Authorization",token(w.employee()))
                    .contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsString(Map.of("targetResponsibleUserId",target.id(),"idempotencyKey","failed-"+failedTask))))
                    .andReturn().getResponse().getStatus();
            assertThat(status).isGreaterThanOrEqualTo(500);
        } finally { jdbc.execute("DROP TRIGGER IF EXISTS handover_request_failure"); }
        assertThat(jdbc.queryForMap("select * from task where id=?",failedTask)).isEqualTo(failedBefore);
        assertThat(count("task_handover_request","task_id",failedTask)).isZero();
        assertThat(count("task_version","task_id",failedTask)).isEqualTo(failedVersions);
        assertThat(count("notification","target_id",failedTask)).isEqualTo(failedEvents);
    }

    @Test void 审核通过才更换负责人() throws Exception {
        Setup f=pending("handover-approved-facts");
        var before=jdbc.queryForMap("select * from task where id=?",f.task());
        var associations=jdbc.queryForList("select * from task_user where task_id=? order by id",f.task());
        var tags=jdbc.queryForList("select * from tag_target where target_type='TASK' and target_id=? order by id",f.task());
        long originalRequest=((Number)before.get("active_request_notification_id")).longValue();
        long versions=count("task_version","task_id",f.task());
        assertThat(accept(f)).isEqualTo(200);
        var after=jdbc.queryForMap("select * from task where id=?",f.task());
        assertThat(((Number)after.remove("responsible_user_id")).longValue()).isEqualTo(f.world().head().id());
        before.remove("responsible_user_id"); assertThat(after).isEqualTo(before);
        assertThat(jdbc.queryForList("select * from task_user where task_id=? order by id",f.task())).isEqualTo(associations);
        assertThat(jdbc.queryForList("select * from tag_target where target_type='TASK' and target_id=? order by id",f.task())).isEqualTo(tags);
        assertThat(mvc.perform(get("/api/tasks/"+f.task()).header("Authorization",token(f.world().head()))).andReturn().getResponse().getStatus()).isEqualTo(200);
        long founderId=jdbc.queryForObject("select user_id from app_user where username='bp_path_founder'",Long.class);
        assertThat(jdbc.queryForObject("select count(*) from notification_user where notification_id=? and user_id=? and deleted_at is null",Long.class,originalRequest,founderId)).isEqualTo(1);
        assertThat(jdbc.queryForObject("select status from task_handover_request where id=?",String.class,f.request())).isEqualTo("APPROVED");
        assertThat(count("task_version","task_id",f.task())).isEqualTo(versions+1);
        assertThat(jdbc.queryForObject("select count(*) from business_audit_log where target_id=? and action_code='TASK_HANDOVER_REVIEW' and success=1",Long.class,f.task())).isEqualTo(1);
        String oldOwner=token(f.world().employee());
        assertThat(mvc.perform(get("/api/tasks/"+f.task()).header("Authorization",oldOwner)).andReturn().getResponse().getStatus()).isEqualTo(200);
        exchange(put("/api/tasks/"+f.task()),oldOwner,Map.of("name","旧负责人不能编辑","detail","只读",
                "startTime","2026-12-01T09:00:00+08:00","endTime","2026-12-02T18:00:00+08:00"),403);
        exchange(post("/api/tasks/"+f.task()+"/resubmit"),oldOwner,Map.of("name","不能重提","detail","只读",
                "startTime","2026-12-01T09:00:00+08:00","endTime","2026-12-02T18:00:00+08:00"),403);
        exchange(post("/api/tasks/"+f.task()+"/terminate"),oldOwner,null,403);
    }

    @Test void 审核未通过相当于没有申请() throws Exception {
        Setup f=pending("handover-rejected-facts");
        var before=jdbc.queryForMap("select * from task where id=?",f.task());
        long versions=count("task_version","task_id",f.task());
        long events=count("notification","target_id",f.task());
        var response=ok(post(f.path()+"/"+f.request()+"/review").header("Authorization",f.reviewer()),Map.of("decision","REJECT"));
        assertThat(response.path("handoverRequest").isNull()).isTrue();
        assertThat(jdbc.queryForMap("select * from task where id=?",f.task())).isEqualTo(before);
        assertThat(count("task_version","task_id",f.task())).isEqualTo(versions);
        assertThat(count("notification","target_id",f.task())).isEqualTo(events);
        assertThat(jdbc.queryForObject("select status from task_handover_request where id=?",String.class,f.request())).isEqualTo("REJECTED");
        assertThat(jdbc.queryForObject("select count(*) from business_audit_log where target_id=? and action_code='TASK_HANDOVER_REVIEW' and success=1",Long.class,f.task())).isEqualTo(1);
        var again=ok(post(f.path()).header("Authorization",token(f.world().employee())),Map.of("targetResponsibleUserId",f.world().head().id(),"idempotencyKey","retry-new-"+f.task()));
        assertThat(again.path("handoverRequest").path("id").asLong()).isNotEqualTo(f.request());
    }

    @Test void 已完成或归档禁止交接() throws Exception {
        Setup f=pending("handover-closed-archive");
        ok(post("/api/tasks/"+f.task()+"/review").header("Authorization",f.reviewer()),Map.of("decision","ACCEPT"));
        ok(post("/api/tasks/"+f.task()+"/terminate").header("Authorization",token(f.world().employee())),null);
        ok(post("/api/tasks/"+f.task()+"/review").header("Authorization",f.reviewer()),Map.of("decision","ACCEPT"));
        String payload=json.writeValueAsString(Map.of("targetResponsibleUserId",f.world().head().id(),"idempotencyKey","closed-"+f.task()));
        assertThat(mvc.perform(post(f.path()).header("Authorization",token(f.world().employee())).contentType(MediaType.APPLICATION_JSON).content(payload))
                .andReturn().getResponse().getStatus()).isEqualTo(409);
        assertThat(jdbc.queryForObject("select status from task_handover_request where id=?",String.class,f.request())).isEqualTo("INVALIDATED");
        assertThat(accept(f)).isEqualTo(409);
        ok(delete("/api/departments/"+f.world().deptId()).header("Authorization",admin),null);
        assertThat(accept(f)).isEqualTo(404);
        assertThat(mvc.perform(post(f.path()).header("Authorization",admin).contentType(MediaType.APPLICATION_JSON).content(payload))
                .andReturn().getResponse().getStatus()).isEqualTo(404);
        assertThat(jdbc.queryForObject("select responsible_user_id from task where id=?",Long.class,f.task())).isEqualTo(f.world().employee().id());
    }
    @Test void 申请资格与审核人重判() throws Exception {
        beginTest();
        World w=world(true);
        long task=createTask(w.employee(),"handover-invalid-target",List.of(w.employee().id()));
        String path="/api/tasks/"+task+"/handover-requests";
        var submitted=ok(post(path).header("Authorization",token(w.employee())),Map.of("targetResponsibleUserId",w.lead().id(),"idempotencyKey","invalid-target-"+task));
        long id=submitted.path("handoverRequest").path("id").asLong();
        String oldReviewer=token(w.lead());
        ok(post("/api/users/"+w.lead().id()+"/disable").header("Authorization",admin),null);
        assertThat(mvc.perform(post(path+"/"+id+"/review").header("Authorization",oldReviewer)
                .contentType(MediaType.APPLICATION_JSON).content("{\"decision\":\"ACCEPT\"}"))
                .andReturn().getResponse().getStatus()).isIn(401,403);
        String newReviewer=token(w.head());
        assertThat(mvc.perform(post(path+"/"+id+"/review").header("Authorization",newReviewer)
                .contentType(MediaType.APPLICATION_JSON).content("{\"decision\":\"ACCEPT\"}"))
                .andReturn().getResponse().getStatus()).isEqualTo(409);
        assertThat(jdbc.queryForObject("select responsible_user_id from task where id=?",Long.class,task)).isEqualTo(w.employee().id());
        ok(post(path+"/"+id+"/review").header("Authorization",newReviewer),Map.of("decision","REJECT"));
        assertThat(jdbc.queryForObject("select status from task_handover_request where id=?",String.class,id)).isEqualTo("REJECTED");
    }
    @Test void 自动修正后旧交接不能覆盖() throws Exception {
        Setup f=pending("handover-legacy-succession");
        long actor=jdbc.queryForObject("select user_id from app_user where username='root'",Long.class);
        new org.springframework.transaction.support.TransactionTemplate(transactions).executeWithoutResult(status -> {
            taskGuard.lock();
            jdbc.update("update app_user set status='DISABLED' where user_id=?",f.world().employee().id());
            taskRepair.repair(new com.pandora.server.services.NotificationModule.OrganizationResourceRepairPort.Change(
                    actor,java.util.Set.of(f.world().employee().id()),java.util.Set.of(),java.util.Set.of()));
        });
        assertThat(jdbc.queryForObject("select responsible_user_id from task where id=?",Long.class,f.task())).isEqualTo(f.world().head().id());
        assertThat(jdbc.queryForObject("select status from task_handover_request where id=?",String.class,f.request())).isEqualTo("INVALIDATED");
        assertThat(accept(f)).isIn(403,409);
        long oldEvent=jdbc.queryForObject("select id from notification where handover_request_id=?",Long.class,f.request());
        var oldRelations=jdbc.queryForList("select * from notification_user where notification_id=? order by id",oldEvent);
        for (var filter : List.of("ALL","UNREAD","PENDING")) {
            var page=ok(get("/api/notifications?filter="+filter+"&size=100").header("Authorization",token(f.world().lead())),null);
            for(var item:page.path("items")) assertThat(item.path("id").asLong()).isNotEqualTo(oldEvent);
        }
        exchange(get("/api/notifications/"+oldEvent),token(f.world().lead()),null,403);
        assertThat(jdbc.queryForList("select * from notification_user where notification_id=? order by id",oldEvent)).isEqualTo(oldRelations);
        assertThat(jdbc.queryForObject("select responsible_user_id from task where id=?",Long.class,f.task())).isEqualTo(f.world().head().id());
        var newRequest=ok(post(f.path()).header("Authorization",token(f.world().head())),
                Map.of("targetResponsibleUserId",f.world().lead().id(),"idempotencyKey","successor-"+f.task()));
        assertThat(newRequest.path("handoverRequest").path("id").asLong()).isNotEqualTo(f.request());
    }    @Test void 交接目标必须属于任务部门() throws Exception {
        beginTest();
        World w=world(true);
        Person target=createPerson("handover-target");
        long otherDepartment=createDepartment("handover-other");
        assignDepartment(target,otherDepartment);
        long task=createTask(w.employee(),"handover-department-rule",List.of(w.employee().id()));
        String path="/api/tasks/"+task+"/handover-requests";
        long adminId=jdbc.queryForObject("select user_id from app_user where username='root'",Long.class);
        long founderId=jdbc.queryForObject("select user_id from app_user where username='bp_path_founder'",Long.class);
        Person pooled=createPerson("handover-pooled");
        Person departed=createPerson("handover-departed");
        ok(post("/api/users/"+departed.id()+"/disable").header("Authorization",admin),null);
        for (long invalid : new long[]{target.id(),adminId,founderId,pooled.id(),departed.id()}) {
            int status=mvc.perform(post(path).header("Authorization",token(w.employee())).contentType(MediaType.APPLICATION_JSON)
                    .content(json.writeValueAsString(Map.of("targetResponsibleUserId",invalid,"idempotencyKey","invalid-"+invalid+"-"+task))))
                    .andReturn().getResponse().getStatus();
            assertThat(status).isEqualTo(400);
        }
        assertThat(count("task_handover_request","task_id",task)).isZero();
        assignDepartment(target,w.deptId());
        var request=ok(post(path).header("Authorization",token(w.employee())),
                Map.of("targetResponsibleUserId",target.id(),"idempotencyKey","moving-"+task));
        long id=request.path("handoverRequest").path("id").asLong();
        assignDepartment(target,otherDepartment);
        int accept=mvc.perform(post(path+"/"+id+"/review").header("Authorization",token(w.lead()))
                .contentType(MediaType.APPLICATION_JSON).content("{\"decision\":\"ACCEPT\"}"))
                .andReturn().getResponse().getStatus();
        assertThat(accept).isEqualTo(409);
        assertThat(jdbc.queryForObject("select responsible_user_id from task where id=?",Long.class,task)).isEqualTo(w.employee().id());
        ok(post(path+"/"+id+"/review").header("Authorization",token(w.lead())),Map.of("decision","REJECT"));
        assertThat(jdbc.queryForObject("select status from task_handover_request where id=?",String.class,id)).isEqualTo("REJECTED");
    }    @Test void 提名人与审核人不是权限旁路() throws Exception {
        Setup f = pending("handover-permission");
        long versions=count("task_version","task_id",f.task());
        long events=count("notification","target_id",f.task());
        int unauthorizedReview=mvc.perform(post(f.path()+"/"+f.request()+"/review").header("Authorization",token(f.world().head()))
                .contentType(MediaType.APPLICATION_JSON).content("{\"decision\":\"ACCEPT\"}"))
                .andReturn().getResponse().getStatus();
        assertThat(unauthorizedReview).isEqualTo(403);
        int unauthorizedSubmit=mvc.perform(post(f.path()).header("Authorization",admin)
                .contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsString(Map.of(
                        "targetResponsibleUserId",f.world().head().id(),"idempotencyKey","unauthorized-"+f.task()))))
                .andReturn().getResponse().getStatus();
        assertThat(unauthorizedSubmit).isEqualTo(403);
        int invalidTarget=mvc.perform(post(f.path()).header("Authorization",token(f.world().employee()))
                .contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsString(Map.of(
                        "targetResponsibleUserId",999999999L,"idempotencyKey","invalid-"+f.task()))))
                .andReturn().getResponse().getStatus();
        assertThat(invalidTarget).isEqualTo(400);
        assertThat(jdbc.queryForObject("select responsible_user_id from task where id=?",Long.class,f.task())).isEqualTo(f.world().employee().id());
        assertThat(count("task_handover_request","task_id",f.task())).isEqualTo(1);
        assertThat(count("task_version","task_id",f.task())).isEqualTo(versions);
        assertThat(count("notification","target_id",f.task())).isEqualTo(events);
    }
    @Test void 重复申请与重复处理() throws Exception {
        Setup f = pending("handover-idempotency");
        long versions=count("task_version","task_id",f.task());
        long events=count("notification","target_id",f.task());
        var body=Map.of("targetResponsibleUserId",f.world().head().id(),"idempotencyKey","mysql-"+f.task());
        var retry=ok(post(f.path()).header("Authorization",token(f.world().employee())),body);
        assertThat(retry.path("handoverRequest").path("id").asLong()).isEqualTo(f.request());
        assertThat(count("task_handover_request","task_id",f.task())).isEqualTo(1);
        assertThat(count("task_version","task_id",f.task())).isEqualTo(versions);
        assertThat(count("notification","target_id",f.task())).isEqualTo(events);
        int different=mvc.perform(post(f.path()).header("Authorization",token(f.world().employee()))
                .contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsString(Map.of(
                        "targetResponsibleUserId",f.world().lead().id(),"idempotencyKey","mysql-"+f.task()))))
                .andReturn().getResponse().getStatus();
        assertThat(different).isEqualTo(409);
        exchange(post(f.path()),token(f.world().employee()),Map.of(
                "targetResponsibleUserId",f.world().lead().id(),"idempotencyKey","second-pending-"+f.task()),409);
        assertThat(accept(f)).isEqualTo(200);
        assertThat(accept(f)).isEqualTo(200);
        assertThat(count("task_version","task_id",f.task())).isEqualTo(versions+1);
        assertThat(count("notification","target_id",f.task())).isEqualTo(events);
        assertThat(ok(get("/api/tasks/"+f.task()).header("Authorization",token(f.world().employee())),null)
                .path("handoverRequest").isNull()).isTrue();
        int opposite=mvc.perform(post(f.path()+"/"+f.request()+"/review").header("Authorization",f.reviewer())
                .contentType(MediaType.APPLICATION_JSON).content("{\"decision\":\"REJECT\"}"))
                .andReturn().getResponse().getStatus();
        assertThat(opposite).isEqualTo(409);
        assertThat(jdbc.queryForObject("select count(*) from business_audit_log where target_type='TASK' and target_id=? and action_code in ('TASK_HANDOVER_REQUEST','TASK_HANDOVER_REVIEW')",
                Long.class,f.task())).isEqualTo(7);
        ok(put("/api/tasks/"+f.task()+"/assignees").header("Authorization",token(f.world().head())),Map.of("userIds",List.of()));
        exchange(post(f.path()),token(f.world().employee()),body,403);
        assertThat(jdbc.queryForObject("select responsible_user_id from task where id=?",Long.class,f.task())).isEqualTo(f.world().head().id());
    }
    @Test void 待验收交接不改变验收() throws Exception {
        Setup f = pending("handover-pending-completion");
        ok(post("/api/tasks/"+f.task()+"/review").header("Authorization",f.reviewer()),Map.of("decision","ACCEPT"));
        ok(post("/api/tasks/"+f.task()+"/terminate").header("Authorization",token(f.world().employee())),null);
        var before=jdbc.queryForMap("select notification_revision,active_request_notification_id from task where id=?",f.task());
        assertThat(accept(f)).isEqualTo(200);
        var after=jdbc.queryForMap("select status,completed_time,responsible_user_id,notification_revision,active_request_notification_id from task where id=?",f.task());
        assertThat(after.get("status")).isEqualTo("TO_BE_CLOSED");
        assertThat(after.get("completed_time")).isNull();
        assertThat(((Number)after.get("responsible_user_id")).longValue()).isEqualTo(f.world().head().id());
        assertThat(after.get("notification_revision")).isEqualTo(before.get("notification_revision"));
        assertThat(after.get("active_request_notification_id")).isEqualTo(before.get("active_request_notification_id"));
        long founder=jdbc.queryForObject("select user_id from app_user where username='bp_path_founder'",Long.class);
        assertThat(jdbc.queryForObject("select count(*) from notification_user where notification_id=? and user_id=?",
                Long.class,before.get("active_request_notification_id"),founder)).isEqualTo(1);
        assertThat(jdbc.queryForObject("select resolution_state from notification where id=?",String.class,
                before.get("active_request_notification_id"))).isEqualTo("OPEN");
        String newOwner=token(f.world().head());
        exchange(put("/api/tasks/"+f.task()),newOwner,Map.of("name","not editable","detail","unchanged",
                "startTime","2026-12-01T09:00:00+08:00","endTime","2026-12-02T18:00:00+08:00"),409);
        exchange(put("/api/tasks/"+f.task()+"/assignees"),newOwner,Map.of("userIds",List.of()),409);
    }    @Test void 完成或归档与接受并发() throws Exception {
        Setup f = pending("handover-close-race");
        ok(post("/api/tasks/"+f.task()+"/review").header("Authorization", f.reviewer()), Map.of("decision","ACCEPT"));
        ok(post("/api/tasks/"+f.task()+"/terminate").header("Authorization", token(f.world().employee())), null);
        var latch = new CountDownLatch(1);
        var pool = Executors.newFixedThreadPool(2);
        try {
            var handover = pool.submit(() -> { latch.await(); return accept(f); });
            var completion = pool.submit(() -> { latch.await(); return mvc.perform(post("/api/tasks/"+f.task()+"/review")
                    .header("Authorization",f.reviewer()).contentType(MediaType.APPLICATION_JSON)
                    .content("{\"decision\":\"ACCEPT\"}")).andReturn().getResponse().getStatus(); });
            latch.countDown();
            int h=handover.get(30,TimeUnit.SECONDS), c=completion.get(30,TimeUnit.SECONDS);
            assertThat(h).isIn(200, 403, 409);
            assertThat(c).isIn(200, 403, 409);
            assertThat(h == 200 || c == 200).isTrue();
            var row=jdbc.queryForMap("select status,responsible_user_id from task where id=?",f.task());
            assertThat(((Number)row.get("responsible_user_id")).longValue())
                    .isEqualTo(h == 200 ? f.world().head().id() : f.world().employee().id());
            assertThat(row.get("status")).isEqualTo(c == 200 ? "CLOSED" : "TO_BE_CLOSED");
            String requestState=jdbc.queryForObject("select status from task_handover_request where id=?",String.class,f.request());
            assertThat(requestState).isEqualTo(h == 200 ? "APPROVED" : "INVALIDATED");
        } finally { pool.shutdownNow(); }

        Setup archived = pending("handover-archive-race");
        long notifications = count("notification", "target_id", archived.task());
        var latch2 = new CountDownLatch(1);
        var pool2 = Executors.newFixedThreadPool(2);
        try {
            var handover = pool2.submit(() -> { latch2.await(); return accept(archived); });
            var archive = pool2.submit(() -> { latch2.await(); return mvc.perform(delete("/api/departments/"+archived.world().deptId())
                    .header("Authorization",admin)).andReturn().getResponse().getStatus(); });
            latch2.countDown();
            int h=handover.get(30,TimeUnit.SECONDS), a=archive.get(30,TimeUnit.SECONDS);
            assertThat(a).isEqualTo(200);
            assertThat(h).isIn(200,404,409);
            assertThat(count("notification","target_id",archived.task())).isEqualTo(notifications);
            String requestState=jdbc.queryForObject("select status from task_handover_request where id=?",String.class,archived.request());
            assertThat(requestState).isEqualTo(h==200 ? "APPROVED" : "PENDING");
            long responsible=jdbc.queryForObject("select responsible_user_id from task where id=?",Long.class,archived.task());
            assertThat(responsible).isEqualTo(h==200 ? archived.world().head().id() : archived.world().employee().id());
        } finally { pool2.shutdownNow(); }
    }
    @Test void 部分失败整体回滚() throws Exception {
        for (String target : List.of("version", "notification", "audit")) {
            Setup f = pending("handover-failure-" + target);
            long versions=count("task_version","task_id",f.task());
            long events=count("notification","target_id",f.task());
            long audits=jdbc.queryForObject("select count(*) from business_audit_log where target_id=? and action_code='TASK_HANDOVER_REVIEW' and success=1", Long.class, f.task());
            String trigger="handover_test_failure";
            String table=target.equals("version") ? "task_version" : target.equals("notification") ? "notification" : "business_audit_log";
            String operation=target.equals("notification") ? "UPDATE" : "INSERT";
            try {
                jdbc.execute("CREATE TRIGGER "+trigger+" BEFORE "+operation+" ON "+table+" FOR EACH ROW SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'injected handover failure'");
                assertThat(accept(f)).isGreaterThanOrEqualTo(500);
            } finally { jdbc.execute("DROP TRIGGER IF EXISTS "+trigger); }
            assertThat(jdbc.queryForObject("select responsible_user_id from task where id=?",Long.class,f.task())).isEqualTo(f.world().employee().id());
            assertThat(jdbc.queryForObject("select status from task_handover_request where id=?",String.class,f.request())).isEqualTo("PENDING");
            assertThat(count("task_version","task_id",f.task())).isEqualTo(versions);
            assertThat(count("notification","target_id",f.task())).isEqualTo(events);
            assertThat(jdbc.queryForObject("select resolution_state from notification where handover_request_id=?",String.class,f.request())).isEqualTo("OPEN");
            assertThat(jdbc.queryForObject("select count(*) from business_audit_log where target_id=? and action_code='TASK_HANDOVER_REVIEW' and success=1", Long.class, f.task())).isEqualTo(audits);
        }
    }

    @Test void 修正与接任人离职并发不遗留无效负责人() throws Exception {
        Setup f=pending("repair-depart-race");
        jdbc.update("update app_user set status='DISABLED' where user_id=?",f.world().employee().id());
        long actor=jdbc.queryForObject("select user_id from app_user where username='root'",Long.class);
        long versions=count("task_version","task_id",f.task());
        var start=new CountDownLatch(1);
        var pool=Executors.newFixedThreadPool(2);
        try {
            var repair=pool.submit(()->{start.await();
                new org.springframework.transaction.support.TransactionTemplate(transactions).executeWithoutResult(status->{
                    taskGuard.lock();
                    taskRepair.repair(new com.pandora.server.services.NotificationModule.OrganizationResourceRepairPort.Change(
                            actor,java.util.Set.of(f.world().employee().id()),java.util.Set.of(),java.util.Set.of()));
                }); return true;
            });
            var depart=pool.submit(()->{start.await();return mvc.perform(post("/api/users/"+f.world().head().id()+"/disable")
                    .header("Authorization",admin)).andReturn().getResponse().getStatus();});
            start.countDown();
            assertThat(repair.get(30,TimeUnit.SECONDS)).isTrue();
            int departed=depart.get(30,TimeUnit.SECONDS);
            assertThat(departed).isIn(200,409);
            long founderId=jdbc.queryForObject("select user_id from app_user where username='bp_path_founder'",Long.class);
            assertThat(jdbc.queryForObject("select responsible_user_id from task where id=?",Long.class,f.task()))
                    .isEqualTo(departed==200?founderId:f.world().head().id());
            assertThat(jdbc.queryForObject("select status from app_user where user_id=(select responsible_user_id from task where id=?)",String.class,f.task())).isEqualTo("ENABLED");
            assertThat(count("task_version","task_id",f.task())).isEqualTo(versions+1);
            assertThat(jdbc.queryForObject("select status from task_handover_request where id=?",String.class,f.request())).isEqualTo("INVALIDATED");
        } finally { pool.shutdownNow(); }
    }

    @Test void 日志人事变化不串入同号任务() throws Exception {
        Setup f=pending("journal-task-same-id");
        Person journalOwner=createPerson("journal-only-owner");
        assignDepartment(journalOwner,f.world().deptId());
        assertThat(jdbc.queryForObject("select count(*) from journal where id=?",Long.class,f.task())).isZero();
        jdbc.update("insert into journal(id,creator_id,business_date,content,disabled) values(?,?,current_date,'客户回访记录',false)",f.task(),journalOwner.id());
        ok(post("/api/comments").header("Authorization",token(f.world().head())),
                Map.of("targetType","JOURNAL","targetId",f.task(),"comment","请核对回访结果"));
        var before=jdbc.queryForMap("select * from task where id=?",f.task());
        var associations=jdbc.queryForList("select * from task_user where task_id=? order by id",f.task());
        var events=jdbc.queryForList("select * from notification where target_type='TASK' and target_id=? order by id",f.task());
        long versions=count("task_version","task_id",f.task());
        long other=createDepartment("journal-owner-moves");
        assignDepartment(journalOwner,other);
        assertThat(jdbc.queryForMap("select * from task where id=?",f.task())).isEqualTo(before);
        assertThat(jdbc.queryForList("select * from task_user where task_id=? order by id",f.task())).isEqualTo(associations);
        assertThat(jdbc.queryForList("select * from notification where target_type='TASK' and target_id=? order by id",f.task())).isEqualTo(events);
        assertThat(count("task_version","task_id",f.task())).isEqualTo(versions);
        long journalNotice=jdbc.queryForObject("select id from notification where target_type='JOURNAL' and target_id=?",Long.class,f.task());
        exchange(get("/api/notifications/"+journalNotice),token(f.world().head()),null,403);
        ok(get("/api/notifications/"+journalNotice).header("Authorization",token(journalOwner)),null);
    }
}
