package com.pandora.server.tests.TaskHistoryTest;

import com.pandora.server.tests.integration.TaskPersonnelBusinessPathsMysqlTest;
import org.junit.jupiter.api.Test;
import java.util.List;
import java.util.Map;
import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;

/** Real MySQL history must record responsibility changes without restoring old ownership. */
class TaskHandoverHistoryMysqlTest extends TaskPersonnelBusinessPathsMysqlTest {
    @Test void 通过记录一次真实变更() throws Exception { exerciseHistory(); }
    @Test void 未通过只留下后台记录() throws Exception { exerciseHistory(); }
    @Test void 恢复旧版本不恢复旧责任() throws Exception { exerciseHistory(); }
    private void exerciseHistory() throws Exception {
        beginTest();
        World w=world(true);
        long task=createTask(w.employee(),"handover-history",List.of(w.employee().id()));
        approveTaskForHandover(w, task);
        long root=jdbc.queryForObject("select user_id from app_user where username='root'",Long.class);
        String path="/api/tasks/"+task+"/handover-requests";
        long source=jdbc.queryForObject("select id from task_version where task_id=? order by version_no limit 1",Long.class,task);
        long initial=jdbc.queryForObject("select count(*) from task_version where task_id=?",Long.class,task);
        String originalSnapshot=jdbc.queryForObject("select snapshot_json from task_version where id=?",String.class,source);
        var originalTask=jdbc.queryForMap("select * from task where id=?",task);
        var first=ok(post(path).header("Authorization",token(w.employee())),Map.of("targetResponsibleUserId",w.head().id(),"idempotencyKey","history-first-"+task));
        long firstId=first.path("handoverRequest").path("id").asLong();
        ok(post(path+"/"+firstId+"/review").header("Authorization",token(w.lead())),Map.of("decision","REJECT"));
        ok(post(path+"/"+firstId+"/review").header("Authorization",token(w.lead())),Map.of("decision","REJECT"));
        assertThat(jdbc.queryForObject("select count(*) from task_version where task_id=?",Long.class,task)).isEqualTo(initial);
        assertThat(jdbc.queryForMap("select * from task where id=?",task)).isEqualTo(originalTask);
        assertThat(jdbc.queryForObject("select status from task_handover_request where id=?",String.class,firstId)).isEqualTo("REJECTED");
        assertThat(jdbc.queryForObject("select processed_by from notification where handover_request_id=?",Long.class,firstId)).isEqualTo(w.lead().id());
        assertThat(jdbc.queryForObject("select resolution_state from notification where handover_request_id=?",String.class,firstId)).isEqualTo("REJECTED");
        var second=ok(post(path).header("Authorization",token(w.employee())),Map.of("targetResponsibleUserId",w.head().id(),"idempotencyKey","history-second-"+task));
        long secondId=second.path("handoverRequest").path("id").asLong();
        ok(post(path+"/"+secondId+"/review").header("Authorization",token(w.lead())),Map.of("decision","ACCEPT"));
        ok(post(path+"/"+secondId+"/review").header("Authorization",token(w.lead())),Map.of("decision","ACCEPT"));
        assertThat(jdbc.queryForObject("select count(*) from task_version where task_id=?",Long.class,task)).isEqualTo(initial+1);
        assertThat(jdbc.queryForObject("select actor_user_id from task_version where task_id=? order by version_no desc limit 1",Long.class,task)).isEqualTo(w.lead().id());
        String approvedSnapshot=jdbc.queryForObject("select snapshot_json from task_version where task_id=? order by version_no desc limit 1",String.class,task);
        assertThat(json.readTree(approvedSnapshot).path("responsibleUserId").asLong()).isEqualTo(w.head().id());
        assertThat(jdbc.queryForObject("select snapshot_json from task_version where id=?",String.class,source)).isEqualTo(originalSnapshot);
        // 模拟历史遗留的管理员责任，以合法身份验证恢复不会覆盖当前负责人。
        jdbc.update("update task set responsible_user_id=? where id=?",root,task);
        var detail=ok(get("/api/admin/task-history/"+task+"/versions/"+source).header("Authorization",admin),null);
        assertThat(detail.path("snapshot").path("responsibleUserId").asLong()).isEqualTo(w.employee().id());
        assertThat(detail.path("canRestore").asBoolean()).isTrue();
        String originalName=detail.path("snapshot").path("name").asText();
        ok(put("/api/tasks/"+task).header("Authorization",admin),
                Map.of("name","history-changed-"+task,"detail","changed",
                        "startTime","2026-12-01T09:00:00+08:00","endTime","2026-12-02T18:00:00+08:00"));
        detail=ok(get("/api/admin/task-history/"+task+"/versions/"+source).header("Authorization",admin),null);
        var handoverFacts=jdbc.queryForList("select * from task_handover_request where task_id=? order by id",task);
        var decisions=jdbc.queryForList("select id,resolution_state,processed_by,processed_at from notification where handover_request_id is not null and target_id=? order by id",task);
        ok(post("/api/admin/task-history/"+task+"/restore").header("Authorization",admin),
                Map.of("versionId",source,"expectedToken",detail.path("currentToken").asText(),"restoreAssignees",false,"restoreTags",false));
        assertThat(jdbc.queryForObject("select responsible_user_id from task where id=?",Long.class,task)).isEqualTo(root);
        assertThat(jdbc.queryForObject("select name from task where id=?",String.class,task)).isEqualTo(originalName);
        assertThat(jdbc.queryForObject("select count(*) from task_version where task_id=?",Long.class,task)).isEqualTo(initial+3);
        assertThat(jdbc.queryForList("select * from task_handover_request where task_id=? order by id",task)).isEqualTo(handoverFacts);
        assertThat(jdbc.queryForList("select id,resolution_state,processed_by,processed_at from notification where handover_request_id is not null and target_id=? order by id",task)).isEqualTo(decisions);
    }
}
