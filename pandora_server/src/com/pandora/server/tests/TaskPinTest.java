package com.pandora.server.tests;

import com.pandora.server.repositories.*;
import com.pandora.server.services.*;
import com.pandora.server.schema.*;
import com.pandora.server.ports.UserLifecycleLockPort;
import com.pandora.server.requests.*;
import com.pandora.server.controller.*;
import java.time.*;
import java.util.*;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.data.jpa.test.autoconfigure.DataJpaTest;
import org.springframework.boot.jdbc.test.autoconfigure.AutoConfigureTestDatabase;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.jdbc.Sql;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.util.ReflectionTestUtils;
import org.springframework.data.domain.PageRequest;
import org.springframework.test.web.servlet.setup.MockMvcBuilders;
import org.springframework.http.MediaType;
import org.springframework.http.converter.json.JacksonJsonHttpMessageConverter;
import tools.jackson.databind.json.JsonMapper;
import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;
import static org.mockito.ArgumentMatchers.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@DataJpaTest(properties = {
        "spring.config.import=",
        "spring.flyway.enabled=false",
        "spring.jpa.hibernate.ddl-auto=none",
        "spring.jpa.database-platform=org.hibernate.community.dialect.SQLiteDialect",
        "spring.datasource.hikari.maximum-pool-size=2",
        "spring.datasource.hikari.minimum-idle=1",
        "spring.datasource.hikari.pool-name=pandora-q115-sqlite-pool"
})
@AutoConfigureTestDatabase(replace = AutoConfigureTestDatabase.Replace.NONE)
@Sql(statements = {
        "DROP TABLE IF EXISTS task_pin",
        "CREATE TABLE task_pin (id INTEGER PRIMARY KEY AUTOINCREMENT,user_id BIGINT NOT NULL,task_id BIGINT NOT NULL,disabled BOOLEAN NOT NULL DEFAULT 0,UNIQUE(user_id,task_id))",
        "DROP TABLE IF EXISTS task_user",
        "DROP TABLE IF EXISTS app_user",
        "DROP TABLE IF EXISTS task",
        "CREATE TABLE app_user (user_id BIGINT PRIMARY KEY, real_name TEXT, username TEXT, status TEXT, phone TEXT)",
        "CREATE TABLE task ("
                + "id INTEGER PRIMARY KEY AUTOINCREMENT, "
                + "name VARCHAR(200) NOT NULL, detail TEXT, "
                + "creator_id BIGINT NOT NULL, "
                + "start_time TIMESTAMP NOT NULL, end_time TIMESTAMP NOT NULL, "
                + "completed_time TIMESTAMP, "
                + "status VARCHAR(16) NOT NULL, "
                + "all_day BOOLEAN NOT NULL DEFAULT 0, "
                + "effective_end_time TIMESTAMP NOT NULL, "
                + "notification_revision BIGINT NOT NULL DEFAULT 0, active_request_notification_id BIGINT, "
                + "created_time TIMESTAMP NOT NULL, "
                + "disabled BOOLEAN NOT NULL DEFAULT 0)",
        "CREATE TABLE task_user ("
                + "id INTEGER PRIMARY KEY AUTOINCREMENT, task_id BIGINT NOT NULL, "
                + "user_id BIGINT NOT NULL, display_order INTEGER, "
                + "disabled BOOLEAN NOT NULL DEFAULT 0, "
                + "UNIQUE (task_id, user_id), UNIQUE (user_id, display_order))"
})
class TaskPinTest {
    static final String URL="jdbc:sqlite:file:task-pins-"+UUID.randomUUID()+"?mode=memory&cache=shared";
    @DynamicPropertySource static void db(DynamicPropertyRegistry r) {
        r.add("spring.datasource.url",()->URL); r.add("spring.datasource.driver-class-name",()->"org.sqlite.JDBC");
    }
    @Autowired TaskRepository tasks;
    @Autowired TaskPinRepository pins;
    @Autowired JdbcTemplate jdbc;
    TaskPermission permission=mock(TaskPermission.class);
    UserLifecycleLockPort users=mock(UserLifecycleLockPort.class);

