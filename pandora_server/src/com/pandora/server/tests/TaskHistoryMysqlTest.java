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
    long create() { return create("历史原文"); }
    long create(String name) {
        long id=tasks.create(admin.id(),TaskFixture.createRequest(name,at(8),at(10),List.of())).task().id();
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
    // 修改输入：改本方法 create() 生成的基础任务、两次 edit(id,"第二版") 的名称，以及 versions(...) 的页码和每页条数。
    // 基础名称“历史原文”和时间 at(8)/at(10) 由本类 create() 经 TaskFixture.createRequest 生成；编辑时间 at(9)/at(11) 由 edit() 经 TaskFixture.editRequest 生成。
    @Test void recordsImmutableVersionsAndDeduplicates() {
        long id=create(); assertEquals(1,count(id));
        var original=oldest(id); edit(id,"第二版"); edit(id,"第二版");
        assertEquals(2,count(id));
        assertEquals("历史原文",history.detail(admin,id,original.version().id()).snapshot().name());
        assertTrue(history.detail(admin,id,original.version().id()).canRestore());
        assertEquals(2,history.versions(admin,id,0,1).total());
        assertFalse(history.versions(admin,id,0,1).last());
    }
    // 修改输入：改本方法 create() 的任务名、tasks(...) 的关键词/页码/每页条数，以及 x.repeat(201) 和页码 -1 的边界值。
    // 基础任务“历史原文”和时间 at(8)/at(10) 由本类 create() 经 TaskFixture.createRequest 生成。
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
    // 修改输入：改本方法 size 数据集 List.of(1,2,50,99,100) 及步长 1、越界值 0/101，keyword 长度数据集 List.of(0,1,100,199,200) 和越界 201，以及页码 -1。
    // 基础任务“历史原文”由 create() 经 TaskFixture.createRequest 生成。
    @Test void historyPagingUsesDocumentedSizeAndKeywordBounds() {
        long existingTotal=jdbc.queryForObject("select count(*) from task",Long.class);
        Map<Integer,Long> existingKeywordMatches=new HashMap<>();
        for(int length:List.of(1,100,199,200)) {
            existingKeywordMatches.put(length,jdbc.queryForObject(
                    "select count(*) from task where name like ?",Long.class,"%"+"x".repeat(length)+"%"));
        }
        long id=create();
        create("无关目录夹具");
        // size 合法区间 [1,100]，step=1：min、min+step、nominal、max-step、max。
        for(int size:List.of(1,2,50,99,100)) {
            var taskPage=history.tasks(admin,"历史",0,size);
            assertEquals(1,taskPage.total());
            assertEquals(1,taskPage.items().size());
            var versionPage=history.versions(admin,id,0,size);
            assertEquals(1,versionPage.total());
            assertEquals(1,versionPage.items().size());
        }
        // 越界 size 0/101 在读取前拒绝，并指明 size；版本列表同口径。
        for(int size:List.of(0,101)) {
            var taskError=assertThrows(ApiException.class,()->history.tasks(admin,"历史",0,size));
            assertEquals(ErrorCode.VALIDATION_FAILED,taskError.getCode());
            assertTrue(taskError.getFields().containsKey("size"));
            var versionError=assertThrows(ApiException.class,()->history.versions(admin,id,0,size));
            assertEquals(ErrorCode.VALIDATION_FAILED,versionError.getCode());
            assertTrue(versionError.getFields().containsKey("size"));
        }
        var pageError=assertThrows(ApiException.class,()->history.versions(admin,id,-1,20));
        assertEquals(ErrorCode.VALIDATION_FAILED,pageError.getCode());
        assertTrue(pageError.getFields().containsKey("page"));
        // strip 后 keyword 长度 [0,200]，UTF-16 单元五点：0/1/100/199/200；201 越界。
        for(int length:List.of(0,1,100,199,200)) assertEquals(length==0?existingTotal+2:existingKeywordMatches.get(length),history.tasks(admin,"x".repeat(length),0,20).total());
        assertEquals("VALIDATION_FAILED",assertThrows(BusinessException.class,
                ()->history.tasks(admin,"x".repeat(201),0,20)).code());
        assertEquals("NOT_FOUND",assertThrows(BusinessException.class,
                ()->history.versions(admin,999999L,0,20)).code());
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
    // 修改输入：改本方法 edit(id,"第二版") 的名称、restore 请求的两个关系开关（此处均为 false），以及 create() 生成的基础任务。
    // 基础名称“历史原文”和时间 at(8)/at(10) 由 create() 经 TaskFixture.createRequest 生成，编辑时间 at(9)/at(11) 由 edit() 经 TaskFixture.editRequest 生成；request() 复用 source 的版本号和令牌。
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
    // 修改输入：改本方法两次 edit(...) 的名称（第二次“并发编辑”用于制造过期令牌）、restore 的关系开关，以及 create() 生成的基础任务。
    // 基础名称/时间在 create() 经 TaskFixture.createRequest 生成，编辑时间在 edit() 经 TaskFixture.editRequest 生成；request() 使用首次 oldest() 的版本号和令牌。
    @Test void staleTokenRejectsWithoutPartialWrite() {
        long id=create(); edit(id,"第二版"); var source=oldest(id); edit(id,"并发编辑");
        var ex=assertThrows(BusinessException.class,()->history.restore(admin,id,request(source,false,false)));
        assertEquals("STATE_CONFLICT",ex.code()); assertEquals(3,count(id));
        assertEquals("并发编辑",oldestCurrentName(id));
        assertEquals(0,jdbc.queryForObject("select count(*) from business_audit_log where target_id=? and action_code='TASK_RESTORE' and success=true",Integer.class,id));
    }
    String oldestCurrentName(long id) { return jdbc.queryForObject("select name from task where id=?",String.class,id); }
    // 修改输入：改本方法 TaskHistoryRestoreRequest 的 versionId（此处 0）、令牌数据集 List.of("a".repeat(63),"a".repeat(65),"z".repeat(64))、null 令牌与 null 请求。
    // 基础任务“历史原文”由 create() 经 TaskFixture.createRequest 生成，编辑“第二版”由 edit() 经 TaskFixture.editRequest 生成；source 提供有效版本号和令牌。
    @Test void restoreValidatesVersionAndTokenFormatBeforeAnyWrite() {
        long id=create(); edit(id,"第二版"); var source=oldest(id); long before=count(id);
        var versionError=assertThrows(BusinessException.class,
                ()->history.restore(admin,id,new TaskHistoryRestoreRequest(0L,source.currentToken(),false,false)));
        assertEquals("VALIDATION_FAILED",versionError.code());
        assertTrue(versionError.fields().containsKey("versionId"));
        // expectedToken 是固定 64 位小写十六进制：63/65 位或非十六进制字符均越界。
        for(String token:List.of("a".repeat(63),"a".repeat(65),"z".repeat(64))) {
            var tokenError=assertThrows(BusinessException.class,
                    ()->history.restore(admin,id,new TaskHistoryRestoreRequest(source.version().id(),token,false,false)));
            assertEquals("VALIDATION_FAILED",tokenError.code());
            assertTrue(tokenError.fields().containsKey("expectedToken"));
        }
        var nullToken=assertThrows(BusinessException.class,
                ()->history.restore(admin,id,new TaskHistoryRestoreRequest(source.version().id(),null,false,false)));
        assertEquals("VALIDATION_FAILED",nullToken.code());
        assertTrue(nullToken.fields().containsKey("expectedToken"));
        var nullRequest=assertThrows(BusinessException.class,()->history.restore(admin,id,null));
        assertEquals("VALIDATION_FAILED",nullRequest.code());
        assertTrue(nullRequest.fields().containsKey("versionId"));
        assertEquals(before,count(id)); assertEquals("第二版",oldestCurrentName(id));
        assertEquals(0,jdbc.queryForObject("select count(*) from business_audit_log where target_id=? and action_code='TASK_RESTORE' and success=true",Integer.class,id));
    }
    // 修改输入：改本方法 user(Role.FOUNDER) 的角色、各调用传入的 actor/task/version，以及 other=create() 生成的另一任务。
    // 创始人用户由本类 user() 调用 ModuleTestConfiguration.TestUsers.create 并写入 TestDatabaseFixtures；基础任务由 create() 经 TaskFixture.createRequest 生成。
    // 改角色会改变 FORBIDDEN 预期，需同步调整断言。
    @Test void rejectsFounderAndCrossTaskVersion() {
        long id=create(); var founder=user(Role.FOUNDER);
        assertEquals("FORBIDDEN",assertThrows(BusinessException.class,()->history.tasks(founder,null,0,20)).code());
        assertEquals("FORBIDDEN",assertThrows(BusinessException.class,()->history.versions(founder,id,0,20)).code());
        var source=oldest(id);
        assertEquals("FORBIDDEN",assertThrows(BusinessException.class,()->history.detail(founder,id,source.version().id())).code());
        assertEquals("FORBIDDEN",assertThrows(BusinessException.class,()->history.restore(founder,id,request(source,false,false))).code());
        long other=create();
        assertEquals("NOT_FOUND",assertThrows(BusinessException.class,()->history.detail(admin,other,source.version().id())).code());
        assertEquals("NOT_FOUND",assertThrows(BusinessException.class,()->history.restore(admin,other,request(source,false,false))).code());
    }
    // 修改输入：改本方法 person=user(Role.EMPLOYEE) 的人员、replaceAssignees 的关联人、edit(id,"新内容")、jdbc 停用状态，以及 restore 的 true/false 关系开关。
    // 人员由本类 user() 经 ModuleTestConfiguration/TestDatabaseFixtures 创建；基础任务由 create() 经 TaskFixture.createRequest 生成，版本令牌由 history.detail(...) 提供。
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
    // 修改输入：改本方法 TagWrite 的标签名/颜色、tags.mark 的启用状态、edit(id,"新内容")、jdbc 停用标签，以及 restore 的 false/true 关系开关。
    // 标签创建者由 user(Role.FOUNDER) 提供；基础任务由 create() 经 TaskFixture.createRequest 生成，版本令牌由 history.detail(...) 提供。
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
    // 修改输入：改本方法 tags.create 的 a/b 标签名与颜色、tags.mark 的选择/移除/重加顺序、edit 与 restore 的 false/true 开关。
    // 先 b 后 a 的顺序由两条 tags.mark 调用决定，改顺序会改变 [2,1] 预期；基础任务由 create() 经 TaskFixture.createRequest 生成。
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
    // 修改输入：改本方法 edit(id,"第二版")、jdbc 状态 CLOSED、restore 的关系开关；基础任务由 create() 经 TaskFixture.createRequest 生成。
    // 改任务状态会改变可恢复结果和 STATE_CONFLICT 预期，需同步调整断言。
    @Test void completedTaskCannotBeRestored() {
        long id=create(); edit(id,"第二版"); jdbc.update("update task set status='CLOSED' where id=?",id);
        var source=oldest(id); assertFalse(source.canRestore());
        assertEquals("STATE_CONFLICT",assertThrows(BusinessException.class,()->history.restore(admin,id,request(source,false,false))).code());
        assertEquals(2,count(id));
    }
    // 修改输入：改本方法 edit(id,"第二版")、并发线程数 2（Executors.newFixedThreadPool(2)）、restore 的关系开关；基础任务由 create() 经 TaskFixture.createRequest 生成。
    // source 的版本号和令牌由 oldest() 提供；改线程数或令牌来源会改变“1 成功、1 冲突”的预期。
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
    // 修改输入：改本方法 GET 地址 /api/admin/task-history 与 Authorization 用户（无凭据、user(Role.FOUNDER)、admin）。
    // 用户由本类 user() 经 ModuleTestConfiguration.TestUsers 创建；改角色会改变 401/403/200 预期。
    @Test void httpRequiresAuthenticationAndAdministrator() throws Exception {
        http.perform(get("/api/admin/task-history")).andExpect(status().isUnauthorized());
        http.perform(get("/api/admin/task-history").header("Authorization",users.authorization(user(Role.FOUNDER))))
                .andExpect(status().isForbidden());
        http.perform(get("/api/admin/task-history").header("Authorization",users.authorization(admin)))
                .andExpect(status().isOk());
    }
    // 修改输入：改本方法 person=user(Role.EMPLOYEE)、TagWrite 的标签名/颜色、replaceAssignees/tags.mark 的有效关系、edit(id,"新内容") 与 restore 的 true/true 开关。
    // 人员和标签创建者由 user() 经 ModuleTestConfiguration/TestDatabaseFixtures 创建；基础任务由 create() 经 TaskFixture.createRequest 生成，source 由 history.detail(...) 提供。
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
    // 修改输入：改本方法员工 tasks.create 的 TaskFixture.createRequest("员工原文",at(8),at(10),...) 与 tasks.edit 的 TaskFixture.editRequest("员工新版本",at(9),at(11))，以及 restore 的关系开关。
    // 员工由 user(Role.EMPLOYEE) 经 ModuleTestConfiguration/TestDatabaseFixtures 创建；source 的旧版本状态 PENDING_REVIEW 由上述创建/编辑决定。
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
