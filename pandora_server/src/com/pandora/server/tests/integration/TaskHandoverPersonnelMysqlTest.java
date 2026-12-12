package com.pandora.server.tests.integration;

import org.junit.jupiter.api.Test;
import org.springframework.http.MediaType;
import java.util.List;
import java.util.Map;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.Executors;
import java.util.concurrent.TimeUnit;
import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;

class TaskHandoverPersonnelMysqlTest extends TaskPersonnelBusinessPathsMysqlTest {
    @Test void 无需人工改派() throws Exception {
        beginTest(); World w = world(true);
        assertThat(jdbc.queryForObject("select leader_id from department where dept_id=?", Long.class, w.deptId())).isEqualTo(w.head().id());
        ok(post("/api/users/"+w.head().id()+"/disable").header("Authorization",admin),null);
        assertThat(jdbc.queryForObject("select status from app_user where user_id=?",String.class,w.head().id())).isEqualTo("DISABLED");
        assertThat(jdbc.queryForObject("select leader_id from department where dept_id=?",Long.class,w.deptId())).isNull();
    }

    @Test void 离职一次清理全部引用() throws Exception {
        beginTest(); World w = world(true);
        long task = createTask(w.employee(),"departure-keeps-history",List.of(w.employee().id(),w.head().id()));
        token(w.head());
        var before=jdbc.queryForMap("select department_id,team_id from app_user where user_id=?",w.head().id());
        var associations=jdbc.queryForList("select * from task_user where task_id=? and user_id=?",task,w.head().id());
        var events=jdbc.queryForList("select * from notification where target_type='TASK' and target_id=? order by id",task);
        assertThat(associations).isNotEmpty();
        ok(post("/api/users/"+w.head().id()+"/disable").header("Authorization",admin),null);
        assertThat(jdbc.queryForObject("select status from app_user where user_id=?",String.class,w.head().id())).isEqualTo("DISABLED");
        assertThat(jdbc.queryForMap("select department_id,team_id from app_user where user_id=?",w.head().id())).isEqualTo(before);
        assertThat(jdbc.queryForObject("select count(*) from department where leader_id=?",Long.class,w.head().id())).isZero();
        assertThat(jdbc.queryForObject("select count(*) from team where leader_id=?",Long.class,w.head().id())).isZero();
        assertThat(jdbc.queryForObject("select count(*) from auth_session where user_id=? and revoked=false",Long.class,w.head().id())).isZero();
        assertThat(jdbc.queryForList("select * from task_user where task_id=? and user_id=?",task,w.head().id())).isEqualTo(associations);
        assertThat(jdbc.queryForList("select * from notification where target_type='TASK' and target_id=? order by id",task)).isEqualTo(events);
        assertThat(jdbc.queryForObject("select responsible_user_id from task where id=?",Long.class,task)).isEqualTo(w.employee().id());
        // 模拟重复离职遇到遗留负责人槽；不新建关系或审核轮次。
        jdbc.update("update department set leader_id=? where dept_id=?",w.head().id(),w.deptId());
        var relationsBeforeRepeat=jdbc.queryForList("select * from task_user where task_id=? order by id",task);
        var taskBeforeRepeat=jdbc.queryForMap("select * from task where id=?",task);
        var recipientsBeforeRepeat=jdbc.queryForList("select nu.* from notification_user nu join notification n on n.id=nu.notification_id where n.target_type='TASK' and n.target_id=? order by nu.id",task);
        ok(post("/api/users/"+w.head().id()+"/disable").header("Authorization",admin),null);
        assertThat(jdbc.queryForObject("select leader_id from department where dept_id=?",Long.class,w.deptId())).isNull();
        assertThat(jdbc.queryForMap("select * from task where id=?",task)).isEqualTo(taskBeforeRepeat);
        assertThat(jdbc.queryForList("select * from task_user where task_id=? order by id",task)).isEqualTo(relationsBeforeRepeat);
        assertThat(jdbc.queryForList("select * from notification where target_type='TASK' and target_id=? order by id",task)).isEqualTo(events);
        assertThat(jdbc.queryForList("select nu.* from notification_user nu join notification n on n.id=nu.notification_id where n.target_type='TASK' and n.target_id=? order by nu.id",task)).isEqualTo(recipientsBeforeRepeat);
        // 异常遗留责任单独模拟，不能绕过正常离职前置拦截。
        pendingCreatorImmediateDepartureKeepsSameRequestAndFounderReviews();
    }
    @Test void 未结任务阻止离职() throws Exception {
        beginTest(); World w = world(true);
        long task = createTask(w.employee(), "unfinished-blocks-departure", List.of(w.employee().id()));
        token(w.employee());
        var user = jdbc.queryForMap("select status, department_id, team_id, position_name from app_user where user_id=?", w.employee().id());
        var department = jdbc.queryForList("select * from department where dept_id=?", w.deptId());
        var team = jdbc.queryForList("select * from team where team_id=?", w.teamId());
        var sessions = jdbc.queryForList("select * from auth_session where user_id=? order by token_digest", w.employee().id());
        var versions = jdbc.queryForList("select * from task_version where task_id=? order by id", task);
        var events = jdbc.queryForList("select * from notification where target_type='TASK' and target_id=? order by id", task);
        for (String status : List.of("PENDING_REVIEW", "REJECTED", "IN_PROGRESS", "TO_BE_CLOSED")) {
        jdbc.update("update task set status=? where id=?", status, task);
        var taskRows = jdbc.queryForList("select * from task where id=?", task);
        var result = exchange(post("/api/users/"+w.employee().id()+"/disable"), admin, null, 409);
        assertThat(result.path("error").path("code").asText()).isEqualTo("STATE_CONFLICT");
        assertThat(result.path("error").path("message").asText()).contains("交接");
        assertThat(jdbc.queryForMap("select status, department_id, team_id, position_name from app_user where user_id=?", w.employee().id())).isEqualTo(user);
        assertThat(jdbc.queryForList("select * from department where dept_id=?", w.deptId())).isEqualTo(department);
        assertThat(jdbc.queryForList("select * from team where team_id=?", w.teamId())).isEqualTo(team);
        assertThat(jdbc.queryForList("select * from auth_session where user_id=? order by token_digest", w.employee().id())).isEqualTo(sessions);
        assertThat(jdbc.queryForList("select * from task where id=?", task)).isEqualTo(taskRows);
        assertThat(jdbc.queryForList("select * from task_version where task_id=? order by id", task)).isEqualTo(versions);
        assertThat(jdbc.queryForList("select * from notification where target_type='TASK' and target_id=? order by id", task)).isEqualTo(events);
        }
    }

