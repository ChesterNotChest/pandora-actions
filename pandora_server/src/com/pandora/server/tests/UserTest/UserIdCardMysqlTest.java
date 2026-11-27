package com.pandora.server.tests.UserTest;

import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.annotation.Transactional;

import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;

/** 身份证号唯一约束：NULL 可并存，非 NULL 重复由真库拒绝。 */
@SpringBootTest
@ActiveProfiles("test")
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
public class UserIdCardMysqlTest {

    @Autowired
    private JdbcTemplate jdbc;

    private void insert(long userId, String username, String idCard) {
        jdbc.update("insert into app_user"
                        + "(user_id,username,password_hash,real_name,position_name,id_card) "
                        + "values(?,?,'placeholder','证件测试','员工',?)",
                userId, username, idCard);
    }

    @Test
    @Transactional
    @DisplayName("真库：多个 NULL 身份证号可并存，非 NULL 重复触发唯一约束")
    void nullIdCardsCoexistAndDuplicateNumberIsRejected() {
        long first = jdbc.queryForObject(
                "select coalesce(max(user_id),0)+1 from app_user", Long.class);
        long second = first + 1;
        insert(first, "id-null-" + UUID.randomUUID(), null);
        insert(second, "id-null-" + UUID.randomUUID(), null);

        assertEquals(2, jdbc.queryForObject(
                "select count(*) from app_user where user_id in (?,?) and id_card is null",
                Integer.class, first, second));

        String idCard = String.format("%018d",
                Math.abs(UUID.randomUUID().getMostSignificantBits() % 1_000_000_000_000_000_000L));
        jdbc.update("update app_user set id_card=? where user_id=?", idCard, first);
        assertThrows(DataIntegrityViolationException.class,
                () -> jdbc.update("update app_user set id_card=? where user_id=?", idCard, second));
    }
}
