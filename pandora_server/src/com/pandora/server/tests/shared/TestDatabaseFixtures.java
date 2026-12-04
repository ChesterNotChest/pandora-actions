package com.pandora.server.tests.shared;



import com.pandora.server.services.UserModule.UserFactsPort;
import org.springframework.jdbc.core.JdbcTemplate;

import java.util.Collection;
import java.util.Collections;
import java.util.regex.Pattern;

/** MySQL 测试夹具的库名守卫与按所有者清理；绝不触碰业务库。 */
public final class TestDatabaseFixtures {
    private static final String DEFAULT_MIGRATION_DATABASE = "pandora_test_case_migration";
    private static final Pattern MIGRATION_DATABASE =
            Pattern.compile("pandora_(?:test|feature_b)_[A-Za-z0-9_]+");

    private TestDatabaseFixtures() {}

    public static String migrationDatabaseName() {
        return migrationDatabaseName(System.getenv("TEST_MIGRATION_DB_NAME"));
    }

    public static String migrationDatabaseName(String configured) {
        String name = configured == null || configured.isBlank()
                ? DEFAULT_MIGRATION_DATABASE : configured;
        if (!MIGRATION_DATABASE.matcher(name).matches()) {
            throw new IllegalStateException(
                    "TEST_MIGRATION_DB_NAME must match pandora_(test|feature_b)_[A-Za-z0-9_]+, got "
                            + name);
        }
        return name;
    }

    public static void requireIsolatedDatabase(JdbcTemplate jdbc) {
        String database = jdbc.queryForObject("select database()", String.class);
        if (database == null || !(database.startsWith("pandora_test")
                || database.startsWith("pandora_ci")
                || database.startsWith("pandora_feature_b")
                || database.equals("pandora_feature_a_test"))) {
            throw new IllegalStateException("Fixture cleanup requires an isolated test database, got " + database);
        }
    }

    /**
     * 为固定测试身份建立/刷新真实父行。
     *
     * <p>审计读取姓名/职位，V26 的 task_user 还需要 app_user 物理父行；内存
     * {@code UserFactsPort} 替身不能替代这些行。按主键 upsert，避免 CI 测试库上一次
     * 运行残留造成主键冲突，同时不改变已有用户的 id。
     */
    public static void upsertUser(JdbcTemplate jdbc,
                           long userId,
                           String username,
                           String realName,
                           String position) {
        requireIsolatedDatabase(jdbc);
        jdbc.update("insert into app_user(user_id,username,password_hash,real_name,position_name) "
                        + "values (?,?,'placeholder',?,?) "
                        + "on duplicate key update real_name=values(real_name), "
                        + "position_name=values(position_name), status='ENABLED'",
                userId, username, realName, position);
    }

    public static int deleteJournalRowsFor(JdbcTemplate jdbc, Collection<Long> creatorIds) {
        if (creatorIds.isEmpty()) return 0;
        requireIsolatedDatabase(jdbc);
        String placeholders = String.join(",", Collections.nCopies(creatorIds.size(), "?"));
        return jdbc.update("delete from journal where creator_id in (" + placeholders + ")",
                creatorIds.toArray());
    }
}
