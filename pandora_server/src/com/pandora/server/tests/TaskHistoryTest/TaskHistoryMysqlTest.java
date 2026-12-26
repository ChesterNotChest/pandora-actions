package com.pandora.server.tests.TaskHistoryTest;
import com.pandora.server.repositories.AdminAuditLogRepository.BusinessAuditLogRepository;
import com.pandora.server.repositories.DepartmentRepository.DepartmentRepository;
import com.pandora.server.repositories.JournalRepository.JournalRepository;
import com.pandora.server.repositories.TagRepository.TagRepository;
import com.pandora.server.repositories.TagTargetRepository.TagTargetRepository;
import com.pandora.server.repositories.TaskHistoryRepository.TaskVersionRepository;
import com.pandora.server.repositories.TaskRepository.TaskRepository;
import com.pandora.server.repositories.TaskUserRepository.TaskUserRepository;
import com.pandora.server.repositories.TeamRepository.TeamRepository;
import com.pandora.server.repositories.UserDepartmentRepository.OrganizationWriteGuardRepository;
import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.services.AdminAuditLogModule.AdminAuditRecorder;
import com.pandora.server.services.AdminAuditLogModule.AuditActorFactsPort;
import com.pandora.server.services.AdminAuditLogModule.AuditAppender;
import com.pandora.server.services.AdminAuditLogModule.JpaAdminAuditRecorder;
import com.pandora.server.services.JournalModule.JournalAccess;
import com.pandora.server.services.JournalModule.JournalWriter;
import com.pandora.server.services.NotificationModule.OrganizationResourceRepairPort;
import com.pandora.server.services.RolePermissionModule.OrganizationCommandPermission;
import com.pandora.server.services.RolePermissionModule.OrganizationHierarchy;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.services.TagTargetModule.TagProjection;
import com.pandora.server.services.TagTargetModule.TargetAccess;
import com.pandora.server.services.TaskHistoryModule.TaskVersionRecorder;
import com.pandora.server.services.TaskModule.TaskOrganizationFacts;
import com.pandora.server.services.TaskModule.TaskPermission;
import com.pandora.server.services.TaskModule.TaskResponsibleSuccession;
import com.pandora.server.services.TaskModule.TaskReviewReopener;
import com.pandora.server.services.TaskModule.TaskReviewerResolver;
import com.pandora.server.services.TaskModule.TaskWriteDepartmentLock;
import com.pandora.server.services.UserModule.SessionRevocation;
import com.pandora.server.services.UserModule.UserFacts;
import com.pandora.server.services.UserModule.UserFactsPort;
import com.pandora.server.services.UserModule.UserLifecycleLockPort;
import com.pandora.server.services.shared.ApiException;
import com.pandora.server.services.shared.BusinessDate;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.services.shared.BusinessTime;
import com.pandora.server.services.shared.ErrorCode;
import com.pandora.server.services.shared.organization.OrganizationFacts;
import com.pandora.server.tests.RolePermissionTest.FakePermissionCriteria;
import com.pandora.server.tests.TaskTest.TaskFixture;
import com.pandora.server.tests.shared.ModuleTestConfiguration;
import com.pandora.server.tests.shared.TestDatabaseFixtures;


import com.pandora.server.services.NotificationModule.NotificationOperations;



import com.pandora.server.repositories.TaskRepository.TaskOrganizationJdbcAdapter;



















import com.pandora.server.services.AuditFailureService;
import com.pandora.server.requests.TaskHistoryDtos.*;

import com.pandora.server.requests.TagWrite;
import com.pandora.server.requests.TagView;
import com.pandora.server.controller.GlobalExceptionHandler;
import com.pandora.server.controller.TaskHistoryController;
import com.pandora.server.schema.*;
import com.pandora.server.services.*;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import com.pandora.server.tests.TaskTest.FocusedTaskMysqlApplication;
import org.junit.jupiter.api.*;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.jdbc.test.autoconfigure.AutoConfigureTestDatabase;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.support.GeneratedKeyHolder;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.setup.MockMvcBuilders;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;
import jakarta.persistence.EntityManager;
import java.sql.Statement;
import java.time.*;
import java.util.*;
import java.util.concurrent.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;
import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.*;
import static org.junit.jupiter.api.Assertions.*;
import com.pandora.server.requests.TaskCreateRequest;
import com.pandora.server.requests.TaskEditRequest;
import com.pandora.server.requests.TaskHistoryDtos;
import com.pandora.server.services.TaskHistoryModule.TaskHistoryOperations;
import com.pandora.server.services.TaskModule.TaskOperations;
import com.pandora.server.requests.TaskReviewRequest;
import com.pandora.server.services.TaskUserModule.TaskUserOperations;
import com.pandora.server.services.UserDepartmentModule.OrganizationPersonnelOperations;

@SpringBootTest(classes = FocusedTaskMysqlApplication.class, webEnvironment = SpringBootTest.WebEnvironment.NONE, properties = {
        "spring.config.import=",
        "spring.flyway.enabled=false",
        "spring.jpa.hibernate.ddl-auto=none",
        "spring.datasource.hikari.maximum-pool-size=4"
})
@AutoConfigureTestDatabase(replace = AutoConfigureTestDatabase.Replace.NONE)
@ActiveProfiles("test")
@EnabledIfEnvironmentVariable(named="PANDORA_MYSQL_TEST",matches="true")
@Import({ModuleTestConfiguration.class, TaskHistoryMysqlTest.Beans.class})
@Transactional(propagation = Propagation.NOT_SUPPORTED)
public class TaskHistoryMysqlTest {

