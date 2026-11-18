package com.pandora.server.tests;

import com.pandora.server.requests.TaskHistoryDtos.*;
import com.pandora.server.requests.TagWrite;
import com.pandora.server.requests.TagView;
import com.pandora.server.schema.*;
import com.pandora.server.services.*;
import com.pandora.server.services.PermissionEvaluator.UserFact;
import org.junit.jupiter.api.*;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.annotation.Import;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.bean.override.mockito.MockitoSpyBean;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.test.web.servlet.MockMvc;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;
import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.*;
import java.time.LocalDateTime;
import java.util.*;
import java.util.concurrent.*;
import static org.junit.jupiter.api.Assertions.*;

@SpringBootTest
@ActiveProfiles("test")
@EnabledIfEnvironmentVariable(named="PANDORA_MYSQL_TEST",matches="true")
@Import(ModuleTestConfiguration.class)
@AutoConfigureMockMvc
class TaskHistoryMysqlTest {
    @Autowired TaskHistoryService history;
    @Autowired TaskService tasks;
    @Autowired TagService tags;
    @Autowired JdbcTemplate jdbc;
    @Autowired ModuleTestConfiguration.TestUsers users;
    @Autowired MockMvc http;
    @MockitoSpyBean TaskVersionRecorder recorder;
    final Set<Long> taskIds=new HashSet<>(), userIds=new HashSet<>(), tagIds=new HashSet<>();
    UserFact admin;
    static LocalDateTime at(int hour) { return LocalDateTime.of(2026,11,6,hour,17); }
    UserFact user(Role role) {
        var value=users.create(role); userIds.add(value.id());
        TestDatabaseFixtures.upsertUser(jdbc,value.id(),"history_"+UUID.randomUUID(),"历史测试人员",role==Role.ADMIN?"管理员":"员工");
        return value;
    }
    @BeforeEach void setup() { TestDatabaseFixtures.requireIsolatedDatabase(jdbc); admin=user(Role.ADMIN); }
    long create() {
        long id=tasks.create(admin.id(),TaskFixture.createRequest("历史原文",at(8),at(10),List.of())).task().id();
        taskIds.add(id); return id;
    }
    void edit(long id,String name) { tasks.edit(admin.id(),id,TaskFixture.editRequest(name,at(9),at(11))); }
    TaskHistoryDetail oldest(long id) {
        var list=history.versions(admin,id,0,100).items();
        return history.detail(admin,id,list.get(list.size()-1).id());
    }
    TaskHistoryRestoreRequest request(TaskHistoryDetail detail,boolean people,boolean tag) {
        return new TaskHistoryRestoreRequest(detail.version().id(),detail.currentToken(),people,tag);
    }
    long count(long id) { return jdbc.queryForObject("select count(*) from task_version where task_id=?",Long.class,id); }
    @AfterEach void cleanup() {
        reset(recorder);
        for(long id:taskIds) {
            jdbc.update("delete from notification_user where notification_id in (select id from notification where target_id=? and target_type='TASK')",id);
            jdbc.update("delete from notification where target_id=? and target_type='TASK'",id);
            jdbc.update("delete from tag_target where target_type='TASK' and target_id=?",id);
            jdbc.update("delete from task_user where task_id=?",id);
            jdbc.update("delete from business_audit_log where target_type='TASK' and target_id=?",id);
            jdbc.update("delete from task where id=?",id);
        }
        for(long id:tagIds) {
            jdbc.update("delete from tag_target where tag_id=?",id);
            jdbc.update("delete from tag where tag_id=?",id);
        }
        for(long id:userIds) {
            jdbc.update("delete from business_audit_log where actor_user_id=?",id);
            jdbc.update("delete from app_user where user_id=?",id);
        }
    }
    @Test void recordsImmutableVersionsAndDeduplicates() {
        long id=create(); assertEquals(1,count(id));
        var original=oldest(id); edit(id,"第二版"); edit(id,"第二版");
        assertEquals(2,count(id));
        assertEquals("历史原文",history.detail(admin,id,original.version().id()).snapshot().name());
        assertEquals(2,history.versions(admin,id,0,1).total());
        assertFalse(history.versions(admin,id,0,1).last());
    }
    @Test void administratorTaskDirectoryFiltersKeywordAndValidatesBoundaries() {
        long id=create();
        var matched=history.tasks(admin,"历史",0,20);
        assertEquals(1,matched.total());
        assertEquals(id,matched.items().get(0).id());
        var page=history.tasks(admin,"历史",0,1);
        assertEquals(1,page.total());
        assertEquals(1,page.items().size());
        assertTrue(page.last());
        assertTrue(history.tasks(admin,"  ",0,1).items().size()<=1);
        assertEquals("VALIDATION_FAILED",assertThrows(BusinessException.class,
                ()->history.tasks(admin,"x".repeat(201),0,20)).code());
        assertEquals(ErrorCode.VALIDATION_FAILED,assertThrows(ApiException.class,
                ()->history.tasks(admin,null,-1,20)).getCode());
    }
    @Test void versionSnapshotReadsExistingTaskAndRejectsMissingIdentifiers() {
        long id=create();
        assertEquals("历史原文",recorder.snapshot(id).name());
        assertEquals("历史原文",recorder.lockedSnapshot(id).name());
        assertEquals("NOT_FOUND",assertThrows(BusinessException.class,
                ()->recorder.snapshot(999999L)).code());
        assertEquals("NOT_FOUND",assertThrows(BusinessException.class,
                ()->recorder.lockedSnapshot(999999L)).code());
    }
    @Test void versionSnapshotPreservesAllDayOriginalTimeDirectly() {
        long id=tasks.create(admin.id(),TaskFixture.createRequest("全天历史",at(8),at(9),true)).task().id();
        taskIds.add(id);
        var snapshot=recorder.snapshot(id);
        var locked=recorder.lockedSnapshot(id);
        assertTrue(snapshot.allDay());
        assertEquals(snapshot.startTime(),locked.startTime());
        assertEquals(snapshot.endTime(),locked.endTime());
    }
    @Test void restoreAppendsVersionAndOneSafeAudit() {
        long id=create(); edit(id,"第二版");
        var source=oldest(id); var restored=history.restore(admin,id,request(source,false,false));
        assertEquals(3,count(id)); assertEquals("历史原文",restored.snapshot().name());
        assertEquals(source.version().id(),restored.version().sourceVersionId());
        assertEquals(3,restored.version().version()); assertFalse(restored.canRestore());
        assertEquals(1,jdbc.queryForObject("select count(*) from business_audit_log where target_id=? and action_code='TASK_RESTORE'",Integer.class,id));
        assertEquals(1,jdbc.queryForObject("select count(*) from business_audit_log where target_id=? and action_code='TASK_UPDATE'",Integer.class,id));
        String audit=jdbc.queryForObject("select after_json from business_audit_log where target_id=? and action_code='TASK_RESTORE'",String.class,id);
        assertTrue(audit.contains("sourceVersionId")); assertFalse(audit.contains("detail"));
    }
    @Test void staleTokenRejectsWithoutPartialWrite() {
        long id=create(); edit(id,"第二版"); var source=oldest(id); edit(id,"并发编辑");
        var ex=assertThrows(BusinessException.class,()->history.restore(admin,id,request(source,false,false)));
        assertEquals("STATE_CONFLICT",ex.code()); assertEquals(3,count(id));
        assertEquals("并发编辑",oldestCurrentName(id));
        assertEquals(0,jdbc.queryForObject("select count(*) from business_audit_log where target_id=? and action_code='TASK_RESTORE' and success=true",Integer.class,id));
    }
    String oldestCurrentName(long id) { return jdbc.queryForObject("select name from task where id=?",String.class,id); }
    @Test void rejectsFounderAndCrossTaskVersion() {
        long id=create(); var founder=user(Role.FOUNDER);
        assertEquals("FORBIDDEN",assertThrows(BusinessException.class,()->history.tasks(founder,null,0,20)).code());
        assertEquals("FORBIDDEN",assertThrows(BusinessException.class,()->history.versions(founder,id,0,20)).code());
        var source=oldest(id);
        assertEquals("FORBIDDEN",assertThrows(BusinessException.class,()->history.detail(founder,id,source.version().id())).code());
        assertEquals("FORBIDDEN",assertThrows(BusinessException.class,()->history.restore(founder,id,request(source,false,false))).code());
        long other=create();
        assertEquals("NOT_FOUND",assertThrows(BusinessException.class,()->history.restore(admin,other,request(source,false,false))).code());
    }
    @Test void invalidPeopleBlockSelectedRestoreButUncheckedKeepsCurrent() {
        var person=user(Role.EMPLOYEE); long id=create();
        tasks.replaceAssignees(admin.id(),id,List.of(person.id()));
        long sourceId=history.versions(admin,id,0,20).items().get(0).id();
        tasks.replaceAssignees(admin.id(),id,List.of()); edit(id,"新内容");
        jdbc.update("update app_user set status='DISABLED' where user_id=?",person.id());
        var source=history.detail(admin,id,sourceId); long before=count(id);
        var ex=assertThrows(BusinessException.class,()->history.restore(admin,id,request(source,true,false)));
        assertEquals("VALIDATION_FAILED",ex.code()); assertTrue(ex.getMessage().contains("历史测试人员"));
        assertEquals(before,count(id)); assertEquals("新内容",oldestCurrentName(id));
        var result=history.restore(admin,id,request(source,false,false));
        assertTrue(result.snapshot().assignees().isEmpty());
    }
    @Test void invalidTagsBlockSelectedRestoreAndRollback() {
        long id=create(); var tag=tags.create(user(Role.FOUNDER),new TagWrite("历史标签-"+UUID.randomUUID(),"#FF0000")); tagIds.add(tag.tagId());
        tags.mark(admin,TargetType.TASK,id,tag.tagId(),true);
        long sourceId=history.versions(admin,id,0,20).items().get(0).id();
        tags.mark(admin,TargetType.TASK,id,tag.tagId(),false); edit(id,"新内容");
        jdbc.update("update tag set disabled=true where tag_id=?",tag.tagId()); var source=history.detail(admin,id,sourceId); long before=count(id);
        assertEquals("VALIDATION_FAILED",assertThrows(BusinessException.class,()->history.restore(admin,id,request(source,false,true))).code());
        assertEquals(before,count(id)); assertEquals("新内容",oldestCurrentName(id));
        assertTrue(history.restore(admin,id,request(source,false,false)).snapshot().tags().isEmpty());
    }
    @Test void tagHistoryPreservesSelectionOrderAcrossReaddAndRestore() {
        long id=create(); var founder=user(Role.FOUNDER);
        var a=tags.create(founder,new TagWrite("order-A-"+UUID.randomUUID(),"#112233"));
        var b=tags.create(founder,new TagWrite("order-B-"+UUID.randomUUID(),"#445566"));
        tagIds.add(a.tagId()); tagIds.add(b.tagId());
        tags.mark(admin,TargetType.TASK,id,b.tagId(),true);
        tags.mark(admin,TargetType.TASK,id,a.tagId(),true);
        long sourceId=history.versions(admin,id,0,20).items().get(0).id();
        var original=history.detail(admin,id,sourceId);
        assertEquals(List.of(b.tagId(),a.tagId()),original.snapshot().tags().stream().map(TaskHistoryTag::id).toList());
        tags.mark(admin,TargetType.TASK,id,b.tagId(),false);
        tags.mark(admin,TargetType.TASK,id,b.tagId(),true);
        assertEquals(List.of(a.tagId(),b.tagId()),tags.selected(admin,TargetType.TASK,id).stream().map(TagView::tagId).toList());
        var source=history.detail(admin,id,sourceId); long before=count(id);
        var restored=history.restore(admin,id,request(source,false,true));
        assertEquals(List.of(b.tagId(),a.tagId()),restored.snapshot().tags().stream().map(TaskHistoryTag::id).toList());
        assertEquals("#445566",tags.selected(admin,TargetType.TASK,id).get(0).colorTagHex());
        assertEquals(before+1,count(id));
        assertEquals(List.of(b.tagId(),a.tagId()),history.detail(admin,id,sourceId).snapshot().tags().stream().map(TaskHistoryTag::id).toList());
        assertEquals(1,jdbc.queryForObject("select count(*) from business_audit_log where target_id=? and action_code='TASK_RESTORE' and success=true",Integer.class,id));
    }
    @Test void lateRestoreFailureRollsBackTagReordering() {
        long id=create(); var founder=user(Role.FOUNDER);
        var a=tags.create(founder,new TagWrite("rollback-A-"+UUID.randomUUID(),"#112233"));
        var b=tags.create(founder,new TagWrite("rollback-B-"+UUID.randomUUID(),"#445566"));
        tagIds.add(a.tagId()); tagIds.add(b.tagId());
        tags.mark(admin,TargetType.TASK,id,b.tagId(),true); tags.mark(admin,TargetType.TASK,id,a.tagId(),true);
        long sourceId=history.versions(admin,id,0,20).items().get(0).id();
        tags.mark(admin,TargetType.TASK,id,b.tagId(),false); tags.mark(admin,TargetType.TASK,id,b.tagId(),true);
        var source=history.detail(admin,id,sourceId); long before=count(id);
        doThrow(new IllegalStateException("forced ordered restore failure")).when(recorder).record(anyLong(),eq(AuditAction.TASK_RESTORE),eq(id),anyLong());
        assertThrows(IllegalStateException.class,()->history.restore(admin,id,request(source,false,true)));
        assertEquals(List.of(a.tagId(),b.tagId()),tags.selected(admin,TargetType.TASK,id).stream().map(TagView::tagId).toList());
        assertEquals(before,count(id));
        assertEquals(0,jdbc.queryForObject("select count(*) from business_audit_log where target_id=? and action_code='TASK_RESTORE' and success=true",Integer.class,id));
    }
    @Test void completedTaskCannotBeRestored() {
        long id=create(); edit(id,"第二版"); jdbc.update("update task set status='CLOSED' where id=?",id);
        var source=oldest(id); assertFalse(source.canRestore());
        assertEquals("STATE_CONFLICT",assertThrows(BusinessException.class,()->history.restore(admin,id,request(source,false,false))).code());
        assertEquals(2,count(id));
    }
    @Test void concurrentRestoresUsingSameTokenHaveExactlyOneWinner() throws Exception {
        long id=create(); edit(id,"第二版"); var source=oldest(id); var start=new CountDownLatch(1);
        var pool=Executors.newFixedThreadPool(2);
        Callable<String> restore=()-> { start.await(); try { history.restore(admin,id,request(source,false,false)); return "OK"; } catch(BusinessException ex) { return ex.code(); } };
        try {
            var a=pool.submit(restore); var b=pool.submit(restore); start.countDown();
            var results=List.of(a.get(20,TimeUnit.SECONDS),b.get(20,TimeUnit.SECONDS));
            assertEquals(1,Collections.frequency(results,"OK")); assertEquals(1,Collections.frequency(results,"STATE_CONFLICT")); assertEquals(3,count(id));
        } finally { pool.shutdownNow(); }
    }
    @Test void httpRequiresAuthenticationAndAdministrator() throws Exception {
        http.perform(get("/api/admin/task-history")).andExpect(status().isUnauthorized());
        http.perform(get("/api/admin/task-history").header("Authorization",users.authorization(user(Role.FOUNDER))))
                .andExpect(status().isForbidden());
        http.perform(get("/api/admin/task-history").header("Authorization",users.authorization(admin)))
                .andExpect(status().isOk());
    }
    @Test void restoresSelectedValidPeopleAndTags() {
        long id=create(); var person=user(Role.EMPLOYEE);
        var tag=tags.create(user(Role.FOUNDER),new TagWrite("有效标签-"+UUID.randomUUID(),"#FF0000")); tagIds.add(tag.tagId());
        tasks.replaceAssignees(admin.id(),id,List.of(person.id())); tags.mark(admin,TargetType.TASK,id,tag.tagId(),true);
        long sourceId=history.versions(admin,id,0,20).items().get(0).id();
        tasks.replaceAssignees(admin.id(),id,List.of()); tags.mark(admin,TargetType.TASK,id,tag.tagId(),false); edit(id,"新内容");
        var source=history.detail(admin,id,sourceId);
        var result=history.restore(admin,id,request(source,true,true));
        assertEquals(List.of(person.id()),result.snapshot().assignees().stream().map(TaskHistoryPerson::id).toList());
        assertEquals(List.of(tag.tagId()),result.snapshot().tags().stream().map(TaskHistoryTag::id).toList());
    }
    @Test void lateVersionFailureRollsBackTaskAndRelationsAndSuccessAudit() {
        long id=create(); edit(id,"第二版"); var source=oldest(id);
        doThrow(new IllegalStateException("forced late write failure")).when(recorder).record(anyLong(),eq(AuditAction.TASK_RESTORE),eq(id),anyLong());
        assertThrows(IllegalStateException.class,()->history.restore(admin,id,request(source,false,false)));
        assertEquals("第二版",oldestCurrentName(id)); assertEquals(2,count(id));
        assertEquals(0,jdbc.queryForObject("select count(*) from business_audit_log where target_id=? and action_code='TASK_RESTORE' and success=true",Integer.class,id));
        assertEquals(1,jdbc.queryForObject("select count(*) from business_audit_log where target_id=? and action_code='TASK_RESTORE' and success=false",Integer.class,id));
    }
    @Test void restoresAllDayOriginalTimeOfDayAndPreservesCreator() {
        long id=create();
        tasks.edit(admin.id(),id,new com.pandora.server.requests.TaskEditRequest("全天原文","完整正文",at(8).atOffset(java.time.ZoneOffset.ofHours(8)),at(10).atOffset(java.time.ZoneOffset.ofHours(8)),true));
        long sourceId=history.versions(admin,id,0,20).items().get(0).id();
        tasks.edit(admin.id(),id,new com.pandora.server.requests.TaskEditRequest("当前时分",null,at(13).atOffset(java.time.ZoneOffset.ofHours(8)),at(15).atOffset(java.time.ZoneOffset.ofHours(8)),false));
        var source=history.detail(admin,id,sourceId); var result=history.restore(admin,id,request(source,false,false));
        assertEquals(source.snapshot().startTime(),result.snapshot().startTime());
        assertEquals(source.snapshot().endTime(),result.snapshot().endTime());
        assertTrue(result.snapshot().allDay()); assertEquals(admin.id(),result.snapshot().creatorId());
        assertEquals(source.snapshot().createdTime(),result.snapshot().createdTime());
        assertEquals("完整正文",result.snapshot().detail());
    }
    @Test void administratorRestoreOfEmployeeTaskUsesActorExemptionOnce() {
        var employee=user(Role.EMPLOYEE);
        long id=tasks.create(employee.id(),TaskFixture.createRequest("员工原文",at(8),at(10),List.of())).task().id();
        taskIds.add(id);
        tasks.edit(employee.id(),id,TaskFixture.editRequest("员工新版本",at(9),at(11)));
        var source=oldest(id);
        assertEquals("PENDING_REVIEW",source.snapshot().status());
        var result=history.restore(admin,id,request(source,false,false));
        assertEquals("IN_PROGRESS",result.snapshot().status());
        assertEquals(employee.id(),result.snapshot().creatorId());
        assertEquals("员工原文",result.snapshot().name());
        assertEquals(3,count(id));
        assertEquals(1,jdbc.queryForObject("select count(*) from business_audit_log where target_id=? and action_code='TASK_RESTORE' and success=true",Integer.class,id));
    }
}
