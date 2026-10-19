package com.pandora.server.tests;

import org.springframework.jdbc.core.JdbcTemplate;

import java.util.Collection;
import java.util.Collections;

/** MySQL 测试夹具的库名守卫与按所有者清理；绝不触碰业务库。 */
final class TestDatabaseFixtures {
    private TestDatabaseFixtures() {}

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