    @Test void 交接待审或驳回仍不能离开() throws Exception {
        handoverReviewGatesDeparture();
    }

    @Test void 交接完成后按新负责人检查() throws Exception {
        beginTest(); World w = world(true);
        long transferred = createTask(w.employee(), "handover-new-owner", List.of(w.employee().id()));
        approveTaskForHandover(w, transferred);
        long remaining = createTask(w.employee(), "handover-still-owned", List.of(w.employee().id()));
        approveTaskForHandover(w, remaining);
        String path = "/api/tasks/"+transferred+"/handover-requests";
        var submitted = ok(post(path).header("Authorization",token(w.employee())),
                Map.of("targetResponsibleUserId",w.head().id(),"idempotencyKey","new-owner-"+transferred));
        long id = submitted.path("handoverRequest").path("id").asLong();
        ok(post(path+"/"+id+"/review").header("Authorization",token(w.lead())),Map.of("decision","ACCEPT"));
        assertThat(jdbc.queryForObject("select responsible_user_id from task where id=?",Long.class,transferred)).isEqualTo(w.head().id());
        assertThat(exchange(post("/api/users/"+w.employee().id()+"/disable"),admin,null,409).path("error").path("code").asText()).isEqualTo("STATE_CONFLICT");
        assertThat(exchange(post("/api/users/"+w.head().id()+"/disable"),admin,null,409).path("error").path("code").asText()).isEqualTo("STATE_CONFLICT");
        String remainingPath = "/api/tasks/"+remaining+"/handover-requests";
        var other = ok(post(remainingPath).header("Authorization",token(w.employee())),
                Map.of("targetResponsibleUserId",w.head().id(),"idempotencyKey","remaining-"+remaining));
        ok(post(remainingPath+"/"+other.path("handoverRequest").path("id").asLong()+"/review").header("Authorization",token(w.lead())),Map.of("decision","ACCEPT"));
        ok(post("/api/users/"+w.employee().id()+"/disable").header("Authorization",admin),null);
        assertThat(jdbc.queryForObject("select responsible_user_id from task where id=?",Long.class,remaining)).isEqualTo(w.head().id());
    }

