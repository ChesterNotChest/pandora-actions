package com.pandora.server.tests.TaskTest;
import com.pandora.server.tests.TaskHistoryTest.TaskHistoryMysqlTest;
import com.pandora.server.tests.shared.ModuleTestConfiguration;
import com.pandora.server.tests.shared.TestDatabaseFixtures;


import com.pandora.server.repositories.TaskRepository.TaskRepository;
import com.pandora.server.requests.TaskDetailResponse;
import com.pandora.server.requests.TaskReviewRequest.ReviewDecision;
import com.pandora.server.schema.Task;
import com.pandora.server.services.shared.ApiException;
import com.pandora.server.services.TaskNotificationService;
import com.pandora.server.services.TaskModule.TaskPermission;
import com.pandora.server.services.NotificationModule.NotificationOperations;
import com.pandora.server.services.TaskService;
import com.pandora.server.tests.TaskTest.FocusedTaskMysqlApplication;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.config.BeanPostProcessor;
import org.springframework.context.annotation.AnnotationConfigApplicationContext;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.jdbc.core.JdbcTemplate;

import javax.sql.DataSource;
import java.lang.reflect.InvocationHandler;
import java.lang.reflect.InvocationTargetException;
import java.lang.reflect.Method;
import java.lang.reflect.Proxy;
import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.Statement;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicReference;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.Mockito.clearInvocations;
import static org.mockito.Mockito.mockingDetails;
import static org.mockito.Mockito.verifyNoInteractions;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.requests.TaskReviewRequest;

/**
 * 真实 MySQL：B 在部门锁前的普通 task snapshot 返回后暂停，A 提交同部门合法人事变更；
 * B 恢复后必须使用 READ_COMMITTED 当前事实拒绝旧团队长，而不是 RR 旧快照。
 */
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
public class TaskCurrentFactsMysqlTest {

    private static final AtomicReference<Pause> PAUSE = new AtomicReference<>();

