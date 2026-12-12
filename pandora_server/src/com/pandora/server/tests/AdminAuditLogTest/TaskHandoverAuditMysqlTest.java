package com.pandora.server.tests.AdminAuditLogTest;

import com.pandora.server.tests.integration.TaskPersonnelBusinessPathsMysqlTest;
import org.junit.jupiter.api.Test;
import java.util.List;
import java.util.Map;
import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;

/** 真实命令、事务及后台审计，含重试和权限失败。 */
class TaskHandoverAuditMysqlTest extends TaskPersonnelBusinessPathsMysqlTest {
    @Test void 人工交接动作准确留痕() throws Exception {
        beginTest(); World w=world(true);
        long task=createTask(w.employee(),"handover-audit",List.of(w.employee().id()));
        approveTaskForHandover(w, task);
        long versions=jdbc.queryForObject("select count(*) from task_version where task_id=?",Long.class,task);
        String path="/api/tasks/"+task+"/handover-requests";
        var payload=Map.of("targetResponsibleUserId",w.head().id(),"idempotencyKey","audit-"+task);
        var submitted=ok(post(path).header("Authorization",token(w.employee())),payload);
        long id=submitted.path("handoverRequest").path("id").asLong();
        ok(post(path).header("Authorization",token(w.employee())),payload);
        exchange(post(path+"/"+id+"/review"),token(w.head()),Map.of("decision","ACCEPT"),403);
        ok(post(path+"/"+id+"/review").header("Authorization",token(w.lead())),Map.of("decision","REJECT"));
        ok(post(path+"/"+id+"/review").header("Authorization",token(w.lead())),Map.of("decision","REJECT"));

        var rows=jdbc.queryForList("select actor_user_id, action_code, target_type, target_id, success, error_code, before_json, after_json from business_audit_log "
                + "where target_type='TASK' and target_id=? and action_code in ('TASK_HANDOVER_REQUEST','TASK_HANDOVER_REVIEW') order by id",task);
        assertThat(rows).hasSize(5);
        assertThat(rows.stream().map(r -> r.get("action_code")).toList()).containsExactly(
                "TASK_HANDOVER_REQUEST", "TASK_HANDOVER_REQUEST", "TASK_HANDOVER_REVIEW", "TASK_HANDOVER_REVIEW", "TASK_HANDOVER_REVIEW");
        for (int i : List.of(0,1,3,4)) assertThat(rows.get(i).get("success")).isIn(true,1,(byte)1);
        for(var row:rows) {
            assertThat(row.get("target_type")).isEqualTo("TASK");
            assertThat(((Number)row.get("target_id")).longValue()).isEqualTo(task);
            assertThat(row.toString()).doesNotContain("真实业务路径", "password", "idempotencyKey");
        }
        assertThat(((Number)rows.get(0).get("actor_user_id")).longValue()).isEqualTo(w.employee().id());
        assertThat(((Number)rows.get(1).get("actor_user_id")).longValue()).isEqualTo(w.employee().id());
        var requested=json.readTree(rows.get(0).get("after_json").toString());
        assertThat(requested.path("handoverId").asLong()).isEqualTo(id);
        assertThat(requested.path("targetResponsibleUserId").asLong()).isEqualTo(w.head().id());
        assertThat(rows.get(2).get("action_code")).isEqualTo("TASK_HANDOVER_REVIEW");
        assertThat(((Number)rows.get(2).get("actor_user_id")).longValue()).isEqualTo(w.head().id());
        assertThat(rows.get(2).get("success")).isIn(false,0,(byte)0);
        assertThat(rows.get(2).get("error_code")).isEqualTo("FORBIDDEN");
        assertThat(((Number)rows.get(3).get("actor_user_id")).longValue()).isEqualTo(w.lead().id());
        assertThat(((Number)rows.get(4).get("actor_user_id")).longValue()).isEqualTo(w.lead().id());
        var rejected=json.readTree(rows.get(3).get("after_json").toString());
        assertThat(rejected.path("handoverRequestId").asLong()).isEqualTo(id);
        assertThat(rejected.path("decision").asText()).isEqualTo("REJECT");
        assertThat(rows.toString()).doesNotContain("assigneeIds", "关联人名单", "changed");
        var failure=json.readTree(rows.get(2).get("before_json").toString());
        assertThat(failure.path("handoverRequestId").asLong()).isEqualTo(id);
        assertThat(failure.path("originalResponsibleUserId").asLong()).isEqualTo(w.employee().id());
        assertThat(failure.path("targetResponsibleUserId").asLong()).isEqualTo(w.head().id());
        assertThat(jdbc.queryForObject("select count(*) from task_version where task_id=?",Long.class,task)).isEqualTo(versions);
        assertThat(jdbc.queryForObject("select count(*) from business_audit_log where action_code='TASK_RESPONSIBLE_SUCCESSION' and target_id=?",Long.class,task)).isZero();
        var second=ok(post(path).header("Authorization",token(w.employee())),
                Map.of("targetResponsibleUserId",w.head().id(),"idempotencyKey","audit-second-"+task));
        long secondId=second.path("handoverRequest").path("id").asLong();
        ok(post(path+"/"+secondId+"/review").header("Authorization",token(w.lead())),Map.of("decision","ACCEPT"));
        assertThat(jdbc.queryForObject("select count(*) from task_version where task_id=?",Long.class,task)).isEqualTo(versions+1);
        assertThat(jdbc.queryForObject("select count(*) from business_audit_log where target_type='TASK' and target_id=? and action_code in ('TASK_HANDOVER_REQUEST','TASK_HANDOVER_REVIEW')",Long.class,task)).isEqualTo(7L);
        long validationTask=createTask(w.employee(),"handover-audit-validation",List.of(w.employee().id()));
        approveTaskForHandover(w, validationTask);
        String validationPath="/api/tasks/"+validationTask+"/handover-requests";
        exchange(post(validationPath),token(w.employee()),Map.of("targetResponsibleUserId",999999999L,"idempotencyKey","bad-target-"+validationTask),400);
        ok(post(validationPath).header("Authorization",token(w.employee())),Map.of("targetResponsibleUserId",w.head().id(),"idempotencyKey","conflict-"+validationTask));
        exchange(post(validationPath),token(w.employee()),Map.of("targetResponsibleUserId",w.lead().id(),"idempotencyKey","conflict-"+validationTask),409);
        assertThat(jdbc.queryForList("select error_code from business_audit_log where target_type='TASK' and target_id=? and action_code='TASK_HANDOVER_REQUEST' and success=0 order by id",
                String.class,validationTask)).containsExactly("VALIDATION_FAILED","STATE_CONFLICT");
    }
}
