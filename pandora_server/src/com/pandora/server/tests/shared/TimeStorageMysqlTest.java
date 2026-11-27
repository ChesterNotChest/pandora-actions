package com.pandora.server.tests.shared;

import com.pandora.server.repositories.UserRepository.AuthSessionRepository;

import com.pandora.server.repositories.AIReportRepository.AIReportAttemptRepository;

import com.pandora.server.repositories.GoalRepository.GoalRepository;
import com.pandora.server.repositories.TaskRepository.TaskRepository;
import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.schema.AuthChannel;
import com.pandora.server.schema.AuthSession;
import com.pandora.server.schema.Goal;
import com.pandora.server.schema.Position;
import com.pandora.server.schema.Task;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.schema.User;
import jakarta.persistence.EntityManager;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.annotation.Transactional;

import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.ZoneOffset;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;
import com.pandora.server.schema.Department;

/** 新写入的 Instant 在真实 MySQL 中按 UTC 毫秒落库。 */
@SpringBootTest
@ActiveProfiles("test")
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
@Transactional
public class TimeStorageMysqlTest {

    private static final Instant FIXED = Instant.parse("2026-10-20T00:00:00.123Z");

    @Autowired EntityManager em;
    @Autowired JdbcTemplate jdbc;
    @Autowired TaskRepository tasks;
    @Autowired GoalRepository goals;
    @Autowired AuthSessionRepository sessions;
    @Autowired UserRepository users;
    @Autowired AIReportAttemptRepository attempts;

    @Test
    void taskInstantStoresUtcMillis() {
        var department = new com.pandora.server.schema.Department("时间存储测试部", null);
        em.persist(department);
        var owner = users.saveWithPassword(new User("time-task-" + java.util.UUID.randomUUID(),
                "时间任务负责人", Position.STAFF), "password-123");
        em.flush();
        Task task = tasks.save(Task.create("时间", null, owner.getId(), department.getDeptId(), owner.getId(), FIXED, FIXED.plus(Duration.ofDays(1)),
                TaskStatus.IN_PROGRESS, FIXED));
        em.flush();
        assertEquals("2026-10-20 00:00:00.123000", jdbc.queryForObject(
                "select date_format(start_time, '%Y-%m-%d %H:%i:%s.%f') from task where id=?",
                String.class, task.getId()));
        assertEquals("2026-10-20 00:00:00.123000", jdbc.queryForObject(
                "select date_format(created_time, '%Y-%m-%d %H:%i:%s.%f') from task where id=?",
                String.class, task.getId()));
    }

    @Test
    void goalInstantStoresUtcMillis() {
        Goal goal = goals.save(new Goal("目标", 1L, FIXED));
        em.flush();
        assertEquals("2026-10-20 00:00:00.123000", jdbc.queryForObject(
                "select date_format(edited_at, '%Y-%m-%d %H:%i:%s.%f') from goal where id=?",
                String.class, goal.getId()));
    }

    @Test
    void authSessionInstantStoresUtcMillis() {
        AuthSession session = sessions.save(new AuthSession(
                "0000000000000000000000000000000000000000000000000000000000000001",
                1L, AuthChannel.FIELD, FIXED, FIXED.plus(Duration.ofHours(8))));
        em.flush();
        assertEquals("2026-10-20 00:00:00.123000", jdbc.queryForObject(
                "select date_format(issued_at, '%Y-%m-%d %H:%i:%s.%f') from auth_session where token_digest=?",
                String.class, session.getTokenDigest()));
    }

    @Test
    void hibernateCreationTimestampUsesUtc() {
        User user = users.saveWithPassword(new User("time-user", "时间", Position.STAFF), "password-123");
        em.flush();
        LocalDateTime stored = jdbc.queryForObject(
                "select created_at from app_user where user_id=?", LocalDateTime.class, user.getId());
        Instant asUtc = stored.toInstant(ZoneOffset.UTC);
        assertTrue(Duration.between(asUtc, Instant.now()).abs().toMinutes() < 5,
                "created_at 应接近 UTC 当前时刻: " + stored);
    }

    @Test
    void nativeAttemptNowUsesUtcAndMillis() {
        attempts.begin(1L, LocalDate.of(2026, 10, 20), "00000000-0000-0000-0000-000000000002");
        LocalDateTime stored = jdbc.queryForObject(
                "select attempted_at from ai_report_attempt where holder_id=1", LocalDateTime.class);
        Instant asUtc = stored.toInstant(ZoneOffset.UTC);
        assertTrue(Duration.between(asUtc, Instant.now()).abs().toMinutes() < 5,
                "attempted_at 应接近 UTC 当前时刻: " + stored);
        assertEquals(3, jdbc.queryForObject(
                "select datetime_precision from information_schema.columns "
                        + "where table_schema=database() and table_name='ai_report_attempt' "
                        + "and column_name='attempted_at'", Integer.class));
    }
}