    @Test
    void oldTeamLeaderCannotApproveAfterCommittedHrChange() throws Exception {
        String url = databaseUrl();
        String user = System.getenv().getOrDefault("DB_USER", "root");
        String password = System.getenv().getOrDefault("DB_PASSWORD", "");
        List<String> keys = List.of("spring.datasource.url", "spring.datasource.username",
                "spring.datasource.password", "spring.datasource.driver-class-name",
                "spring.jpa.hibernate.ddl-auto", "spring.jpa.database-platform",
                "spring.flyway.enabled", "spring.main.web-application-type");
        Map<String, String> previous = new HashMap<>();
        for (String key : keys) previous.put(key, System.getProperty(key));
        System.setProperty("spring.datasource.url", url);
        System.setProperty("spring.datasource.username", user);
        System.setProperty("spring.datasource.password", password);
        System.setProperty("spring.datasource.driver-class-name", "com.mysql.cj.jdbc.Driver");
        System.setProperty("spring.jpa.hibernate.ddl-auto", "none");
        System.setProperty("spring.jpa.database-platform", "org.hibernate.dialect.MySQLDialect");
        System.setProperty("spring.flyway.enabled", "false");
        System.setProperty("spring.main.web-application-type", "none");
        PAUSE.set(new Pause());
        try (AnnotationConfigApplicationContext context = new AnnotationConfigApplicationContext()) {
            context.registerBean(PauseConfig.class, PauseConfig::new);
            context.register(FocusedTaskMysqlApplication.class,
                    TaskHistoryMysqlTest.Beans.class, ModuleTestConfiguration.class);
            context.refresh();
            JdbcTemplate jdbc = context.getBean(JdbcTemplate.class);
            TestDatabaseFixtures.requireIsolatedDatabase(jdbc);
            Seed seed = seed(jdbc);
            try {
                TaskRepository tasks = context.getBean(TaskRepository.class);
                TaskService service = context.getBean(TaskService.class);
                TaskPermission permission = context.getBean(TaskPermission.class);
                NotificationOperations notifications = context.getBean(NotificationOperations.class);
                assertTrue(mockingDetails(notifications).isMock());
                clearInvocations(notifications);

                PAUSE.get().arm(seed.task);
                ExecutorService pool = Executors.newSingleThreadExecutor();
                AtomicReference<Result> result = new AtomicReference<>(
                        new Result("NOT_RUN", null));
                try {
                    Future<?> future = pool.submit(() -> {
                        try {
                            TaskDetailResponse detail = service.review(
                                    seed.oldLeader, seed.task, ReviewDecision.ACCEPT);
                            result.set(new Result("COMMITTED", detail.status().name()));
                        } catch (RuntimeException failure) {
                            result.set(new Result("FAILED", describe(failure)));
                        }
                    });
                    assertTrue(PAUSE.get().paused.await(20, TimeUnit.SECONDS),
                            "B 应在部门锁前的普通 task snapshot 后暂停");
                    String a = applyHrChange(url, user, password, seed);
                    assertTrue(a.startsWith("COMMITTED"), a);
                    PAUSE.get().release.countDown();
                    future.get(30, TimeUnit.SECONDS);
                } finally {
                    PAUSE.get().release.countDown();
                    pool.shutdownNow();
                }

                assertFalse("COMMITTED".equals(result.get().kind), result.get().detail);
                assertTrue(result.get().detail.contains("CODE=FORBIDDEN"),
                        "旧团队长必须按当前事实被拒绝: " + result.get().detail);

                Task task = tasks.findById(seed.task).orElseThrow();
                assertEquals("PENDING_REVIEW", task.getStatus().name());
                assertEquals(seed.owner, task.getResponsibleUserId());
                assertEquals(seed.newLeader,
                        permission.currentReviewer(task).orElse(null),
                        "service.review 返回后的独立当前查询必须是新团队长，不是 B 事务内证据");
                assertEquals(0, count(jdbc, "select count(*) from task_version where task_id=?",
                        seed.task));
                assertEquals(seed.taskRow, row(jdbc,
                        "select concat_ws('|',name,detail,responsible_user_id,status,department_id,"
                                + "notification_revision) from task where id=?", seed.task));
                assertEquals(seed.associationRow, row(jdbc,
                        "select concat_ws('|',task_id,user_id,display_order,disabled) "
                                + "from task_user where task_id=?", seed.task));
                assertEquals(seed.tagRow, row(jdbc,
                        "select concat_ws('|',tag_id,target_type,target_id,selection_order,disabled) "
                                + "from tag_target where target_type='TASK' and target_id=?", seed.task));
                verifyNoInteractions(notifications);
                assertEquals("PENDING_REVIEW", text(jdbc,
                        "select status from task where id=?", seed.task));
            } finally {
                cleanup(jdbc, seed);
            }
        } finally {
            PAUSE.set(null);
            for (String key : keys) {
                String value = previous.get(key);
                if (value == null) System.clearProperty(key);
                else System.setProperty(key, value);
            }
        }
    }