    @Test void 复职不取回历史责任() throws Exception {
        responsibleRestoreKeepsPasswordPoolAndAssociationWithoutReclaiming();
        // 异常遗留责任在复职的后置修正中失败，整个人事变更应回滚。
        beginTest(); World w = world(true);
        long task = createTask(w.employee(), "restore-repair-rollback", List.of(w.employee().id()));
        jdbc.update("update app_user set status='DISABLED' where user_id=?", w.employee().id());
        var user = jdbc.queryForMap("select status, department_id, team_id, position_name, password_hash from app_user where user_id=?", w.employee().id());
        long versions = jdbc.queryForObject("select count(*) from task_version where task_id=?", Long.class, task);
        long events = jdbc.queryForObject("select count(*) from notification where target_type='TASK' and target_id=?", Long.class, task);
        try {
            jdbc.execute("CREATE TRIGGER handover_restore_failure BEFORE INSERT ON task_version FOR EACH ROW SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'injected restore repair failure'");
            var response = mvc.perform(post("/api/users/"+w.employee().id()+"/restore").header("Authorization",admin)).andReturn().getResponse();
            assertThat(response.getStatus()).isGreaterThanOrEqualTo(500);
        } finally {
            jdbc.execute("DROP TRIGGER IF EXISTS handover_restore_failure");
        }
        assertThat(jdbc.queryForMap("select status, department_id, team_id, position_name, password_hash from app_user where user_id=?", w.employee().id())).isEqualTo(user);
        assertThat(jdbc.queryForObject("select responsible_user_id from task where id=?", Long.class, task)).isEqualTo(w.employee().id());
        assertThat(jdbc.queryForObject("select count(*) from task_version where task_id=?", Long.class, task)).isEqualTo(versions);
        assertThat(jdbc.queryForObject("select count(*) from notification where target_type='TASK' and target_id=?", Long.class, task)).isEqualTo(events);
    }

