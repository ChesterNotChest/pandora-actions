package com.pandora.server.tests;

import org.springframework.jdbc.core.JdbcTemplate;

import java.util.Collection;
import java.util.Collections;
import java.util.regex.Pattern;

/** MySQL 测试夹具的库名守卫与按所有者清理；绝不触碰业务库。 */
final class TestDatabaseFixtures {
    private static final String DEFAULT_MIGRATION_DATABASE = "pandora_test_case_migration";
    private static final Pattern MIGRATION_DATABASE =
            Pattern.compile("pandora_test_[A-Za-z0-9_]+");

    private TestDatabaseFixtures() {}

    static String migrationDatabaseName() {
        return migrationDatabaseName(System.getenv("TEST_MIGRATION_DB_NAME"));
    }

    static String migrationDatabaseName(String configured) {
        String name = configured == null || configured.isBlank()
                ? DEFAULT_MIGRATION_DATABASE : configured;
        if (!MIGRATION_DATABASE.matcher(name).matches()) {
            throw new IllegalStateException(
                    "TEST_MIGRATION_DB_NAME must match pandora_test_[A-Za-z0-9_]+, got " + name);
        }
        return name;
    }

    static void requireIsolatedDatabase(JdbcTemplate jdbc) {
        String database = jdbc.queryForObject("select database()", String.class);
        if (database == null || !(database.startsWith("pandora_test") || database.startsWith("pandora_ci"))) {
            throw new IllegalStateException("Fixture cleanup requires an isolated test database, got " + database);
        }
    }

    static int deleteJournalRowsFor(JdbcTemplate jdbc, Collection<Long> creatorIds) {
        if (creatorIds.isEmpty()) return 0;
        requireIsolatedDatabase(jdbc);
        String placeholders = String.join(",", Collections.nCopies(creatorIds.size(), "?"));
        return jdbc.update("delete from journal where creator_id in (" + placeholders + ")",
                creatorIds.toArray());
    }
}