    private static Seed seed(JdbcTemplate jdbc) {
        String suffix = Long.toUnsignedString(System.nanoTime());
        long oldLeader = 9_700_000_000L + (System.nanoTime() % 1_000_000);
        long newLeader = oldLeader + 1;
        long owner = oldLeader + 2;
        int dept = 9_650_000 + (int) (System.nanoTime() % 100_000);
        int team = dept;
        jdbc.update("insert into department(dept_id,dept_name,leader_id,status) "
                + "values(?,?,null,'ENABLED')", dept, "current-facts-" + suffix);
        jdbc.update("insert into team(team_id,team_name,dept_id,leader_id,status) "
                + "values(?,?,?,?,'ENABLED')", team, "current-facts-" + suffix, dept, oldLeader);
        TestDatabaseFixtures.upsertUser(jdbc, oldLeader, "cf_old_" + suffix,
                "旧团队长", "团队长");
        TestDatabaseFixtures.upsertUser(jdbc, newLeader, "cf_new_" + suffix,
                "新团队长", "员工");
        TestDatabaseFixtures.upsertUser(jdbc, owner, "cf_owner_" + suffix,
                "任务负责人", "员工");
        jdbc.update("update app_user set department_id=?, team_id=? where user_id in (?,?,?)",
                dept, team, oldLeader, newLeader, owner);
        long task = 9_850_000_000L + (System.nanoTime() % 1_000_000);
        long tag = task + 1_000_000;
        jdbc.update("insert into task(id,name,detail,creator_id,department_id,responsible_user_id,"
                        + "start_time,end_time,effective_end_time,status,all_day,created_time,"
                        + "notification_revision) values(?,'current-facts','orig',?,?,?,"
                        + "utc_timestamp(3),date_add(utc_timestamp(3), interval 2 hour),"
                        + "date_add(utc_timestamp(3), interval 2 hour),'PENDING_REVIEW',0,"
                        + "utc_timestamp(3),0)",
                task, owner, dept, owner);
        jdbc.update("insert into task_user(task_id,user_id,display_order,disabled) "
                + "values(?,?,7,0)", task, owner);
        jdbc.update("insert into tag(tag_id,content,color_tag_HEX,disabled) "
                + "values(?,?,'#123456',0)", tag, "current-facts-tag-" + suffix);
        jdbc.update("insert into tag_target(tag_id,target_type,target_id,selection_order,disabled) "
                + "values(?,'TASK',?,17,0)", tag, task);
        return new Seed(oldLeader, newLeader, owner, dept, team, task, tag,
                row(jdbc, "select concat_ws('|',name,detail,responsible_user_id,status,department_id,"
                                + "notification_revision) from task where id=?", task),
                row(jdbc, "select concat_ws('|',task_id,user_id,display_order,disabled) "
                        + "from task_user where task_id=?", task),
                row(jdbc, "select concat_ws('|',tag_id,target_type,target_id,selection_order,disabled) "
                        + "from tag_target where target_type='TASK' and target_id=?", task));
    }

    private static String applyHrChange(String url, String user, String password, Seed seed)
            throws Exception {
        try (Connection c = DriverManager.getConnection(url, user, password)) {
            c.setAutoCommit(false);
            try {
                // 真实锁序：users 升序 -> department -> team -> task。
                try (PreparedStatement s = c.prepareStatement(
                        "select user_id from app_user where user_id in (?,?,?) order by user_id "
                                + "for update")) {
                    s.setLong(1, seed.owner);
                    s.setLong(2, seed.oldLeader);
                    s.setLong(3, seed.newLeader);
                    s.executeQuery().close();
                }
                try (Statement s = c.createStatement()) {
                    s.executeQuery("select dept_id from department where dept_id=" + seed.dept
                            + " for update").close();
                    s.executeQuery("select team_id from team where team_id=" + seed.team
                            + " for update").close();
                    s.executeQuery("select id from task where id=" + seed.task
                            + " for update").close();
                    s.executeUpdate("update app_user set position_name='员工' where user_id="
                            + seed.oldLeader);
                    s.executeUpdate("update app_user set position_name='团队长' where user_id="
                            + seed.newLeader);
                    s.executeUpdate("update team set leader_id=" + seed.newLeader
                            + " where team_id=" + seed.team);
                }
                c.commit();
                return "COMMITTED";
            } catch (Exception e) {
                c.rollback();
                return "FAILED:" + describe(e);
            }
        }
    }

    private static int count(JdbcTemplate jdbc, String sql, Object... args) {
        Integer value = jdbc.queryForObject(sql, Integer.class, args);
        return value == null ? 0 : value;
    }

    private static String text(JdbcTemplate jdbc, String sql, Object... args) {
        return jdbc.queryForObject(sql, String.class, args);
    }

    private static String row(JdbcTemplate jdbc, String sql, Object... args) {
        return jdbc.queryForObject(sql, String.class, args);
    }