    @Autowired TaskHistoryService history;
    @Autowired TaskService tasks;
    @Autowired TaskRepository taskRepository;
    @Autowired TaskResponsibleSuccession succession;
    @Autowired TagService tags;
    @Autowired JdbcTemplate jdbc;
    @Autowired org.springframework.transaction.PlatformTransactionManager transactionManager;
    @Autowired ModuleTestConfiguration.TestUsers users;
    @Autowired TaskVersionRecorder recorder;
    @Autowired TaskPermission permission;
    MockMvc http;
    final Set<Long> taskIds=new HashSet<>(), userIds=new HashSet<>(), tagIds=new HashSet<>();
    final Set<Integer> departmentIds = new HashSet<>(), teamIds = new HashSet<>();
    UserFact admin, founder;
    String adminToken, founderToken;
    static LocalDateTime at(int hour) { return LocalDateTime.of(2026,11,6,hour,17); }
    UserFact user(Role role) {
        var value=users.create(role); userIds.add(value.id());
        TestDatabaseFixtures.upsertUser(jdbc,value.id(),"history_"+UUID.randomUUID(),"历史测试人员",
                role==Role.ADMIN?"管理员":role==Role.FOUNDER?"创始人":"员工");
        if (role != Role.ADMIN && role != Role.FOUNDER) {
            jdbc.update("update app_user set department_id=9100, team_id=null where user_id=?", value.id());
        }
        return value;
    }
    @BeforeEach void setup() {
        TestDatabaseFixtures.requireIsolatedDatabase(jdbc);
        jdbc.update("insert ignore into department(dept_id,dept_name,leader_id,status) "
                + "values (9100,'历史测试部',null,'ENABLED')");
        founder=user(Role.FOUNDER);
        admin=user(Role.ADMIN);
        users.actAs(admin);
        founderToken=users.authorization(founder);
        adminToken=users.authorization(admin);
        var permissions=mock(PermissionService.class);
        when(permissions.currentActor(isNull())).thenThrow(
                new BusinessException("UNAUTHENTICATED",401,"身份验证失败，请重新登录"));
        when(permissions.currentActor(founderToken)).thenReturn(founder);
        when(permissions.currentActor(adminToken)).thenReturn(admin);
        http=MockMvcBuilders.standaloneSetup(new TaskHistoryController(history,permissions))
                .setControllerAdvice(new GlobalExceptionHandler()).build();
    }
    long create() { return create("历史原文"); }
    long create(String name) {
        long id=tasks.create(admin.id(),users.inDepartment(admin.id(), TaskFixture.createRequest(name,at(8),at(10),null,9100))).task().id();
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
    org.springframework.transaction.support.TransactionTemplate tx() {
        return new org.springframework.transaction.support.TransactionTemplate(transactionManager);
    }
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
        for (int id : teamIds) jdbc.update("delete from team where team_id=?", id);
        for (int id : departmentIds) jdbc.update("delete from department where dept_id=?", id);
        for(long id:userIds) {
            jdbc.update("delete from business_audit_log where actor_user_id=?",id);
            jdbc.update("delete from app_user where user_id=?",id);
        }
    }
    // 修改输入：改本方法 create() 生成的基础任务、两次 edit(id,"第二版") 的名称，以及 versions(...) 的页码和每页条数。
    // 基础名称“历史原文”和时间 at(8)/at(10) 由本类 create() 经 TaskFixture.createRequest 生成；编辑时间 at(9)/at(11) 由 edit() 经 TaskFixture.editRequest 生成。
    @Test void versionChainCoversCreateEditReviewAndResubmitThroughAuditRecorder() {
        var employee=user(Role.EMPLOYEE);
        long id=tasks.create(employee.id(),users.inDepartment(employee.id(), TaskFixture.createRequest(
                "版本链",at(8),at(10),null,9100))).task().id();
        taskIds.add(id);
        tasks.edit(employee.id(),id,TaskFixture.editRequest("版本链编辑",at(9),at(11)));
        tasks.review(founder.id(),id,com.pandora.server.requests.TaskReviewRequest.ReviewDecision.REJECT);
        tasks.resubmit(employee.id(),id,TaskFixture.editRequest("版本链重提",at(10),at(12)));
        tasks.review(founder.id(),id,com.pandora.server.requests.TaskReviewRequest.ReviewDecision.ACCEPT);

        assertEquals(5,count(id));
        assertEquals(List.of("TASK_REVIEW","TASK_RESUBMIT","TASK_REVIEW","TASK_UPDATE","TASK_CREATE"),
                jdbc.queryForList("select action_code from task_version where task_id=? "
                        + "order by version_no desc", String.class, id));
    }

    @Test void largeVersionPageOffsetsAreNotTruncatedForOrdinaryOrArchivedHistory() {
        long id=create();
        assertEquals(1, history.versions(admin,id,0,100).items().size());
        var farPage=history.versions(admin,id,30_000_000,100);
        assertTrue(farPage.items().isEmpty());
        assertEquals(1, farPage.total());
        assertTrue(farPage.last());

        int archivedDept = insertDepartment("大页归档部", null);
        long archived=tasks.create(admin.id(),users.inDepartment(admin.id(), TaskFixture.createRequest(
                "大页归档",at(8),at(10),null,archivedDept))).task().id();
        taskIds.add(archived);
        jdbc.update("update department set status='DISABLED' where dept_id=?",archivedDept);
        assertEquals(1, history.archivedVersions(admin,archived,0,100).items().size());
        var archivedFar=history.archivedVersions(admin,archived,30_000_000,100);
        assertTrue(archivedFar.items().isEmpty());
        assertEquals(1, archivedFar.total());
        assertTrue(archivedFar.last());
    }

