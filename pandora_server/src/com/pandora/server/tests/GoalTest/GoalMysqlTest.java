package com.pandora.server.tests.GoalTest;
import com.pandora.server.repositories.GoalRepository.GoalHomeRepository;
import com.pandora.server.repositories.GoalRepository.GoalHomeSlotRepository;
import com.pandora.server.repositories.GoalRepository.GoalRepository;
import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.tests.shared.ModuleTestConfiguration;




import com.pandora.server.requests.*;
import com.pandora.server.schema.*;
import com.pandora.server.services.*;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.dao.DataAccessException;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;
import java.util.*;
import java.util.concurrent.*;
import static org.junit.jupiter.api.Assertions.*;

@SpringBootTest @ActiveProfiles("test")
@org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc
@EnabledIfEnvironmentVariable(named="PANDORA_MYSQL_TEST", matches="true")
@org.springframework.context.annotation.Import(ModuleTestConfiguration.class)
public class GoalMysqlTest {
    @Autowired GoalService service;
    @Autowired ModuleTestConfiguration.TestUsers users;
    @Autowired GoalHomeRepository homes;
    @Autowired GoalHomeSlotRepository slots;
    @Autowired JdbcTemplate jdbc;
    @Autowired PlatformTransactionManager manager;
    @Autowired org.springframework.test.web.servlet.MockMvc mvc;
    @Autowired tools.jackson.databind.ObjectMapper json;
    private PermissionEvaluator.UserFact user(Role role) {
        return users.create(role);
    }
    private long revision(PermissionEvaluator.UserFact actor) { return service.home(actor).revision(); }
    private void code(int expected, Runnable work) {
        assertEquals(expected, assertThrows(BusinessException.class, work::run).status());
    }
// 修改输入：改本方法创建的 HTTP 原文、非法状态 CLOSED、PUT 的空白原文与“不得保存”原文；目标编号取 before.id()。
// 角色切换和 token 在本方法内生成，改状态或内容后需同步调整 400/403/200 断言。
    @Test void httpUsesTrustedIdentityAndRejectsInvalidRequestsWithoutMutation() throws Exception {
        PermissionEvaluator.UserFact actor=user(Role.ADMIN);
        String token=users.authorization(actor);
        GoalView before=service.create(actor,"HTTP 原文");
        mvc.perform(org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get("/api/goals"))
                .andExpect(org.springframework.test.web.servlet.result.MockMvcResultMatchers.status().isUnauthorized());
        mvc.perform(org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get("/api/goals").header("Authorization",token)
                .param("state","CLOSED"))
                .andExpect(org.springframework.test.web.servlet.result.MockMvcResultMatchers.status().isBadRequest())
                .andExpect(org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath("$.error.fields.state").exists());
        mvc.perform(org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put("/api/goals/"+before.id())
                .header("Authorization",token).contentType(org.springframework.http.MediaType.APPLICATION_JSON).content("{\"content\":\" \"}"))
                .andExpect(org.springframework.test.web.servlet.result.MockMvcResultMatchers.status().isBadRequest());
        assertEquals(before,service.get(actor,before.id()));
        users.role(actor.id(),Role.EMPLOYEE);
        mvc.perform(org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put("/api/goals/"+before.id())
                .header("Authorization",token).header("X-Role","ADMIN")
                .contentType(org.springframework.http.MediaType.APPLICATION_JSON).content("{\"content\":\"不得保存\"}"))
                .andExpect(org.springframework.test.web.servlet.result.MockMvcResultMatchers.status().isForbidden());
        mvc.perform(org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get("/api/goals/"+before.id()).header("Authorization",token))
                .andExpect(org.springframework.test.web.servlet.result.MockMvcResultMatchers.status().isOk());
        assertEquals(before,service.get(actor,before.id()));
    }
// 修改输入：改 service.create(admin, "原文\n保留") 的原文，以及后续 edit/archive/disable 使用的 goal.id() 和 revision(admin)。
// 五种角色由本类 GoalMysqlTest.user(role) 生成，主页版本由 revision(admin) 读取；归档与逻辑删除在方法内推进，改流程后需同步调整计数、过滤和 404 断言。
    @Test void permissionsIdentityStateAndLogicalDeletion() {
        PermissionEvaluator.UserFact admin = user(Role.ADMIN);
        GoalView goal = service.create(admin, "原文\n保留");
        assertEquals(admin.id(), goal.creatorId());
        for (Role role : Role.values()) {
            PermissionEvaluator.UserFact actor = user(role);
            assertEquals(goal.creatorId(), service.get(actor, goal.id()).creatorId());
            assertEquals(goal.id(), service.get(actor, goal.id()).id());
            if (role == Role.ADMIN || role == Role.FOUNDER) {
                GoalView edited = service.edit(actor, goal.id(), role.name());
                assertEquals(goal.creatorId(), edited.creatorId());
            } else {
                GoalView before = service.get(actor, goal.id());
                code(403, () -> service.edit(actor, goal.id(), "不得保存"));
                code(403, () -> service.archive(actor, goal.id(), revision(admin)));
                code(403, () -> service.disable(actor, goal.id(), revision(admin)));
                code(403, () -> service.create(actor, "不得创建"));
                assertEquals(before, service.get(actor, goal.id()));
            }
        }
        long before = service.count(admin);
        GoalView archived = service.archive(admin, goal.id(), revision(admin));
        assertEquals(GoalState.ARCHIVED, archived.state());
        assertEquals(before, service.count(admin));
        assertEquals(archived, service.get(user(Role.EMPLOYEE), goal.id()));
        assertTrue(service.page(admin, GoalState.IN_PROGRESS, 0, 100).items().stream()
                .noneMatch(view -> view.id() == archived.id()));
        PageResult<GoalView> archivedPage = service.page(admin, GoalState.ARCHIVED, 0, 100);
        while (!archivedPage.last() && archivedPage.items().stream()
                .noneMatch(view -> view.id() == archived.id())) {
            archivedPage = service.page(admin, GoalState.ARCHIVED, archivedPage.page() + 1, 100);
        }
        assertTrue(archivedPage.items().stream().anyMatch(view -> view.id() == archived.id()));
        code(400, () -> service.edit(admin, goal.id(), " "));
        assertEquals(archived, service.get(admin, goal.id()));
        service.disable(admin, goal.id(), revision(admin));
        code(404, () -> service.get(admin, goal.id()));
        assertEquals(before - 1, service.count(admin));
        assertTrue(service.page(admin, null, 0, 100).items().stream()
                .noneMatch(view -> view.id() == goal.id()));
        assertEquals(1, jdbc.queryForObject("select count(*) from goal where id=? and disabled=true", Integer.class, goal.id()));
    }
// 修改输入：改 service.create 创建的一、二、三原文，以及 configure 的编号顺序 [third, first, second]。
// 后续重复、11 个编号、Long.MAX_VALUE、旧版本和归档引用均在方法内构造；主页版本由本类 revision(admin) 读取，改顺序或数据后需同步调整顺序与 400/404/409 断言。
    @Test void orderedConfigurationValidationAndCompaction() {
        PermissionEvaluator.UserFact admin = user(Role.FOUNDER);
        long first = service.create(admin, "一").id(), second = service.create(admin, "二").id(), third = service.create(admin, "三").id();
        GoalHomeView home = service.configure(admin, revision(admin), List.of(third, first, second));
        assertEquals(List.of(third, first, second), home.goals().stream().map(GoalView::id).toList());
        code(400, () -> service.configure(admin, home.revision(), List.of(first, first)));
        code(400, () -> service.configure(admin, home.revision(), java.util.stream.LongStream.range(1,12).boxed().toList()));
        code(404, () -> service.configure(admin, home.revision(), List.of(Long.MAX_VALUE)));
        assertEquals(home, service.home(admin));
        service.archive(admin, first, home.revision());
        GoalHomeView compacted = service.home(admin);
        assertEquals(List.of(third, second), compacted.goals().stream().map(GoalView::id).toList());
        code(409, () -> service.configure(admin, home.revision(), List.of(second)));
        code(409, () -> service.configure(admin, compacted.revision(), List.of(first)));
        assertEquals(compacted, service.home(admin));
        service.disable(admin, third, compacted.revision());
        assertEquals(List.of(second), service.home(admin).goals().stream().map(GoalView::id).toList());
        assertEquals(10, jdbc.queryForObject("select count(*) from goal_home_slot", Integer.class));
    }
// 修改输入：改 service.create(actor, "事务原文") 的原文，以及 configure 使用的 original.id() 和 home.revision()。
// 失败由事务内抛出的 IllegalStateException 触发；主页版本由本类 revision(actor) 读取，改前置后需同步调整回滚后的目标与主页断言。
    @Test void rollbackRestoresStateTimestampAndConfiguration() {
        PermissionEvaluator.UserFact actor = user(Role.ADMIN);
        GoalView original = service.create(actor, "事务原文");
        GoalHomeView home = service.configure(actor, revision(actor), List.of(original.id()));
        assertThrows(IllegalStateException.class, () -> new TransactionTemplate(manager).execute(status -> {
            service.archive(actor, original.id(), home.revision());
            throw new IllegalStateException("模拟后续提交失败");
        }));
        assertEquals(original, service.get(actor, original.id()));
        assertEquals(home, service.home(actor));
    }
    @Test void competingArchiveAndConfigurationCannotLeaveArchivedReference() throws Exception {
        PermissionEvaluator.UserFact actor = user(Role.ADMIN);
        long id = service.create(actor, "并发目标").id();
        long revision = service.configure(actor, revision(actor), List.of(id)).revision();
        CountDownLatch start = new CountDownLatch(1);
        ExecutorService pool = Executors.newFixedThreadPool(2);
        try {
            Callable<Integer> archive = () -> { start.await(); try { service.archive(actor,id,revision); return 200; }
                catch (BusinessException ex) { return ex.status(); } };
            Callable<Integer> configure = () -> { start.await(); try { service.configure(actor,revision,List.of(id)); return 200; }
                catch (BusinessException ex) { return ex.status(); } };
            Future<Integer> one=pool.submit(archive), two=pool.submit(configure); start.countDown();
            List<Integer> result = new ArrayList<>(List.of(one.get(15,TimeUnit.SECONDS),two.get(15,TimeUnit.SECONDS)));
            Collections.sort(result); assertEquals(List.of(200,409), result);
            GoalHomeView home = service.home(actor);
            assertTrue(home.goals().stream().allMatch(g -> g.state()==GoalState.IN_PROGRESS));
            assertEquals(revision+1, home.revision());
        } finally { pool.shutdownNow(); }
    }
// 修改输入：改 service.create 的“分页一/分页二”原文、首次 page 的 0/2、循环页码与每页数量，以及归档和极大页码查询参数。
// 数据库已有目标会影响跨页总数，测试角色由本类 user(Role.ADMIN) 生成；改分页参数后需同步调整不重不漏和末页断言。
    @Test void stableDatabasePaginationAndFiltering() {
        PermissionEvaluator.UserFact actor=user(Role.ADMIN);
        service.create(actor,"分页一"); service.create(actor,"分页二");
        PageResult<GoalView> first=service.page(actor,null,0,2);
        assertEquals(first, service.page(actor,null,0,2));
        Set<Long> seen=new HashSet<>(); long total=first.total();
        for(int page=0;;page++) {
            PageResult<GoalView> next=service.page(actor,null,page,2);
            for(GoalView view:next.items()) assertTrue(seen.add(view.id()));
            if(next.last()) break;
        }
        assertEquals(total,seen.size());
        assertTrue(service.page(actor,GoalState.ARCHIVED,0,100).items().stream().allMatch(g->g.state()==GoalState.ARCHIVED));
        assertTrue(service.page(actor,null,Integer.MAX_VALUE,100).items().isEmpty());
        assertTrue(service.page(actor,null,Integer.MAX_VALUE,100).last());
    }
    @Test void goalWritesDoNotTouchTaskTables() {
        PermissionEvaluator.UserFact actor = user(Role.ADMIN);
        long taskCount = jdbc.queryForObject("select count(*) from task", Long.class);
        long taskUserCount = jdbc.queryForObject("select count(*) from task_user", Long.class);

        GoalView goal = service.create(actor, "跨表目标");
        service.edit(actor, goal.id(), "跨表目标改");
        service.archive(actor, goal.id(), revision(actor));

        assertEquals(taskCount, jdbc.queryForObject("select count(*) from task", Long.class).longValue());
        assertEquals(taskUserCount, jdbc.queryForObject("select count(*) from task_user", Long.class).longValue());
    }
    @Test void goalStateIsRestrictedToTwoValuesByDatabase() {
        PermissionEvaluator.UserFact actor = user(Role.ADMIN);
        GoalView goal = service.create(actor, "状态约束");

        assertThrows(DataAccessException.class, () ->
                jdbc.update("update goal set state='CLOSED' where id=?", goal.id()));

        assertEquals(GoalState.IN_PROGRESS, service.get(actor, goal.id()).state());
    }
// 修改输入：改服务调用中 ghost 的创建者编号 Long.MAX_VALUE 和原文“孤立目标”。
// ghost 在本方法构造，改编号或原文后需同步调整 NOT_FOUND 与目标总数不变断言。
    @Test void createRejectsUnknownCreatorWithoutPersistingOrphanGoal() {
        long before = jdbc.queryForObject("select count(*) from goal", Long.class);
        PermissionEvaluator.UserFact ghost =
                new PermissionEvaluator.UserFact(Long.MAX_VALUE, Role.ADMIN);

        assertEquals("NOT_FOUND", assertThrows(BusinessException.class,
                () -> service.create(ghost, "孤立目标")).code());
        assertEquals(before, jdbc.queryForObject("select count(*) from goal", Long.class));
    }
}
