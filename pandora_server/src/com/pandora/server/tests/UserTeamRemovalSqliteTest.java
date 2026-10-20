package com.pandora.server.tests;

import com.pandora.server.repositories.UserTeamRepository;
import com.pandora.server.schema.UserTeam;
import jakarta.persistence.EntityManager;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.data.jpa.test.autoconfigure.DataJpaTest;
import org.springframework.boot.jdbc.test.autoconfigure.AutoConfigureTestDatabase;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.jdbc.Sql;

import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

/** 验证生产仓储 JPQL 实际执行物理删除及其影响行数；SQLite 不替代 MySQL 方言验证。 */
@DataJpaTest(properties = {
        "spring.config.import=",
        "spring.flyway.enabled=false",
        "spring.jpa.hibernate.ddl-auto=none",
        "spring.jpa.database-platform=org.hibernate.community.dialect.SQLiteDialect",
        "spring.datasource.hikari.maximum-pool-size=2",
        "spring.datasource.hikari.minimum-idle=1"
})
@AutoConfigureTestDatabase(replace = AutoConfigureTestDatabase.Replace.NONE)
@Sql(statements = {
        "DROP TABLE IF EXISTS user_team",
        "CREATE TABLE user_team (id INTEGER PRIMARY KEY AUTOINCREMENT, "
                + "user_id BIGINT NOT NULL, team_id INTEGER NOT NULL, "
                + "disabled BOOLEAN NOT NULL DEFAULT 0, UNIQUE (user_id, team_id))"
})
class UserTeamRemovalSqliteTest {

    private static final String DATABASE_URL =
            "jdbc:sqlite:file:user-team-removal-" + UUID.randomUUID() + "?mode=memory&cache=shared";

    @DynamicPropertySource
    static void sqliteDatabase(DynamicPropertyRegistry registry) {
        registry.add("spring.datasource.url", () -> DATABASE_URL);
        registry.add("spring.datasource.driver-class-name", () -> "org.sqlite.JDBC");
    }

    @Autowired
    private UserTeamRepository relations;

    @Autowired
    private EntityManager entityManager;

    @Test
    @DisplayName("真实 SQL 只删除两端匹配的关系，重复删除影响行数为零，重新加入生成新行")
    void physicalDeleteIsScopedAndReportsAbsence() {
        UserTeam original = relations.save(UserTeam.create(5L, 10));
        long originalId = original.getId();
        relations.save(UserTeam.create(5L, 20));
        relations.save(UserTeam.create(6L, 10));
        entityManager.flush();

        assertEquals(1, relations.deleteActiveByUserIdAndTeamId(5L, 10));
        assertTrue(relations.findByUserIdAndTeamId(5L, 10).isEmpty());
        assertEquals(0L, ((Number) entityManager.createNativeQuery(
                "select count(*) from user_team where user_id = 5 and team_id = 10")
                .getSingleResult()).longValue(), "记录已物理消失，而不是仅被读取条件隐藏");
        assertFalse(relations.findByUserIdAndTeamId(5L, 20).orElseThrow().isDisabled());
        assertFalse(relations.findByUserIdAndTeamId(6L, 10).orElseThrow().isDisabled());
        assertEquals(0, relations.deleteActiveByUserIdAndTeamId(5L, 10));

        UserTeam recreated = relations.save(UserTeam.create(5L, 10));
        entityManager.flush();
        assertNotEquals(originalId, recreated.getId());
    }

    @Test
    @DisplayName("历史失效关系不作为可移除的有效关系")
    void legacyInactiveRelationIsNotAnActiveMembership() {
        UserTeam legacy = UserTeam.create(5L, 10);
        legacy.disable();
        relations.save(legacy);
        entityManager.flush();

        assertEquals(0, relations.deleteActiveByUserIdAndTeamId(5L, 10));
        assertTrue(relations.findByUserIdAndTeamId(5L, 10).orElseThrow().isDisabled());
    }
}