    @Test void oversizedTaskHistoryPageRejected() {
        long id=create();
        Map<String,Object> taskBefore=jdbc.queryForMap("select * from task where id=?",id);
        long taskCount=jdbc.queryForObject("select count(*) from task",Long.class);
        long archivedCount=jdbc.queryForObject(
                "select count(*) from task where department_id in (select dept_id from department where status='DISABLED')",Long.class);
        for (var call : List.<org.junit.jupiter.api.function.Executable>of(
                () -> history.tasks(admin,null,Integer.MAX_VALUE,20),
                () -> history.archivedTasks(admin,null,Integer.MAX_VALUE,20))) {
            ApiException failure=assertThrows(ApiException.class,call::execute);
            assertEquals(ErrorCode.VALIDATION_FAILED,failure.getCode());
            assertTrue(failure.getFields().containsKey("page"));
        }
        assertEquals(taskCount,jdbc.queryForObject("select count(*) from task",Long.class));
        assertEquals(archivedCount,jdbc.queryForObject(
                "select count(*) from task where department_id in (select dept_id from department where status='DISABLED')",Long.class));
        assertEquals(taskBefore,jdbc.queryForMap("select * from task where id=?",id));
    }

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
        assertEquals("历史原文",tx().execute(status -> recorder.lockedSnapshot(id).name()));
        assertEquals("NOT_FOUND",assertThrows(BusinessException.class,
                ()->recorder.snapshot(999999L)).code());
        tx().executeWithoutResult(status -> assertEquals("NOT_FOUND",
                assertThrows(BusinessException.class,
                        ()->recorder.lockedSnapshot(999999L)).code()));
    }
    @Test void versionSnapshotPreservesAllDayOriginalTimeDirectly() {
        long id=tasks.create(admin.id(), new com.pandora.server.requests.TaskCreateRequest(
                "全天历史", "详情",
                at(8).atOffset(java.time.ZoneOffset.ofHours(8)),
                at(9).atOffset(java.time.ZoneOffset.ofHours(8)),
                null, 9100, true, null, null)).task().id();
        taskIds.add(id);
        var snapshot=recorder.snapshot(id);
        var locked=tx().execute(status -> recorder.lockedSnapshot(id));
        assertTrue(snapshot.allDay());
        assertEquals(snapshot.startTime(),locked.startTime());
        assertEquals(snapshot.endTime(),locked.endTime());
    }
    // 修改输入：改本方法 edit(id,"第二版") 的名称、restore 请求的两个关系开关（此处均为 false），以及 create() 生成的基础任务。
    // 基础名称“历史原文”和时间 at(8)/at(10) 由 create() 经 TaskFixture.createRequest 生成，编辑时间 at(9)/at(11) 由 edit() 经 TaskFixture.editRequest 生成；request() 复用 source 的版本号和令牌。
    @Test void restoreAppendsVersionAndOneSafeAudit() {
        long id=create(); edit(id,"第二版");
        long revisionBefore = jdbc.queryForObject("select revision from conditional_read_revision where scope='tasks'", Long.class);
        var source=oldest(id); var restored=history.restore(admin,id,request(source,false,false));
        assertEquals(revisionBefore + 1, jdbc.queryForObject("select revision from conditional_read_revision where scope='tasks'", Long.class));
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
        long revisionBefore = jdbc.queryForObject("select revision from conditional_read_revision where scope='tasks'", Long.class);
        var ex=assertThrows(BusinessException.class,()->history.restore(admin,id,request(source,false,false)));
        assertEquals(revisionBefore, jdbc.queryForObject("select revision from conditional_read_revision where scope='tasks'", Long.class));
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
        http.perform(get("/api/admin/task-history").header("Authorization",founderToken))
                .andExpect(status().isForbidden());
        http.perform(get("/api/admin/task-history").header("Authorization",adminToken))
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
    @Test void currentV50TaskMatrixIsHieForViewAndSlfForEditOnAllFiveRoles() {
        for (Role role : Role.values()) {
            assertEquals("hie:view:task", jdbc.queryForObject(
                            "select permission_entity_name from role_permission "
                                    + "where role_name=? and operation_name='view' and resource_name='task'",
                            String.class, role.name()),
                    "V50 task view cell for " + role);
            assertEquals("slf:edit:task", jdbc.queryForObject(
                            "select permission_entity_name from role_permission "
                                    + "where role_name=? and operation_name='edit' and resource_name='task'",
                            String.class, role.name()),
                    "V50 task edit cell for " + role);
        }
        assertEquals(5, jdbc.queryForObject("select count(*) from role_permission "
                + "where operation_name='view' and resource_name='task' and permission_entity_name='hie:view:task'",
                Integer.class));
        assertEquals(5, jdbc.queryForObject("select count(*) from role_permission "
                + "where operation_name='edit' and resource_name='task' and permission_entity_name='slf:edit:task'",
                Integer.class));
    }

    @Test void createLateVersionFailureRollsBackAllWritesAndOwnershipConstraintsReject() {
        var employee = user(Role.EMPLOYEE);
        var tag = tags.create(founder, new TagWrite("create-rollback-" + UUID.randomUUID(), "#123456"));
        tagIds.add(tag.tagId());
        int taskCount = jdbc.queryForObject("select count(*) from task", Integer.class);
        int taskUsers = jdbc.queryForObject("select count(*) from task_user", Integer.class);
        int tagTargets = jdbc.queryForObject("select count(*) from tag_target", Integer.class);
        int versions = jdbc.queryForObject("select count(*) from task_version", Integer.class);
        int successfulCreates = jdbc.queryForObject("select count(*) from business_audit_log "
                + "where action_code='TASK_CREATE' and success=true", Integer.class);
        String name = "create-rollback-" + UUID.randomUUID();
        var request = new com.pandora.server.requests.TaskCreateRequest(name, "rollback",
                at(8).atOffset(ZoneOffset.ofHours(8)), at(10).atOffset(ZoneOffset.ofHours(8)),
                List.of(employee.id()), 9100, false, List.of(tag.tagId()), null);
        doThrow(new IllegalStateException("forced create version failure"))
                .when(recorder).record(anyLong(), eq(AuditAction.TASK_CREATE), anyLong(), any());
        assertThrows(IllegalStateException.class, () -> tasks.create(admin.id(), request));
        assertEquals(taskCount, jdbc.queryForObject("select count(*) from task", Integer.class));
        assertEquals(taskUsers, jdbc.queryForObject("select count(*) from task_user", Integer.class));
        assertEquals(tagTargets, jdbc.queryForObject("select count(*) from tag_target", Integer.class));
        assertEquals(versions, jdbc.queryForObject("select count(*) from task_version", Integer.class));
        assertEquals(successfulCreates, jdbc.queryForObject("select count(*) from business_audit_log "
                + "where action_code='TASK_CREATE' and success=true", Integer.class));
        assertEquals(0, jdbc.queryForObject("select count(*) from task where name=?", Integer.class, name));
        reset(recorder);

        long valid = create("ownership-rules-" + UUID.randomUUID());
        long responsible = responsibleOf(valid);
        assertThrows(org.springframework.dao.DataIntegrityViolationException.class,
                () -> jdbc.update("update task set responsible_user_id=null where id=?", valid));
        assertEquals(responsible, responsibleOf(valid), "非空负责人约束拒绝后原行不变");
        assertThrows(org.springframework.dao.DataIntegrityViolationException.class,
                () -> jdbc.update("update task set department_id=null where id=?", valid));
        assertEquals(9100, jdbc.queryForObject("select department_id from task where id=?",
                Integer.class, valid), "非空部门约束拒绝后原行不变");
        String invalidDepartmentName = "ownership-invalid-dept-" + UUID.randomUUID();
        assertThrows(org.springframework.dao.DataIntegrityViolationException.class,
                () -> jdbc.update("insert into task(name,detail,creator_id,department_id,"
                                + "responsible_user_id,start_time,end_time,effective_end_time,status,"
                                + "all_day,created_time,notification_revision) values(?,'x',?,?,?,?,?,?,"
                                + "'IN_PROGRESS',0,?,0)",
                        invalidDepartmentName, admin.id(), Integer.MAX_VALUE, admin.id(),
                        java.sql.Timestamp.from(at(8).toInstant(ZoneOffset.ofHours(8))),
                        java.sql.Timestamp.from(at(10).toInstant(ZoneOffset.ofHours(8))),
                        java.sql.Timestamp.from(at(10).toInstant(ZoneOffset.ofHours(8))),
                        java.sql.Timestamp.from(at(8).toInstant(ZoneOffset.ofHours(8)))));
        assertEquals(0, jdbc.queryForObject("select count(*) from task where name=?",
                Integer.class, invalidDepartmentName), "部门 FK 拒绝后不留下半行");
        String invalidName = "ownership-invalid-" + UUID.randomUUID();
        assertThrows(org.springframework.dao.DataIntegrityViolationException.class,
                () -> jdbc.update("insert into task(name,detail,creator_id,department_id,"
                                + "responsible_user_id,start_time,end_time,effective_end_time,status,"
                                + "all_day,created_time,notification_revision) values(?,'x',?,?,?,?,?,?,"
                                + "'IN_PROGRESS',0,?,0)",
                        invalidName, admin.id(), 9100, Long.MAX_VALUE,
                        java.sql.Timestamp.from(at(8).toInstant(ZoneOffset.ofHours(8))),
                        java.sql.Timestamp.from(at(10).toInstant(ZoneOffset.ofHours(8))),
                        java.sql.Timestamp.from(at(10).toInstant(ZoneOffset.ofHours(8))),
                        java.sql.Timestamp.from(at(8).toInstant(ZoneOffset.ofHours(8)))));
        assertEquals(0, jdbc.queryForObject("select count(*) from task where name=?",
                Integer.class, invalidName), "负责人 FK 拒绝后不留下半行");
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
    @Test void responsibleSuccessionAppendsExactlyOneVersion() {
        SuccessionFixture fixture = successionFixture(true);
        long id = seedSuccessionTask(fixture, TaskStatus.PENDING_REVIEW, fixture.employee.id());
        jdbc.update("insert into task_user(task_id,user_id,display_order,disabled) values (?,?,1,0)",
                id, fixture.head.id());
        jdbc.update("update app_user set status='DISABLED' where user_id=?", fixture.employee.id());

        var changed = succession.succeedIfInvalid(id, fixture.head.id());
        assertTrue(changed.changed());
        assertEquals(fixture.head.id(), changed.responsibleUserId());
        assertEquals(fixture.head.id(), responsibleOf(id));
        assertEquals("PENDING_REVIEW", statusOf(id));
        assertNull(completedOf(id));
        assertEquals(0L, revisionOf(id), "顺延不增加 Notification 轮次");
        assertEquals(1, versionCount(id));
        String snapshot = latestSnapshot(id);
        assertTrue(snapshot.contains("\"departmentId\":" + fixture.departmentId));
        assertTrue(snapshot.contains("\"responsibleUserId\":" + fixture.head.id()));
        assertEquals(1, jdbc.queryForObject(
                "select count(*) from task_user where task_id=? and user_id=? and disabled=0 and display_order=1",
                Integer.class, id, fixture.head.id()), "普通关联与展示顺序保持");
        assertCurrentReviewer(id, fixture.founder.id());

        // 顺延不改内容/标签/普通关联/旧版本字节。
        jdbc.update("update app_user set status='ENABLED', department_id=?, team_id=? where user_id=?",
                fixture.departmentId, fixture.teamId, fixture.employee.id());
        long preserved = seedSuccessionTask(fixture, TaskStatus.PENDING_REVIEW, fixture.employee.id());
        var keptTag = tags.create(founder,
                new TagWrite("succ-tag-" + UUID.randomUUID(), "#123456"));
        tagIds.add(keptTag.tagId());
        tags.mark(new UserFact(fixture.employee.id(), Role.EMPLOYEE),
                TargetType.TASK, preserved, keptTag.tagId(), true);
        jdbc.update("insert into task_user(task_id,user_id,display_order,disabled) values (?,?,4,0)",
                preserved, fixture.head.id());
        long oldVersion = tx().execute(status -> recorder.record(
                fixture.head.id(), AuditAction.TASK_CREATE, preserved, null));
        long versionsBeforeSuccession = versionCount(preserved);
        Task before = taskRepository.findById(preserved).orElseThrow();
        String beforeOldBytes = jdbc.queryForObject(
                "select snapshot_json from task_version where id=?", String.class, oldVersion);
        jdbc.update("update app_user set status='DISABLED' where user_id=?", fixture.employee.id());
        var kept = succession.succeedIfInvalid(preserved, fixture.head.id());
        assertTrue(kept.changed());
        assertEquals(fixture.head.id(), responsibleOf(preserved));
        assertEquals("PENDING_REVIEW", statusOf(preserved));
        assertEquals(versionsBeforeSuccession + 1, versionCount(preserved),
                "一次实际顺延只追加一条版本");
        Task after = taskRepository.findById(preserved).orElseThrow();
        assertEquals(before.getName(), after.getName());
        assertEquals(before.getDetail(), after.getDetail());
        assertEquals(before.getStartTime(), after.getStartTime());
        assertEquals(before.getEndTime(), after.getEndTime());
        assertEquals(before.isAllDay(), after.isAllDay());
        assertEquals(beforeOldBytes, jdbc.queryForObject(
                "select snapshot_json from task_version where id=?", String.class, oldVersion),
                "旧版本字节不得被顺延改写");
        assertEquals(1, jdbc.queryForObject(
                "select count(*) from task_user where task_id=? and user_id=? and disabled=0 and display_order=4",
                Integer.class, preserved, fixture.head.id()));
        assertEquals(1, jdbc.queryForObject(
                "select count(*) from tag_target where target_type='TASK' and target_id=? "
                        + "and tag_id=? and disabled=0", Integer.class, preserved, keptTag.tagId()));
        assertCurrentReviewer(preserved, fixture.founder.id());

        // 跨部门：原任务部门负责人接管，不跟当前人员的新部门负责人。
        int otherDepartment = insertDepartment("跨部门顺延-" + UUID.randomUUID(), null);
        jdbc.update("update app_user set status='ENABLED', department_id=?, team_id=null where user_id=?",
                otherDepartment, fixture.employee.id());
        long crossDepartment = seedSuccessionTask(fixture, TaskStatus.IN_PROGRESS,
                fixture.employee.id());
        var crossed = succession.succeedIfInvalid(crossDepartment, fixture.head.id());
        assertTrue(crossed.changed());
        assertEquals(fixture.head.id(), responsibleOf(crossDepartment),
                "跨部门原任务由原 dept 负责人接管");
        assertEquals("IN_PROGRESS", statusOf(crossDepartment));
        assertCurrentReviewer(crossDepartment, fixture.founder.id());

        jdbc.update("update app_user set status='ENABLED', department_id=?, team_id=null where user_id=?",
                fixture.departmentId, fixture.employee.id());
        long sameDepartment = seedSuccessionTask(fixture, TaskStatus.IN_PROGRESS,
                fixture.employee.id());
        assertEquals(TaskResponsibleSuccession.Outcome.UNCHANGED,
                succession.succeedIfInvalid(sameDepartment, fixture.head.id()).outcome(),
                "同部门换组不换负责人");
        assertEquals(0, versionCount(sameDepartment));
        assertEquals(fixture.employee.id(), responsibleOf(sameDepartment));

        long rootOwned = seedSuccessionTask(fixture, TaskStatus.IN_PROGRESS, admin.id());
        assertEquals(TaskResponsibleSuccession.Outcome.UNCHANGED,
                succession.succeedIfInvalid(rootOwned, fixture.head.id()).outcome(),
                "在职根负责人仍是有效负责人");
        assertEquals(0, versionCount(rootOwned));

        var replay = succession.succeedIfInvalid(id, fixture.head.id());
        assertEquals(TaskResponsibleSuccession.Outcome.UNCHANGED, replay.outcome());
        assertEquals(1, versionCount(id), "重复调用不追加版本");
        assertEquals(snapshot, latestSnapshot(id), "已有版本不被改写");
        assertEquals(fixture.head.id(), responsibleOf(id), "老负责人复职不抢回负责人");

        // 顺延后的 head owner 由当前 Founder 审核人批准；人工审核新增独立版本。
        assertCurrentReviewer(id, fixture.founder.id());
        long versionsBeforeReview = versionCount(id);
        var accepted = tasks.review(fixture.founder.id(), id,
                com.pandora.server.requests.TaskReviewRequest.ReviewDecision.ACCEPT);
        assertEquals(TaskStatus.IN_PROGRESS, accepted.status(),
                "顺延后的 head owner 由 Founder 当前审核人批准");
        long versionsAfterReview = versionCount(id);
        assertEquals(versionsBeforeReview + 1, versionsAfterReview,
                "实际人工审核新增一条版本，不与自动顺延混算");

        // 后续新部门负责人任命不得抢回已顺延 owner；资格动态变为 newHead。
        var newHead = user(Role.DEPARTMENT_HEAD);
        jdbc.update("update app_user set department_id=?, team_id=null where user_id=?",
                fixture.departmentId, newHead.id());
        jdbc.update("update department set leader_id=? where dept_id=?",
                newHead.id(), fixture.departmentId);
        var afterNewHead = succession.succeedIfInvalid(id, newHead.id());
        assertEquals(TaskResponsibleSuccession.Outcome.UNCHANGED, afterNewHead.outcome());
        assertEquals(fixture.head.id(), responsibleOf(id));
        assertEquals(versionsAfterReview, versionCount(id));
        assertCurrentReviewer(preserved, newHead.id());
        var preservedAccepted = tasks.review(newHead.id(), preserved,
                com.pandora.server.requests.TaskReviewRequest.ReviewDecision.ACCEPT);
        assertEquals(TaskStatus.IN_PROGRESS, preservedAccepted.status(),
                "任命后仍 PENDING 的 preserved 任务由 newHead 实际审核");
    }

    @Test void responsibleSuccessionFallsBackToFounderAndFailureRollsBack() {
        SuccessionFixture fixture = successionFixture(false);
        long id = seedSuccessionTask(fixture, TaskStatus.IN_PROGRESS, fixture.employee.id());
        jdbc.update("update app_user set status='DISABLED' where user_id=?", fixture.employee.id());

        var changed = succession.succeedIfInvalid(id, fixture.head.id());
        assertTrue(changed.changed());
        assertEquals(fixture.founder.id(), responsibleOf(id), "无部门负责人时由创始人接任");
        assertEquals(1, versionCount(id));

        long failed = seedSuccessionTask(fixture, TaskStatus.IN_PROGRESS, fixture.employee.id());
        assertThrows(IllegalStateException.class,
                () -> succession.succeedIfInvalid(failed, Long.MAX_VALUE));
        assertEquals(fixture.employee.id(), responsibleOf(failed), "版本失败必须整体回滚负责人");
        assertEquals(0, versionCount(failed), "版本失败不留下半写");
    }

    @Test void completedAndArchivedTasksAreSkippedAndConcurrentReplayAppendsOneVersion() throws Exception {
        SuccessionFixture fixture = successionFixture(true);
        long completed = seedSuccessionTask(fixture, TaskStatus.CLOSED, fixture.employee.id());
        jdbc.update("update app_user set status='DISABLED' where user_id=?", fixture.employee.id());
        assertEquals(TaskResponsibleSuccession.Outcome.SKIPPED,
                succession.succeedIfInvalid(completed, fixture.head.id()).outcome());
        assertEquals(fixture.employee.id(), responsibleOf(completed));
        assertEquals(0, versionCount(completed));

        long toBeClosed = seedSuccessionTask(fixture, TaskStatus.TO_BE_CLOSED,
                fixture.employee.id());
        var closing = succession.succeedIfInvalid(toBeClosed, fixture.head.id());
        assertTrue(closing.changed());
        assertEquals(fixture.head.id(), responsibleOf(toBeClosed));
        assertEquals("TO_BE_CLOSED", statusOf(toBeClosed), "顺延不改待验收状态");
        assertNull(completedOf(toBeClosed), "顺延不写完成时间");
        assertEquals(0L, revisionOf(toBeClosed), "顺延不增加通知轮次");
        assertEquals(1, versionCount(toBeClosed));
        assertCurrentReviewer(toBeClosed, fixture.founder.id());

        long archivedTask = seedSuccessionTask(fixture, TaskStatus.IN_PROGRESS, fixture.employee.id());
        jdbc.update("update department set status='DISABLED' where dept_id=?", fixture.departmentId);
        assertEquals(TaskResponsibleSuccession.Outcome.SKIPPED,
                succession.succeedIfInvalid(archivedTask, fixture.head.id()).outcome());
        assertEquals(fixture.employee.id(), responsibleOf(archivedTask));
        assertEquals(0, versionCount(archivedTask));
        jdbc.update("update department set status='ENABLED' where dept_id=?", fixture.departmentId);

        long concurrent = seedSuccessionTask(fixture, TaskStatus.IN_PROGRESS, fixture.employee.id());
        java.util.concurrent.CountDownLatch ready = new java.util.concurrent.CountDownLatch(2);
        java.util.concurrent.CountDownLatch start = new java.util.concurrent.CountDownLatch(1);
        java.util.concurrent.ExecutorService pool =
                java.util.concurrent.Executors.newFixedThreadPool(2);
        try {
            java.util.concurrent.Callable<String> call = () -> {
                ready.countDown();
                start.await(10, java.util.concurrent.TimeUnit.SECONDS);
                try {
                    return succession.succeedIfInvalid(concurrent, fixture.head.id()).outcome().name();
                } catch (ApiException conflict) {
                    return "CONFLICT";
                }
            };
            var first = pool.submit(call);
            var second = pool.submit(call);
            assertTrue(ready.await(10, java.util.concurrent.TimeUnit.SECONDS));
            start.countDown();
            List<String> outcomes = List.of(first.get(20, java.util.concurrent.TimeUnit.SECONDS),
                    second.get(20, java.util.concurrent.TimeUnit.SECONDS));
            assertEquals(1, outcomes.stream().filter("CHANGED"::equals).count(),
                    "并发只允许一个实际顺延");
            assertEquals(1, versionCount(concurrent), "并发重放只追加一条版本");
            assertEquals(fixture.head.id(), responsibleOf(concurrent));
        } finally {
            pool.shutdownNow();
        }
    }

    private int insertDepartment(String name, Long leaderId) {
        int id = insertWithGeneratedId(
                "insert into department(dept_name,leader_id,status) values (?,?,'ENABLED')", name, leaderId);
        departmentIds.add(id);
        return id;
    }

    private int insertWithGeneratedId(String sql, Object... args) {
        var keys = new GeneratedKeyHolder();
        jdbc.update(connection -> {
            var statement = connection.prepareStatement(sql, Statement.RETURN_GENERATED_KEYS);
            for (int i = 0; i < args.length; i++) statement.setObject(i + 1, args[i]);
            return statement;
        }, keys);
        return Math.toIntExact(keys.getKey().longValue());
    }

    private SuccessionFixture successionFixture(boolean withLeader) {
        var head = user(Role.DEPARTMENT_HEAD);
        var employee = user(Role.EMPLOYEE);
        var founder = this.founder;
        int departmentId = insertDepartment("顺延部", withLeader ? head.id() : null);
        int teamId = insertWithGeneratedId(
                "insert into team(team_name,dept_id,leader_id,status) values (?,?,null,'ENABLED')",
                "顺延组", departmentId);
        teamIds.add(teamId);
        jdbc.update("update app_user set department_id=?, team_id=null, position_name='部门老总' where user_id=?",
                departmentId, head.id());
        jdbc.update("update app_user set department_id=?, team_id=?, position_name='员工' where user_id=?",
                departmentId, teamId, employee.id());
        jdbc.update("update app_user set department_id=null, team_id=null, position_name='创始人' where user_id=?",
                founder.id());
        return new SuccessionFixture(head, employee, founder, departmentId, teamId);
    }

    private long seedSuccessionTask(SuccessionFixture fixture, TaskStatus status, long responsible) {
        Task task = taskRepository.save(Task.create(
                "顺延-" + UUID.randomUUID(), "详情", fixture.employee.id(),
                fixture.departmentId, responsible,
                at(8).toInstant(java.time.ZoneOffset.ofHours(8)),
                at(10).toInstant(java.time.ZoneOffset.ofHours(8)),
                status, at(7).toInstant(java.time.ZoneOffset.ofHours(8))));
        taskIds.add(task.getId());
        return task.getId();
    }

    private long responsibleOf(long taskId) {
        return jdbc.queryForObject("select responsible_user_id from task where id=?", Long.class, taskId);
    }

    private String statusOf(long taskId) {
        return jdbc.queryForObject("select status from task where id=?", String.class, taskId);
    }

    private void assertCurrentReviewer(long taskId, long expected) {
        var task = taskRepository.findById(taskId).orElseThrow();
        assertEquals(java.util.Optional.of(expected), permission.currentReviewer(task),
                "当前审核人必须按顺延后的 owner 实时解析");
    }

    private java.time.Instant completedOf(long taskId) {
        java.sql.Timestamp value = jdbc.queryForObject(
                "select completed_time from task where id=?", java.sql.Timestamp.class, taskId);
        return value == null ? null : value.toInstant();
    }

    private long revisionOf(long taskId) {
        return jdbc.queryForObject("select notification_revision from task where id=?", Long.class, taskId);
    }

    private long versionCount(long taskId) {
        return jdbc.queryForObject("select count(*) from task_version where task_id=?", Long.class, taskId);
    }

    private String latestSnapshot(long taskId) {
        return jdbc.queryForObject("select snapshot_json from task_version where task_id=? "
                + "order by version_no desc limit 1", String.class, taskId);
    }

    private record SuccessionFixture(UserFact head, UserFact employee, UserFact founder,
                                     int departmentId, int teamId) {
    }

    @Test void restoreRequiresAdminAndCurrentResponsibleWhileArchiveUsesDedicatedReadOnlyRoute() {
        SuccessionFixture fixture = successionFixture(true);
        UserFact founderActor = new UserFact(fixture.founder.id(), Role.FOUNDER);

        long adminTask = tasks.create(admin.id(), users.inDepartment(admin.id(), TaskFixture.createRequest(
                "管理员任务", at(8), at(10), null, fixture.departmentId))).task().id();
        taskIds.add(adminTask);
        tasks.edit(admin.id(), adminTask, TaskFixture.editRequest("管理员第二版", at(9), at(11)));
        assertEquals(1, history.tasks(admin, "管理员", 0, 20).total(),
                "普通历史目录也必须经 TaskRepository 当前边界 getter");
        var versions = history.versions(admin, adminTask, 0, 20).items();
        long oldest = versions.get(versions.size() - 1).id();
        var restoreView = history.detail(admin, adminTask, oldest);
        assertTrue(restoreView.canRestore(), "管理员本人负责且可编辑的任务可恢复");
        history.restore(admin, adminTask, new TaskHistoryRestoreRequest(
                oldest, restoreView.currentToken(), false, false));
        assertEquals("管理员任务", history.detail(admin, adminTask, oldest).snapshot().name());
        assertEquals(3, count(adminTask), "恢复只追加一个新版本");

        long employeeTask = tasks.create(fixture.employee.id(), users.inDepartment(fixture.employee.id(), TaskFixture.createRequest(
                "员工任务", at(8), at(10), null, fixture.departmentId))).task().id();
        taskIds.add(employeeTask);
        tasks.edit(fixture.employee.id(), employeeTask,
                TaskFixture.editRequest("员工第二版", at(9), at(11)));
        var employeeVersions = history.versions(admin, employeeTask, 0, 20).items();
        long employeeOldest = employeeVersions.get(employeeVersions.size() - 1).id();
        var employeeView = history.detail(admin, employeeTask, employeeOldest);
        assertFalse(employeeView.canRestore(), "非当前负责人的管理员只能读历史");
        BusinessException denied = assertThrows(BusinessException.class,
                () -> history.restore(admin, employeeTask, new TaskHistoryRestoreRequest(
                        employeeOldest, employeeView.currentToken(), false, false)));
        assertEquals("FORBIDDEN", denied.code());

        tasks.review(founderActor.id(), adminTask,
                com.pandora.server.requests.TaskReviewRequest.ReviewDecision.ACCEPT);
        tasks.terminate(admin.id(), adminTask);
        tasks.review(founderActor.id(), adminTask,
                com.pandora.server.requests.TaskReviewRequest.ReviewDecision.ACCEPT);
        var closedView = history.detail(admin, adminTask, oldest);
        assertFalse(closedView.canRestore(), "已完成任务不可恢复");
        BusinessException closed = assertThrows(BusinessException.class,
                () -> history.restore(admin, adminTask, new TaskHistoryRestoreRequest(
                        oldest, closedView.currentToken(), false, false)));
        assertEquals("STATE_CONFLICT", closed.code());

        int archivedDept = insertDepartment("归档部", fixture.head.id());
        long archivedId = tasks.create(admin.id(), users.inDepartment(admin.id(), TaskFixture.createRequest(
                "归档历史", at(8), at(10), null, archivedDept))).task().id();
        taskIds.add(archivedId);
        jdbc.update("update department set status='DISABLED' where dept_id=?", archivedDept);

        assertEquals(1, history.archivedTasks(admin, "归档", 0, 20).total());
        assertThrows(BusinessException.class,
                () -> history.archivedTasks(founderActor, null, 0, 20));
        assertThrows(BusinessException.class, () -> history.versions(admin, archivedId, 0, 20));
        var archivedVersions = history.archivedVersions(admin, archivedId, 0, 20);
        assertEquals(1, archivedVersions.items().size());
        var archivedDetail = history.archivedDetail(
                admin, archivedId, archivedVersions.items().get(0).id());
        assertFalse(archivedDetail.canRestore(), "归档历史永远只读");
        assertEquals("归档历史", archivedDetail.snapshot().name());
        assertThrows(BusinessException.class, () -> history.archivedVersions(
                founderActor, archivedId, 0, 20));
    }

    @Test void restoreOldUnknownOwnershipKeepsCurrentDepartmentAndResponsible() {
        SuccessionFixture fixture = successionFixture(true);
        long id = tasks.create(admin.id(), users.inDepartment(admin.id(), TaskFixture.createRequest(
                "未知归属原版", at(8), at(10), null, fixture.departmentId))).task().id();
        taskIds.add(id);
        tasks.edit(admin.id(), id, TaskFixture.editRequest("未知归属新版", at(9), at(11)));
        Task current = taskRepository.findById(id).orElseThrow();
        var unknown = new TaskHistorySnapshot(
                "未知归属恢复", "历史内容", current.getStartTime().toString(),
                current.getEndTime().toString(), false, "PENDING_REVIEW", null,
                admin.id(), "管理员", current.getCreatedTime().toString(),
                null, null, false, List.of(), List.of());
        long versionNo = jdbc.queryForObject(
                "select max(version_no) from task_version where task_id=?", Long.class, id) + 1;
        jdbc.update("insert into task_version(task_id,version_no,recorded_at,actor_user_id,actor_name,"
                        + "action_code,change_summary,snapshot_json,content_hash) values (?,?,now(),?,?,?,?,?,?)",
                id, versionNo, admin.id(), "管理员", "TASK_CREATE", "未知归属",
                recorder.encode(unknown), recorder.token(unknown));
        long unknownId = jdbc.queryForObject(
                "select id from task_version where task_id=? and version_no=?", Long.class, id, versionNo);
        tasks.edit(admin.id(), id, TaskFixture.editRequest("未知归属后续", at(10), at(12)));

        var view = history.detail(admin, id, unknownId);
        assertTrue(view.canRestore());
        history.restore(admin, id, new TaskHistoryRestoreRequest(
                unknownId, view.currentToken(), false, false));

        Task after = taskRepository.findById(id).orElseThrow();
        assertEquals(fixture.departmentId, after.getDepartmentId());
        assertEquals(admin.id(), after.getResponsibleUserId());
        assertEquals("未知归属恢复", after.getName());
    }

    @Test void restoreFailureRollsBackAndConcurrentSameTokenHasSingleWinner() throws Exception {
        SuccessionFixture fixture = successionFixture(true);
        long failed = tasks.create(admin.id(), users.inDepartment(admin.id(), TaskFixture.createRequest(
                "失败恢复原版", at(8), at(10), null, fixture.departmentId))).task().id();
        taskIds.add(failed);
        tasks.edit(admin.id(), failed, TaskFixture.editRequest("失败恢复新版", at(9), at(11)));
        var failedVersions = history.versions(admin, failed, 0, 20).items();
        var failedSource = history.detail(admin, failed, failedVersions.get(1).id());
        long before = count(failed);
        doThrow(new IllegalStateException("forced restore version failure"))
                .when(recorder).record(anyLong(), eq(AuditAction.TASK_RESTORE), eq(failed), anyLong());
        assertThrows(IllegalStateException.class, () -> history.restore(admin, failed,
                new TaskHistoryRestoreRequest(failedSource.version().id(),
                        failedSource.currentToken(), false, false)));
        assertEquals(before, count(failed), "失败不追加版本");
        assertEquals("失败恢复新版",
                history.detail(admin, failed, failedVersions.get(0).id()).snapshot().name(),
                "失败恢复不能留下内容半写");
        reset(recorder);

        long concurrent = tasks.create(admin.id(), users.inDepartment(admin.id(), TaskFixture.createRequest(
                "并发恢复原版", at(8), at(10), null, fixture.departmentId))).task().id();
        taskIds.add(concurrent);
        tasks.edit(admin.id(), concurrent, TaskFixture.editRequest("并发恢复新版", at(9), at(11)));
        var concurrentVersions = history.versions(admin, concurrent, 0, 20).items();
        var source = history.detail(admin, concurrent, concurrentVersions.get(1).id());
        var request = new TaskHistoryRestoreRequest(source.version().id(),
                source.currentToken(), false, false);
        java.util.concurrent.CountDownLatch ready = new java.util.concurrent.CountDownLatch(2);
        java.util.concurrent.CountDownLatch start = new java.util.concurrent.CountDownLatch(1);
        java.util.concurrent.ExecutorService pool =
                java.util.concurrent.Executors.newFixedThreadPool(2);
        try {
            java.util.concurrent.Callable<Boolean> call = () -> {
                ready.countDown();
                start.await(10, java.util.concurrent.TimeUnit.SECONDS);
                try {
                    history.restore(admin, concurrent, request);
                    return true;
                } catch (BusinessException conflict) {
                    return false;
                }
            };
            var first = pool.submit(call);
            var second = pool.submit(call);
            assertTrue(ready.await(10, java.util.concurrent.TimeUnit.SECONDS));
            start.countDown();
            long winners = List.of(first.get(20, java.util.concurrent.TimeUnit.SECONDS),
                    second.get(20, java.util.concurrent.TimeUnit.SECONDS)).stream()
                    .filter(Boolean::booleanValue).count();
            assertEquals(1, winners, "同一 token 并发恢复只允许一个成功");
            assertEquals(3, count(concurrent), "并发恢复只追加一个新版本");
            long latest = history.versions(admin, concurrent, 0, 20).items().get(0).id();
            assertEquals("并发恢复原版",
                    history.detail(admin, concurrent, latest).snapshot().name());
        } finally {
            pool.shutdownNow();
        }
    }

    @Test void administratorWhoIsNotCurrentResponsibleCannotRestoreEmployeeTask() {
        var employee=user(Role.EMPLOYEE);
        long id=tasks.create(employee.id(),users.inDepartment(employee.id(), TaskFixture.createRequest("员工原文",at(8),at(10),null,9100))).task().id();
        taskIds.add(id);
        tasks.edit(employee.id(),id,TaskFixture.editRequest("员工新版本",at(9),at(11)));
        var source=oldest(id);
        assertEquals("PENDING_REVIEW",source.snapshot().status());
        int before=(int)count(id);
        assertEquals("FORBIDDEN",assertThrows(BusinessException.class,
                ()->history.restore(admin,id,request(source,false,false))).code());
        assertEquals("员工新版本",taskRepository.findById(id).orElseThrow().getName());
        assertEquals(before,count(id));
    }

    @TestConfiguration(proxyBeanMethods = false)
    public static class Beans {
        @Bean com.pandora.server.services.shared.ConditionalReadRevisions conditionalReadRevisions(JdbcTemplate jdbc) {
            return new com.pandora.server.services.shared.ConditionalReadRevisions(jdbc);
        }
        @Bean com.pandora.server.services.NotificationModule.OrganizationFactCorrection factCorrection() {
            return mock(com.pandora.server.services.NotificationModule.OrganizationFactCorrection.class);
        }
        @Bean com.pandora.server.repositories.shared.PersistenceContextRepository persistenceContext(jakarta.persistence.EntityManager em) {
            return new com.pandora.server.repositories.shared.PersistenceContextRepository(em);
        }
        @Bean com.pandora.server.services.TaskModule.TaskHandoverOperations taskHandoverOperations() {
            return mock(com.pandora.server.services.TaskModule.TaskHandoverOperations.class);
        }

        @Bean BusinessTime businessTime() {
            return new BusinessTime(Clock.fixed(Instant.parse("2026-11-06T02:00:00Z"),
                    ZoneId.of("Asia/Shanghai")), ZoneOffset.ofHours(8));
        }

        @Bean TaskOrganizationFacts taskOrganizationFacts(JdbcTemplate jdbc) {
            return new TaskOrganizationJdbcAdapter(jdbc);
        }

        @Bean OrganizationHierarchy organizationHierarchy(TaskOrganizationFacts facts) {
            return new OrganizationHierarchy(facts);
        }

        @Bean TaskReviewerResolver taskReviewerResolver(TaskOrganizationFacts facts,
                                                        OrganizationHierarchy hierarchy) {
            return new TaskReviewerResolver(facts, hierarchy);
        }

        @Bean TaskPermission taskPermission(TaskOrganizationFacts facts,
                                            OrganizationHierarchy hierarchy,
                                            TaskReviewerResolver reviewers,
                                            TaskUserRepository taskUsers) {
            return new TaskPermission(facts, hierarchy, reviewers, taskUsers,
                    FakePermissionCriteria.authoritativeMatrix());
        }

        @Bean OrganizationFacts organizationFacts(ModuleTestConfiguration.TestUsers users,
                                                  JdbcTemplate jdbc) {
            return new OrganizationFacts() {
                public boolean userExists(long userId) { return users.find(userId).isPresent(); }
                public Optional<UserFact> findUserFact(long userId) { return users.find(userId); }
                public boolean teamExists(int teamId) {
                    Integer n=jdbc.queryForObject("select count(*) from team where team_id=? and status='ENABLED'",
                            Integer.class, teamId);
                    return n != null && n > 0;
                }
                public Integer departmentOfTeam(int teamId) {
                    return jdbc.query("select dept_id from team where team_id=?", (rs,n)->rs.getInt(1), teamId)
                            .stream().findFirst().orElse(null);
                }
                public boolean userInDepartment(long userId, int departmentId) { return false; }
                public boolean leadsDepartment(int departmentId, long userId) { return false; }
                public boolean ownsTeam(int teamId, long userId) { return false; }
            };
        }

        @Bean TagRepository tagRepository(EntityManager em) { return new TagRepository(em); }
        @Bean TagTargetRepository tagTargetRepository(EntityManager em) { return new TagTargetRepository(em); }
        @Bean BusinessAuditLogRepository businessAuditLogRepository(EntityManager em) {
            return new BusinessAuditLogRepository(em);
        }
        @Bean JournalRepository journalRepository(EntityManager em) { return new JournalRepository(em); }
        @Bean BusinessDate businessDate() {
            return new BusinessDate(Clock.fixed(Instant.parse("2026-10-05T02:00:00Z"),
                    ZoneOffset.UTC), "+08:00");
        }
        @Bean JournalAccess journalAccess() { return mock(JournalAccess.class); }
        @Bean com.pandora.server.services.JournalWriteService journalWriteService(JournalWriter writer) {
            return new com.pandora.server.services.JournalWriteService(writer);
        }
        @Bean UserLifecycleLockPort userLifecycleLock() { return ignored -> { }; }
        @Bean JournalWriter journalWriter(JournalRepository journals, UserFactsPort users,
                                         JournalAccess access, BusinessDate dates,
                                         UserLifecycleLockPort lock, TagRepository tags,
                                         TagTargetRepository tagTargets,
                                         AdminAuditRecorder audit) {
            return new JournalWriter(journals, users, access, dates, lock, tags, tagTargets, audit);
        }
        @Bean TaskVersionRepository taskVersionRepository(EntityManager em, JdbcTemplate jdbc) {
            return new TaskVersionRepository(em, jdbc);
        }

        @Bean AuditAppender auditAppender(BusinessAuditLogRepository logs,
                                          AuditActorFactsPort actors, BusinessTime time) {
            return new AuditAppender(logs, actors, time);
        }

        @Bean AuditFailureService auditFailureWriter(AuditAppender appender) {
            return new AuditFailureService(appender);
        }

        @Bean AdminAuditRecorder adminAuditRecorder(AuditAppender appender,
                                                    AuditFailureService writer) {
            return new JpaAdminAuditRecorder(appender, writer);
        }

        @Bean NotificationOperations taskNotificationService() {
            return mock(NotificationOperations.class);
        }

        @Bean TaskWriteDepartmentLock taskWriteDepartmentLock(TaskRepository tasks,
                                                              DepartmentRepository departments) {
            return new TaskWriteDepartmentLock(tasks, departments);
        }

        @Bean TaskVersionRecorder taskVersionRecorder(JdbcTemplate jdbc, EntityManager em,
                                                      BusinessTime time,
                                                      AuditActorFactsPort actors,
                                                      TaskRepository tasks,
                                                      TaskVersionRepository versions,
                                                      TaskWriteDepartmentLock writeLock) {
            return spy(new TaskVersionRecorder(new com.pandora.server.repositories.shared.PersistenceContextRepository(em), time, actors, tasks, versions, writeLock));
        }

        @Bean TaskReviewReopener taskReviewReopener(TaskRepository tasks,
                                                    TaskPermission permission,
                                                    NotificationOperations notifications,
                                                    TaskWriteDepartmentLock writeLock) {
            return new TaskReviewReopener(tasks, permission, notifications, writeLock);
        }

        @Bean TagProjection tagProjection(TagTargetRepository tagTargets) {
            return new TagProjection(tagTargets);
        }

        @Bean TaskTopOrderService taskTopOrderCleaner(TaskUserRepository relations) {
            return new TaskTopOrderService(relations);
        }

        @Bean OrganizationPersonnelOperations organizationPersonnelOperations(
                UserRepository users, DepartmentRepository departments, TeamRepository teams,
                UserLifecycleLockPort userLifecycleLock,
                EntityManager em, TaskTopOrderService orderCleaner) {
            OrganizationWriteGuardRepository writeGuard = mock(OrganizationWriteGuardRepository.class);
            when(writeGuard.lock()).thenReturn(1);
            return new OrganizationPersonnelOperations(users, departments, teams, writeGuard,
                    userLifecycleLock, new com.pandora.server.repositories.shared.PersistenceContextRepository(em), new OrganizationCommandPermission(),
                    mock(com.pandora.server.services.NotificationModule.OrganizationResourceRepairPort.class),
                    mock(SessionRevocation.class), AdminAuditRecorder.NOOP, orderCleaner);
        }

        @Bean
        OrganizationPersonnelService organizationPersonnelService(OrganizationPersonnelOperations operations) {
            return new OrganizationPersonnelService(operations);
        }

        @Bean DepartmentService departmentService(DepartmentRepository departments,
                                                  OrganizationPersonnelOperations personnel,
                                                  ModuleTestConfiguration.TestUsers users) {
            PermissionService permissions = mock(PermissionService.class);
            when(permissions.criterion(Role.ADMIN, PermissionOperation.edit,
                    PermissionResource.dept)).thenReturn(PermissionCriterion.mng);
            return new DepartmentService(departments, mock(UserFacts.class), permissions,
                    users, personnel,
                    new OrganizationCommandPermission(), AdminAuditRecorder.NOOP);
        }

        @Bean TaskUserService taskUserService(TaskUserRepository relations, TaskRepository tasks,
                                              TaskPermission permission,
                                              OrganizationFacts organization,
                                              BusinessTime time, TagProjection projection,
                                              AdminAuditRecorder audit,
                                              NotificationOperations notifications,
                                              TaskWriteDepartmentLock writeLock) {
            return new TaskUserService(new com.pandora.server.services.TaskUserModule.TaskUserOperations(relations, tasks, permission, organization, time,
                    ignored -> { }, projection, audit, notifications, writeLock));
        }

        @Bean TargetAccess targetAccess(EntityManager em, TaskRepository tasks,
                                        TaskPermission permission, JournalAccess journalAccess,
                                        UserFactsPort users, BusinessDate businessDate,
                                        TaskWriteDepartmentLock writeLock) {
            return new TargetAccess(new com.pandora.server.repositories.JournalRepository.JournalRepository(em), tasks, permission, journalAccess, users, businessDate,
                    writeLock);
        }

        @Bean TagService tagService(TagRepository tags, TagTargetRepository tagTargets,
                                    TargetAccess targets,
                                    AdminAuditRecorder audit, TaskReviewReopener review) {
            return new TagService(tags, tagTargets, targets, audit, review);
        }

        @Bean TaskService taskService(TaskRepository tasks, TaskPermission permission,
                                      TaskOrganizationFacts facts,
                                      OrganizationHierarchy hierarchy,
                                      TaskReviewerResolver reviewers,
                                      TaskUserService taskUsers, BusinessTime time,
                                      TagProjection projection, TagRepository tagRepository,
                                      TagTargetRepository tagTargetRepository,
                                      AdminAuditRecorder audit,
                                      NotificationOperations notifications,
                                      TaskWriteDepartmentLock writeLock) {
            return new TaskService(new com.pandora.server.services.TaskModule.TaskOperations(tasks, permission, facts, hierarchy, reviewers, (com.pandora.server.services.TaskUserModule.TaskUserOperations) org.springframework.test.util.ReflectionTestUtils.getField(taskUsers, "operations"),
                    time, projection, tagRepository, tagTargetRepository, audit, notifications,
                    writeLock));
        }

        @Bean TaskHistoryService taskHistoryService(TaskUserRepository relations,
                                                    TaskVersionRecorder versions,
                                                    TaskVersionRepository versionRows,
                                                    TaskRepository tasks, TaskService taskService,
                                                    TaskUserService taskUsers, TagService tags,
                                                    TagRepository tagRepository,
                                                    TaskReviewReopener review,
                                                    AdminAuditRecorder audit, EntityManager em,
                                                    BusinessTime time, TaskPermission permission,
                                                    TaskOrganizationFacts organization,
                                                    TaskWriteDepartmentLock writeLock) {
            return new TaskHistoryService(new com.pandora.server.services.TaskHistoryModule.TaskHistoryOperations(relations, versions, versionRows, tasks,
                    (com.pandora.server.services.TaskModule.TaskOperations) org.springframework.test.util.ReflectionTestUtils.getField(taskService, "operations"),
                    (com.pandora.server.services.TaskUserModule.TaskUserOperations) org.springframework.test.util.ReflectionTestUtils.getField(taskUsers, "operations"), tags, tagRepository, review, audit, new com.pandora.server.repositories.shared.PersistenceContextRepository(em), time, permission,
                    organization, writeLock));
        }

        @Bean TaskResponsibleSuccession taskResponsibleSuccession(TaskRepository tasks,
                                                                  TaskOrganizationFacts facts,
                                                                  OrganizationHierarchy hierarchy,
                                                                  TaskVersionRecorder versions,
                                                                  TaskWriteDepartmentLock writeLock) {
            return new TaskResponsibleSuccessionService(tasks, facts, hierarchy, versions,
                    writeLock);
        }
    }
}