    @Test void 所有实际改变部门的人工入口统一拦截() throws Exception {
        beginTest(); World w=world(true);
        long task=createTask(w.employee(),"all-moves",List.of(w.employee().id()));
        long other=ok(post("/api/departments").header("Authorization",admin),Map.of("deptName","other-"+task)).path("deptId").asLong();
        long otherTeam=ok(post("/api/teams").header("Authorization",admin),Map.of("teamName","other-"+task,"deptId",other)).path("teamId").asLong();
        long versions=jdbc.queryForObject("select count(*) from task_version where task_id=?",Long.class,task);
        long notifications=jdbc.queryForObject("select count(*) from notification where target_type='TASK' and target_id=?",Long.class,task);
        String user="/api/users/"+w.employee().id();
        for(var operation:List.of(
                put(user+"/department").header("Authorization",admin).contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsString(Map.of("departmentId",other))),
                delete(user+"/department").header("Authorization",admin),
                put(user+"/team").header("Authorization",admin).contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsString(Map.of("teamId",otherTeam))),
                put("/api/departments/"+other+"/leader").header("Authorization",admin).contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsString(Map.of("userId",w.employee().id()))),
                put("/api/teams/"+otherTeam+"/leader").header("Authorization",admin).contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsString(Map.of("userId",w.employee().id()))),
                post(user+"/disable").header("Authorization",admin))) {
            var response=mvc.perform(operation).andReturn().getResponse();
            assertThat(response.getStatus()).isEqualTo(409);
            assertThat(json.readTree(response.getContentAsString()).path("error").path("code").asText()).isEqualTo("STATE_CONFLICT");
        }
        assertThat(jdbc.queryForObject("select department_id from app_user where user_id=?",Long.class,w.employee().id())).isEqualTo(w.deptId());
        assertThat(jdbc.queryForObject("select team_id from app_user where user_id=?",Long.class,w.employee().id())).isEqualTo(w.teamId());
        assertThat(jdbc.queryForObject("select status from app_user where user_id=?",String.class,w.employee().id())).isEqualTo("ENABLED");
        assertThat(jdbc.queryForObject("select responsible_user_id from task where id=?",Long.class,task)).isEqualTo(w.employee().id());
        assertThat(jdbc.queryForObject("select count(*) from task_version where task_id=?",Long.class,task)).isEqualTo(versions);
        assertThat(jdbc.queryForObject("select count(*) from notification where target_type='TASK' and target_id=?",Long.class,task)).isEqualTo(notifications);
    }

    @Test void 完成归档和同部门变动不误拦截() throws Exception {
        beginTest(); World w=world(true);
        long task=createTask(w.employee(),"same-department",List.of(w.employee().id()));
        long team=ok(post("/api/teams").header("Authorization",admin),Map.of("teamName","same-"+task,"deptId",w.deptId())).path("teamId").asLong();
        ok(put("/api/users/"+w.employee().id()+"/team").header("Authorization",admin),Map.of("teamId",team));
        assertThat(jdbc.queryForObject("select responsible_user_id from task where id=?",Long.class,task)).isEqualTo(w.employee().id());
        ok(post("/api/tasks/"+task+"/review").header("Authorization",token(w.head())),Map.of("decision","ACCEPT"));
        ok(post("/api/tasks/"+task+"/terminate").header("Authorization",token(w.employee())),null);
        ok(post("/api/tasks/"+task+"/review").header("Authorization",token(w.head())),Map.of("decision","ACCEPT"));
        ok(post("/api/users/"+w.employee().id()+"/disable").header("Authorization",admin),null);
        assertThat(jdbc.queryForObject("select responsible_user_id from task where id=?",Long.class,task)).isEqualTo(w.employee().id());
        assertThat(jdbc.queryForObject("select status from task where id=?",String.class,task)).isEqualTo("CLOSED");
    }

    @Test void 归档任务不阻碍转入新部门() throws Exception {
        beginTest(); World w=world(true);
        long archived=createTask(w.employee(),"archive-permits-move",List.of(w.employee().id()));
        long destination=ok(post("/api/departments").header("Authorization",admin),Map.of("deptName","archive-target-"+archived)).path("deptId").asLong();
        archiveDepartment(w.deptId());
        ok(put("/api/users/"+w.employee().id()+"/department").header("Authorization",admin),Map.of("departmentId",destination));
        assertThat(jdbc.queryForObject("select responsible_user_id from task where id=?",Long.class,archived)).isEqualTo(w.employee().id());
    }

    @Test void 检查与新增责任并发() throws Exception {
        beginTest(); World w=world(true);
        long task=createTask(w.employee(),"target-depart-race",List.of(w.employee().id()));
        approveTaskForHandover(w, task);
        String path="/api/tasks/"+task+"/handover-requests";
        var submitted=ok(post(path).header("Authorization",token(w.employee())),
                Map.of("targetResponsibleUserId",w.head().id(),"idempotencyKey","target-race-"+task));
        long id=submitted.path("handoverRequest").path("id").asLong();
        String reviewer=token(w.lead());
        var latch=new CountDownLatch(1); var pool=Executors.newFixedThreadPool(2);
        try {
            var approval=pool.submit(()->{latch.await();return mvc.perform(post(path+"/"+id+"/review").header("Authorization",reviewer)
                    .contentType(MediaType.APPLICATION_JSON).content("{\"decision\":\"ACCEPT\"}")).andReturn().getResponse().getStatus();});
            var departure=pool.submit(()->{latch.await();return mvc.perform(post("/api/users/"+w.head().id()+"/disable").header("Authorization",admin)).andReturn().getResponse().getStatus();});
            latch.countDown(); int accepted=approval.get(30,TimeUnit.SECONDS), departed=departure.get(30,TimeUnit.SECONDS);
            assertThat(accepted).isIn(200, 403, 409);
            assertThat(departed).isIn(200, 409);
            assertThat(accepted>=200 && accepted<300 && departed>=200 && departed<300).isFalse();
            assertThat((accepted>=200 && accepted<300)||(departed>=200 && departed<300)).isTrue();
            assertThat(jdbc.queryForObject("select count(*) from task t join app_user u on u.user_id=t.responsible_user_id where t.id=? and u.status='DISABLED' and t.status<>'CLOSED'",Long.class,task)).isZero();
        } finally { pool.shutdownNow(); }
    }
}