    private static void cleanup(JdbcTemplate jdbc, Seed seed) {
        jdbc.update("delete from task_version where task_id=?", seed.task);
        jdbc.update("delete from task_user where task_id=?", seed.task);
        jdbc.update("delete from tag_target where target_type='TASK' and target_id=?", seed.task);
        jdbc.update("delete from tag where tag_id=?", seed.tag);
        jdbc.update("delete from task where id=?", seed.task);
        jdbc.update("delete from team where team_id=?", seed.team);
        jdbc.update("delete from department where dept_id=?", seed.dept);
        jdbc.update("delete from app_user where user_id in (?,?,?)",
                seed.oldLeader, seed.newLeader, seed.owner);
    }

    private static String databaseUrl() {
        String name = System.getenv("TEST_DB_NAME");
        if (name == null || name.isBlank()) name = System.getenv("DB_NAME");
        if (name == null || name.isBlank()) name = "pandora_test";
        if (!(name.startsWith("pandora_test") || name.startsWith("pandora_ci"))) {
            throw new IllegalStateException("需要隔离测试库，got " + name);
        }
        return "jdbc:mysql://" + System.getenv().getOrDefault("DB_HOST", "127.0.0.1") + ":"
                + System.getenv().getOrDefault("DB_PORT", "3306") + "/" + name
                + "?characterEncoding=UTF-8&connectionTimeZone=UTC&forceConnectionTimeZoneToSession=true"
                + "&sslMode=DISABLED&allowPublicKeyRetrieval=true";
    }

    private static String describe(Throwable value) {
        Throwable cause = value;
        while (cause.getCause() != null) cause = cause.getCause();
        if (cause instanceof ApiException api) {
            return "CODE=" + api.getCode() + ":" + api.getMessage();
        }
        if (cause instanceof com.pandora.server.services.shared.BusinessException business) {
            return "CODE=" + business.code() + ":" + business.getMessage();
        }
        return cause.getClass().getSimpleName() + ":" + cause.getMessage();
    }

    @Configuration(proxyBeanMethods = false)
    static class PauseConfig {
        @Bean
        static BeanPostProcessor pausedTaskRepository() {
            return new BeanPostProcessor() {
                @Override
                public Object postProcessAfterInitialization(Object bean, String beanName) {
                    if (bean instanceof TaskRepository repository) {
                        return Proxy.newProxyInstance(TaskRepository.class.getClassLoader(),
                                new Class<?>[]{TaskRepository.class}, new PausedRepository(repository));
                    }
                    return bean;
                }
            };
        }
    }

    private static final class PausedRepository implements InvocationHandler {
        private final TaskRepository delegate;

        private PausedRepository(TaskRepository delegate) {
            this.delegate = delegate;
        }

        @Override
        public Object invoke(Object proxy, Method method, Object[] args) throws Throwable {
            Object result;
            try {
                result = method.invoke(delegate, args);
            } catch (InvocationTargetException wrapped) {
                throw wrapped.getCause();
            }
            if (method.getName().equals("findAccessSnapshotById")
                    && args != null && args.length == 1 && args[0] instanceof Long taskId) {
                Pause pause = PAUSE.get();
                if (pause != null) pause.afterTaskSnapshot(taskId);
            }
            return result;
        }
    }

    private static final class Pause {
        final CountDownLatch paused = new CountDownLatch(1);
        final CountDownLatch release = new CountDownLatch(1);
        final AtomicReference<Long> armed = new AtomicReference<>();

        void arm(long task) {
            armed.set(task);
        }

        void afterTaskSnapshot(long task) {
            Long expected = armed.get();
            if (expected != null && expected.longValue() == task
                    && armed.compareAndSet(expected, null)) {
                paused.countDown();
                try {
                    if (!release.await(20, TimeUnit.SECONDS)) {
                        throw new IllegalStateException("B release barrier timed out");
                    }
                } catch (InterruptedException interrupted) {
                    Thread.currentThread().interrupt();
                    throw new IllegalStateException("B release barrier interrupted", interrupted);
                }
            }
        }
    }

    private record Result(String kind, String detail) {
    }

    private record Seed(long oldLeader, long newLeader, long owner, int dept, int team,
                        long task, long tag, String taskRow, String associationRow,
                        String tagRow) {
    }
}