    private long task(String name, String status, int due, long creator) {
        jdbc.update("INSERT INTO task(name,detail,creator_id,start_time,end_time,effective_end_time,status,all_day,created_time,disabled,notification_revision) VALUES (?,?,?,?,?,?,?,0,?,0,0)",
            name,"body",creator,java.sql.Timestamp.from(at(1)),java.sql.Timestamp.from(at(due)),
            java.sql.Timestamp.from(at(due)),status,java.sql.Timestamp.from(at(1)));
        return jdbc.queryForObject("SELECT MAX(id) FROM task",Long.class);
    }
    private Instant at(int day) {return LocalDate.of(2026,11,day).atStartOfDay(ZoneOffset.UTC).toInstant();}
    private TaskPinService writer() {return new TaskPinService(pins,tasks,permission,users);}
    private TaskService reader() {
        var facts=mock(TaskActorFacts.class);
        when(facts.findUserFact(anyLong())).thenAnswer(i->Optional.of(new PermissionEvaluator.UserFact(i.getArgument(0),Role.EMPLOYEE)));
        var tagRepo=mock(TagRepository.class);
        var service=new TaskService(tasks,permission,facts,mock(TaskReviewPolicy.class),mock(TaskUserService.class),
                mock(RelationLifecycleService.class),new BusinessTime(Clock.systemUTC(),ZoneOffset.UTC),new TagProjection(tagRepo));
        ReflectionTestUtils.setField(service,"pins",pins);
        when(permission.viewScope(anyLong())).thenReturn(new TaskPermission.TaskViewScope(true,true,List.of(),List.of()));
        when(permission.canViewPersonCalendar(anyLong(),anyLong())).thenReturn(true);
        return service;
    }
    private PageResult<TaskSummaryResponse> read(TaskService service,long user,boolean personal,int page,int size) {
        return service.list(user,List.of(TaskStatus.values()),null,null,null,false,null,false,personal,page,size);
    }
    @Test void isolatedPersistence() {
        long id=task("keep","IN_PROGRESS",2,1);
        jdbc.update("INSERT INTO task_user(task_id,user_id,display_order,disabled) VALUES (?,1,3,0)",id);
        when(permission.canView(anyLong(),anyLong(),anyLong())).thenReturn(true);
        var before=jdbc.queryForList("SELECT * FROM task");
        var relation=jdbc.queryForList("SELECT * FROM task_user");
        writer().setPinned(1,id,true);writer().setPinned(1,id,true);
        assertEquals(1,jdbc.queryForObject("SELECT COUNT(*) FROM task_pin",Integer.class));
        var service=reader();assertTrue(read(service,1,true,0,20).items().get(0).pinned());
        assertFalse(read(service,2,true,0,20).items().get(0).pinned());
        writer().setPinned(1,id,false);writer().setPinned(1,id,false);
        assertTrue(pins.findByUserIdAndTaskId(1L,id).orElseThrow().isDisabled());
        assertFalse(read(reader(),1,true,0,20).items().get(0).pinned());
        assertEquals(1,jdbc.queryForObject("SELECT COUNT(*) FROM task_pin",Integer.class));
        assertEquals(before,jdbc.queryForList("SELECT * FROM task"));
        assertEquals(relation,jdbc.queryForList("SELECT * FROM task_user"));
    }
    @Test void authorizationAndValidation() throws Exception {
        long id=task("private","IN_PROGRESS",2,1);
        assertThrows(ApiException.class,()->writer().setPinned(2,id,true));
        jdbc.update("UPDATE task SET disabled=1 WHERE id=?",id);
        assertThrows(ApiException.class,()->writer().setPinned(1,id,true));
        assertEquals(0,jdbc.queryForObject("SELECT COUNT(*) FROM task_pin",Integer.class));
        var auth=mock(PermissionService.class);
        when(auth.currentActor(isNull())).thenThrow(ApiException.unauthenticated());
        when(auth.currentActor("valid")).thenReturn(new PermissionEvaluator.UserFact(1,Role.EMPLOYEE));
        var service=mock(TaskPinService.class);
        var mapper=JsonMapper.builder().findAndAddModules();UserRequestJsonStrictness.configure(mapper);
        var mvc=MockMvcBuilders.standaloneSetup(new TaskPinController(service,auth,mock(RelationReadGate.class)))
                .setControllerAdvice(new GlobalExceptionHandler())
                .setMessageConverters(new JacksonJsonHttpMessageConverter(mapper)).build();
        mvc.perform(put("/api/tasks/1/pin").contentType(MediaType.APPLICATION_JSON).content("{\"pinned\":true}"))
            .andExpect(status().isUnauthorized());
        for(String body:List.of("{}","{\"pinned\":null}","{\"pinned\":true,\"userId\":2}")) {
            mvc.perform(put("/api/tasks/1/pin").header("Authorization","valid").contentType(MediaType.APPLICATION_JSON).content(body))
                .andExpect(status().isBadRequest());
        }
        verifyNoInteractions(service);
    }
    // 修改输入：改本方法四个 task(...) 的创建者/状态/截止日、两处置顶任务编号，以及 read(...) 的页大小和筛选条件。
    // 置顶任务须在筛选后、分页前先于未置顶任务；改任务或页大小后同步调整 total、页序列和筛选结果断言。
    @Test void filteredPagination() {
        long first=task("match-one","IN_PROGRESS",2,1);
        long second=task("match-two","IN_PROGRESS",3,1);
        long pinned=task("match-three","CLOSED",4,1);
        long wrong=task("exclude","CLOSED",5,9);
        for(long id:List.of(pinned,wrong)) pins.save(TaskPin.create(1,id));
        var service=reader();
        assertEquals(pinned,read(service,1,true,0,1).items().get(0).id());
        var ids=new ArrayList<Long>();
        for(int page=0;page<4;page++) {var result=read(service,1,true,page,1);assertEquals(4,result.total());ids.add(result.items().get(0).id());}
        assertEquals(List.of(pinned,wrong,first,second),ids,"置顶先在过滤集合内排序，再按原四键顺序分页");
        assertEquals(4,new HashSet<>(ids).size());
        var filtered=service.list(1,List.of(TaskStatus.CLOSED),"match",at(1),at(4),false,null,true,true,0,20);
        assertEquals(List.of(pinned),filtered.items().stream().map(TaskSummaryResponse::id).toList());assertEquals(1,filtered.total());
        when(permission.viewScope(1)).thenReturn(new TaskPermission.TaskViewScope(false,true,List.of(1L),List.of()));
        assertEquals(List.of(pinned,first,second),read(service,1,true,0,20).items().stream().map(TaskSummaryResponse::id).toList());
        jdbc.update("UPDATE task SET disabled=1 WHERE id=?",pinned);
        assertEquals(List.of(first,second),read(service,1,true,0,20).items().stream().map(TaskSummaryResponse::id).toList());
        when(permission.viewScope(1)).thenReturn(new TaskPermission.TaskViewScope(false,false,List.of(),List.of()));
        assertTrue(read(service,1,true,0,20).items().isEmpty());
        // Expanded people-keyword query uses the same pin-first order and filters.
        jdbc.update("INSERT INTO app_user VALUES (7,'Alice','alice','ENABLED','13800138000')");
        jdbc.update("INSERT INTO task_user(task_id,user_id,disabled) VALUES (?,7,0)",first);
        when(permission.viewScope(1)).thenReturn(new TaskPermission.TaskViewScope(true,true,List.of(),List.of()));
        assertEquals(List.of(first),service.list(1,List.of(TaskStatus.IN_PROGRESS),"1380",null,null,false,null,false,true,0,20).items().stream().map(TaskSummaryResponse::id).toList());
    }
    @Test void otherViewsUnchanged() {
        long first=task("normal","IN_PROGRESS",2,1),last=task("pinned","CLOSED",4,1);
        pins.save(TaskPin.create(1,last));
        jdbc.update("INSERT INTO task_user(task_id,user_id,display_order,disabled) VALUES (?,1,2,0),(?,1,1,0)",first,last);
        var service=reader();
        assertEquals(List.of(first,last),read(service,1,false,0,20).items().stream().map(TaskSummaryResponse::id).toList());
        assertEquals(List.of(first,last),read(service,2,true,0,20).items().stream().map(TaskSummaryResponse::id).toList());
        for(var result:List.of(service.list(1,null,null,null,null,true,null,false,true,0,20),
                service.list(1,null,null,null,null,false,1L,false,true,0,20),read(service,1,false,0,20))) {
            assertEquals(List.of(first,last),result.items().stream().map(TaskSummaryResponse::id).toList());
            assertTrue(result.items().stream().noneMatch(TaskSummaryResponse::pinned));
        }
        assertEquals(List.of(last,first),jdbc.queryForList("SELECT task_id FROM task_user ORDER BY display_order",Long.class));
    }
}
