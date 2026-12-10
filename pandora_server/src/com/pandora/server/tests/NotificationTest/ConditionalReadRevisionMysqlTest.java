package com.pandora.server.tests.NotificationTest;

import com.pandora.server.services.shared.ConditionalReadRevisions;
import com.pandora.server.services.shared.ConditionalReadRevisions.Scope;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.datasource.DataSourceTransactionManager;
import org.springframework.jdbc.datasource.DriverManagerDataSource;
import org.springframework.transaction.support.TransactionTemplate;

import static org.junit.jupiter.api.Assertions.*;

@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
class ConditionalReadRevisionMysqlTest {
    @Test void coalescesScopesAndRollsBackAcrossInstances() {
        var env = System.getenv();
        var source = new DriverManagerDataSource(
                "jdbc:mysql://" + env.getOrDefault("DB_HOST", "localhost") + ":"
                        + env.getOrDefault("DB_PORT", "3306") + "/"
                        + env.getOrDefault("DB_NAME", "pandora_test")
                        + "?sslMode=DISABLED&allowPublicKeyRetrieval=true",
                env.getOrDefault("DB_USER", "root"), env.getOrDefault("DB_PASSWORD", ""));
        var jdbc = new JdbcTemplate(source);
        var writer = new ConditionalReadRevisions(jdbc);
        var reader = new ConditionalReadRevisions(new JdbcTemplate(source));
        var transaction = new TransactionTemplate(new DataSourceTransactionManager(source));
        var before = reader.snapshot();
        transaction.executeWithoutResult(status -> {
            writer.mark(Scope.TASKS, Scope.AUTHORIZATION);
            writer.mark(Scope.TASKS);
        });
        var committed = reader.snapshot();
        assertEquals(before.get("tasks") + 1, committed.get("tasks"));
        assertEquals(before.get("authorization") + 1, committed.get("authorization"));
        assertEquals(before.get("notifications"), committed.get("notifications"));
        transaction.executeWithoutResult(status -> {
            writer.mark(Scope.TASKS, Scope.NOTIFICATIONS);
            status.setRollbackOnly();
        });
        assertEquals(committed, reader.snapshot());
        assertThrows(IllegalStateException.class, () -> writer.mark(Scope.TASKS));
    }
}
