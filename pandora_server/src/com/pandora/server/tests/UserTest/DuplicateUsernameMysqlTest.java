package com.pandora.server.tests.UserTest;

import com.pandora.server.controller.GlobalExceptionHandler;
import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.requests.ApiResponse;
import com.pandora.server.schema.Position;
import com.pandora.server.schema.User;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.ResponseEntity;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.annotation.Transactional;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;

/**
 * 登录名唯一键冲突必须是 409，不能是 500。
 *
 * <p>「先查再写」的预检在并发下会同时通过，真正的拦截来自数据库唯一键，
 * 抛出的是 {@link DataIntegrityViolationException}。本测试用真库制造这次
 * 冲突（而不是伪造异常），再把真实异常交给真实的异常处理器，确认它落到
 * {@code STATE_CONFLICT}。
 */
@SpringBootTest
@ActiveProfiles("test")
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
public class DuplicateUsernameMysqlTest {

    private static final long EXISTING_ID = 900003L;

    @Autowired
    private UserRepository users;

    @Autowired
    private JdbcTemplate jdbc;

    @Autowired
    private GlobalExceptionHandler handler;

    @Test
    @Transactional
    @DisplayName("真库唯一键冲突：映射为 409 STATE_CONFLICT")
    void duplicateKeySurfacesAsConflict() {
        jdbc.update("insert ignore into app_user(user_id, username, password_hash, real_name, position_name) "
                + "values (?, 'duplicate-name', 'placeholder', '已存在', '员工')", EXISTING_ID);

        User second = new User("duplicate-name", "后来者", Position.STAFF);
        DataIntegrityViolationException conflict = assertThrows(DataIntegrityViolationException.class,
                () -> users.saveWithPassword(second, "initial-password"));
        // 这条异常确实是「重复键」，不是别的完整性错误。
        assertEquals(true, conflict.getMostSpecificCause().getMessage().contains("Duplicate entry"));

        ResponseEntity<ApiResponse<Void>> response = handler.handleIntegrity(conflict);

        assertEquals(409, response.getStatusCode().value());
        assertEquals("STATE_CONFLICT", response.getBody().error().code());
        // 唯一的那一行没有被改写。
        assertEquals("已存在", jdbc.queryForObject(
                "select real_name from app_user where username = 'duplicate-name'", String.class));
    }
}
