package db.migration;

import com.pandora.server.services.CustomerModule.CustomerDirectoryKeys;
import com.pandora.server.services.CustomerModule.CustomerDirectoryKeys.Key;
import org.flywaydb.core.api.migration.BaseJavaMigration;
import org.flywaydb.core.api.migration.Context;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Statement;
import java.util.HexFormat;

/**
 * 客户目录排序数据一次性前向迁移（add-app-customer-alphabet-index）。
 *
 * <p>全程封闭业务入口、禁止运行时双读双写。排序键回填全部在 Flyway 内完成：
 * 预检存储上限与名称有效性 → 记录迁移前核对值 → 建可空列与派生列 → 按 ID 分批回填
 * 并显式保留 updated_at → 全量重算比对 → 建立最终 NOT NULL/CHECK/全列索引。
 *
 * <p>失败时保持关闭，修正失败记录后仅向前续做未完成的步骤：每一步都以信息模式
 * 事实为幂等依据，已回填行不再改写；Flyway 目标版本成功后二次执行为零新增。
 */
public class V68__customer_directory extends BaseJavaMigration {

    private static final int BATCH = 500;

    /**
     * 不套用 Flyway 外层事务：迁移含 MySQL 隐式提交的 DDL、按阶段持久化的状态表和自管事务的
     * 分批回填；失败时必须保留已完成阶段与已回填数据，供修复后向前续迁。
     */
    @Override
    public boolean canExecuteInTransaction() {
        return false;
    }

    @Override
    public void migrate(Context context) throws Exception {
        Connection c = context.getConnection();
        preflightStorage(c);
        ensureStateTable(c);
        // Names must be validated before the baseline is recorded. Otherwise a
        // repaired illegal name would still be compared against the old digest.
        verifyNames(c);
        String phase = phase(c);
        if ("FINALIZED".equals(phase)) {
            verifyFinalSchema(c);
            return;
        }

        if ("PREPARED".equals(phase)) {
            recordBaseline(c);
            setPhase(c, "COLUMNS");
            phase = "COLUMNS";
        }

        if ("COLUMNS".equals(phase)) {
            addColumns(c);
            setPhase(c, "BACKFILL");
            phase = "BACKFILL";
        }

        if ("BACKFILL".equals(phase)) {
            backfill(c);
            setPhase(c, "VALIDATE");
            phase = "VALIDATE";
        }

        if ("VALIDATE".equals(phase)) {
            validate(c);
            setPhase(c, "CONSTRAINTS");
            phase = "CONSTRAINTS";
        }

        if ("CONSTRAINTS".equals(phase)) {
            addConstraints(c);
            addIndex(c);
            setPhase(c, "FINALIZED");
        }

        verifyFinalSchema(c);
    }

    /** 预检 InnoDB 行格式为 DYNAMIC 且页至少 8 KiB；全列索引键 1289 字节须可容纳。 */
    private static void preflightStorage(Connection c) throws SQLException {
        long pageSize = OrganizationMigrationChecks.count(c, "SELECT @@innodb_page_size");
        require(pageSize >= 8192,
                "客户目录全列索引需要至少 8 KiB 的 InnoDB 页，当前为 " + pageSize);
        String rowFormat;
        try (Statement s = c.createStatement();
             ResultSet r = s.executeQuery(
                     "SELECT ROW_FORMAT FROM information_schema.tables "
                             + "WHERE table_schema=DATABASE() AND table_name='customer'")) {
            require(r.next(), "customer 表不存在，无法迁移目录排序数据");
            rowFormat = r.getString(1);
        }
        require("Dynamic".equalsIgnoreCase(rowFormat),
                "客户目录全列索引需要 DYNAMIC 行格式，当前为 " + rowFormat);
    }

    private static void ensureStateTable(Connection c) throws SQLException {
        OrganizationMigrationChecks.execute(c,
                "CREATE TABLE IF NOT EXISTS customer_directory_migration_state ("
                        + "id INT NOT NULL PRIMARY KEY, "
                        + "phase VARCHAR(32) NOT NULL, "
                        + "recorded_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3), "
                        + "note VARCHAR(500) NULL) ENGINE=InnoDB");
        if (OrganizationMigrationChecks.count(c,
                "SELECT COUNT(*) FROM customer_directory_migration_state WHERE id=1") == 0) {
            OrganizationMigrationChecks.execute(c,
                    "INSERT INTO customer_directory_migration_state(id, phase) VALUES(1, 'PREPARED')");
        }
    }

    private static String phase(Connection c) throws SQLException {
        try (Statement s = c.createStatement();
             ResultSet r = s.executeQuery(
                     "SELECT phase FROM customer_directory_migration_state WHERE id=1")) {
            require(r.next(), "客户目录迁移状态缺失");
            return r.getString(1);
        }
    }

    private static void setPhase(Connection c, String next) throws SQLException {
        OrganizationMigrationChecks.execute(c,
                "UPDATE customer_directory_migration_state SET phase='" + next
                        + "', recorded_at=CURRENT_TIMESTAMP(3) WHERE id=1");
    }

    /** 记录迁移前的标识集合、总数与业务字段核对摘要（不含目录新增列）。 */
    private static void recordBaseline(Connection c) throws SQLException {
        String hash = businessHash(c);
        long count = OrganizationMigrationChecks.count(c, "SELECT COUNT(*) FROM customer");
        String note = "count=" + count + ";hash=" + hash;
        try (PreparedStatement s = c.prepareStatement(
                "UPDATE customer_directory_migration_state SET note=? WHERE id=1")) {
            s.setString(1, note.substring(0, Math.min(note.length(), 500)));
            s.executeUpdate();
        }
    }

    private static void addColumns(Connection c) throws SQLException {
        if (!OrganizationMigrationChecks.column(c, "customer", "directory_group")) {
            OrganizationMigrationChecks.execute(c,
                    "ALTER TABLE customer ADD COLUMN directory_group TINYINT UNSIGNED NULL "
                            + "COMMENT '目录分组 0-25=A-Z，26=#' AFTER name");
        }
        if (!OrganizationMigrationChecks.column(c, "customer", "directory_key")) {
            OrganizationMigrationChecks.execute(c,
                    "ALTER TABLE customer ADD COLUMN directory_key VARBINARY(768) NULL "
                            + "COMMENT '目录排序键' AFTER directory_group");
        }
        if (!OrganizationMigrationChecks.column(c, "customer", "directory_name_bytes")) {
            OrganizationMigrationChecks.execute(c,
                    "ALTER TABLE customer ADD COLUMN directory_name_bytes VARBINARY(512) "
                            + "GENERATED ALWAYS AS (CAST(name AS BINARY)) STORED "
                            + "COMMENT '原名二进制序' AFTER directory_key");
        }
    }

    /** 封闭期校验所有名称可被纯函数转换，超限则阻断迁移（不做截断或前缀索引）。 */
    private static void verifyNames(Connection c) throws SQLException {
        long invalid = 0;
        try (Statement s = c.createStatement();
             ResultSet r = s.executeQuery("SELECT name FROM customer")) {
            while (r.next()) {
                String name = r.getString(1);
                try {
                    CustomerDirectoryKeys.of(name);
                } catch (RuntimeException failure) {
                    invalid++;
                }
            }
        }
        require(invalid == 0, "存在无法生成目录排序键的客户名称：" + invalid + " 条");
    }

    /** 按 ID 分批回填；仅处理尚未填键的行，显式写回原 updated_at。 */
    private static void backfill(Connection c) throws SQLException {
        boolean autoCommit = c.getAutoCommit();
        c.setAutoCommit(false);
        try {
            while (true) {
                java.util.List<Object[]> rows = new java.util.ArrayList<>();
                try (Statement s = c.createStatement();
                     ResultSet r = s.executeQuery(
                             "SELECT id, name, updated_at FROM customer "
                                     + "WHERE directory_key IS NULL ORDER BY id LIMIT " + BATCH)) {
                    while (r.next()) {
                        rows.add(new Object[]{r.getLong(1), r.getString(2),
                                r.getTimestamp(3)});
                    }
                }
                if (rows.isEmpty()) {
                    break;
                }
                try (PreparedStatement update = c.prepareStatement(
                        "UPDATE customer SET directory_group=?, directory_key=?, updated_at=? "
                                + "WHERE id=?")) {
                    for (Object[] row : rows) {
                        Key key = CustomerDirectoryKeys.of((String) row[1]);
                        update.setInt(1, key.group());
                        update.setBytes(2, key.key());
                        update.setTimestamp(3, (java.sql.Timestamp) row[2]);
                        update.setLong(4, (Long) row[0]);
                        update.addBatch();
                    }
                    update.executeBatch();
                }
                c.commit();
            }
        } finally {
            c.setAutoCommit(autoCommit);
        }
    }

    /** 全量重算比对：无空/超长键、无非法组、派生列逐字节相等、组计数求和等于总数。 */
    private static void validate(Connection c) throws SQLException {
        require(OrganizationMigrationChecks.count(c,
                "SELECT COUNT(*) FROM customer WHERE directory_key IS NULL "
                        + "OR OCTET_LENGTH(directory_key) NOT BETWEEN 1 AND 768 "
                        + "OR directory_group IS NULL "
                        + "OR directory_group < 0 OR directory_group > 26") == 0,
                "客户目录回填后存在空键、超长键或越界分组");
        require(OrganizationMigrationChecks.count(c,
                "SELECT COUNT(*) FROM customer WHERE directory_name_bytes IS NULL "
                        + "OR directory_name_bytes <> CAST(name AS BINARY)") == 0,
                "客户目录派生列与名称二进制序不一致");

        long recomputedMismatch = 0;
        long groupSum = 0;
        try (Statement s = c.createStatement();
             ResultSet r = s.executeQuery(
                     "SELECT id, name, directory_group, directory_key, OCTET_LENGTH(directory_key) "
                             + "FROM customer")) {
            while (r.next()) {
                Key key = CustomerDirectoryKeys.of(r.getString(2));
                byte[] stored = r.getBytes(4);
                if (r.getInt(3) != key.group()
                        || stored == null
                        || !java.util.Arrays.equals(stored, key.key())
                        || r.getLong(5) != key.key().length) {
                    recomputedMismatch++;
                }
                groupSum++;
            }
        }
        require(recomputedMismatch == 0,
                "客户目录排序键全量重算不一致：" + recomputedMismatch + " 条");
        require(groupSum == OrganizationMigrationChecks.count(c,
                "SELECT COUNT(*) FROM customer"),
                "客户目录分组计数之和与总数不符");

        String note = note(c);
        String[] parts = note == null ? new String[0] : note.split(";");
        String baselineHash = null;
        long baselineCount = -1;
        for (String part : parts) {
            if (part.startsWith("hash=")) baselineHash = part.substring(5);
            if (part.startsWith("count=")) {
                baselineCount = Long.parseLong(part.substring(6));
            }
        }
        require(baselineHash != null && baselineHash.equals(businessHash(c)),
                "客户业务字段在目录迁移期间发生变化");
        require(baselineCount == OrganizationMigrationChecks.count(c,
                "SELECT COUNT(*) FROM customer"), "客户标识集合在目录迁移期间发生变化");
    }

    private static void addConstraints(Connection c) throws SQLException {
        if (!OrganizationMigrationChecks.constraint(c, "customer", "ck_customer_directory_group")) {
            OrganizationMigrationChecks.execute(c,
                    "ALTER TABLE customer MODIFY directory_group TINYINT UNSIGNED NOT NULL, "
                            + "ADD CONSTRAINT ck_customer_directory_group "
                            + "CHECK (directory_group BETWEEN 0 AND 26)");
        }
        if (!OrganizationMigrationChecks.constraint(c, "customer", "ck_customer_directory_key")) {
            OrganizationMigrationChecks.execute(c,
                    "ALTER TABLE customer MODIFY directory_key VARBINARY(768) NOT NULL, "
                            + "ADD CONSTRAINT ck_customer_directory_key "
                            + "CHECK (OCTET_LENGTH(directory_key) BETWEEN 1 AND 768)");
        }
        if (!OrganizationMigrationChecks.constraint(c, "customer", "ck_customer_directory_name_bytes")) {
            OrganizationMigrationChecks.execute(c,
                    "ALTER TABLE customer MODIFY directory_name_bytes VARBINARY(512) "
                            + "GENERATED ALWAYS AS (CAST(name AS BINARY)) STORED NOT NULL, "
                            + "ADD CONSTRAINT ck_customer_directory_name_bytes "
                            + "CHECK (OCTET_LENGTH(directory_name_bytes) BETWEEN 1 AND 512 "
                            + "AND directory_name_bytes = CAST(name AS BINARY))");
        }
    }

    private static void addIndex(Connection c) throws SQLException {
        if (!indexExists(c, "idx_customer_directory")) {
            OrganizationMigrationChecks.execute(c,
                    "ALTER TABLE customer ADD INDEX idx_customer_directory "
                            + "(directory_group, directory_key, directory_name_bytes, id)");
        }
    }

    /** 目标结构只读核验：约束、索引列序、无前缀，且数据无空键/非法键。失败阻止开放。 */
    private static void verifyFinalSchema(Connection c) throws SQLException {
        require(OrganizationMigrationChecks.constraint(c, "customer", "ck_customer_directory_group")
                        && OrganizationMigrationChecks.constraint(c, "customer", "ck_customer_directory_key")
                        && OrganizationMigrationChecks.constraint(c, "customer", "ck_customer_directory_name_bytes"),
                "客户目录最终约束缺失，保持应用关闭");
        require(OrganizationMigrationChecks.count(c,
                "SELECT COUNT(*) FROM information_schema.columns "
                        + "WHERE table_schema=DATABASE() AND table_name='customer' "
                        + "AND column_name IN ('directory_group','directory_key','directory_name_bytes') "
                        + "AND IS_NULLABLE='NO'") == 3,
                "客户目录列非空约束缺失，保持应用关闭");
        require(OrganizationMigrationChecks.count(c,
                        "SELECT COUNT(*) FROM information_schema.columns "
                        + "WHERE table_schema=DATABASE() AND table_name='customer' AND ("
                        + "(column_name='directory_group' AND LOWER(DATA_TYPE)='tinyint' "
                        + "AND LOWER(COLUMN_TYPE) LIKE '%unsigned%') OR "
                        + "(column_name='directory_key' AND LOWER(DATA_TYPE)='varbinary' "
                        + "AND CHARACTER_MAXIMUM_LENGTH=768) OR "
                        + "(column_name='directory_name_bytes' AND LOWER(DATA_TYPE)='varbinary' "
                        + "AND CHARACTER_MAXIMUM_LENGTH=512 "
                        + "AND UPPER(EXTRA) LIKE '%STORED GENERATED%'))") == 3,
                "客户目录列类型或生成列缺失，保持应用关闭");
        require(OrganizationMigrationChecks.count(c,
                "SELECT COUNT(*) FROM information_schema.table_constraints "
                        + "WHERE table_schema=DATABASE() AND table_name='customer' "
                        + "AND constraint_type='CHECK' AND ENFORCED='YES' "
                        + "AND constraint_name IN ('ck_customer_directory_group',"
                        + "'ck_customer_directory_key','ck_customer_directory_name_bytes')") == 3,
                "客户目录 CHECK 未启用，保持应用关闭");
        require(java.util.List.of("directory_group", "directory_key", "directory_name_bytes", "id")
                        .equals(indexColumns(c, "idx_customer_directory")),
                "客户目录索引列序不完整或使用了前缀索引");
        require(OrganizationMigrationChecks.count(c,
                "SELECT COUNT(*) FROM information_schema.statistics "
                        + "WHERE table_schema=DATABASE() AND table_name='customer' "
                        + "AND index_name='idx_customer_directory' AND (SUB_PART IS NOT NULL OR NON_UNIQUE<>1)") == 0,
                "客户目录索引含前缀或非普通索引");
        require(OrganizationMigrationChecks.count(c,
                "SELECT COUNT(*) FROM customer WHERE directory_key IS NULL "
                        + "OR OCTET_LENGTH(directory_key) NOT BETWEEN 1 AND 768 "
                        + "OR directory_group IS NULL OR directory_group<0 OR directory_group>26 "
                        + "OR directory_name_bytes IS NULL "
                        + "OR directory_name_bytes<>CAST(name AS BINARY)") == 0,
                "客户目录数据存在空键、越界或与名称不符，保持应用关闭");
    }

    private static boolean indexExists(Connection c, String name) throws SQLException {
        return OrganizationMigrationChecks.count(c,
                "SELECT COUNT(*) FROM information_schema.statistics "
                        + "WHERE table_schema=DATABASE() AND table_name='customer' "
                        + "AND index_name='" + name + "'") > 0;
    }

    private static java.util.List<String> indexColumns(Connection c, String name) throws SQLException {
        java.util.List<String> columns = new java.util.ArrayList<>();
        try (PreparedStatement s = c.prepareStatement(
                "SELECT column_name FROM information_schema.statistics "
                        + "WHERE table_schema=DATABASE() AND table_name='customer' "
                        + "AND index_name=? ORDER BY seq_in_index")) {
            s.setString(1, name);
            try (ResultSet r = s.executeQuery()) {
                while (r.next()) columns.add(r.getString(1));
            }
        }
        return columns;
    }

    /** 业务字段核对摘要：按 ID 排序，拼接固定分隔的业务标量后取 SHA-256。 */
    private static String businessHash(Connection c) throws SQLException {
        try {
            MessageDigest digest = MessageDigest.getInstance("SHA-256");
            try (Statement s = c.createStatement();
                 ResultSet r = s.executeQuery(
                         "SELECT id, name, customer_type, contact_name, contact_phone, address, "
                                 + "notes, membership_expires_on, benefits_returned_amount, "
                                 + "activity_participation_count, no_win_count, source_order_at, "
                                 + "created_at, updated_at FROM customer ORDER BY id")) {
                while (r.next()) {
                    StringBuilder row = new StringBuilder();
                    for (int i = 1; i <= 14; i++) {
                        Object value = r.getObject(i);
                        row.append(i > 1 ? '\u001f' : '\u001e');
                        row.append(value == null ? "" : value.toString());
                    }
                    digest.update(row.toString().getBytes(StandardCharsets.UTF_8));
                }
            }
            return HexFormat.of().formatHex(digest.digest());
        } catch (Exception failure) {
            throw new SQLException("计算客户业务核对摘要失败", failure);
        }
    }

    private static String note(Connection c) throws SQLException {
        try (Statement s = c.createStatement();
             ResultSet r = s.executeQuery(
                     "SELECT note FROM customer_directory_migration_state WHERE id=1")) {
            return r.next() ? r.getString(1) : null;
        }
    }

    private static void require(boolean valid, String message) throws SQLException {
        OrganizationMigrationChecks.require(valid, message);
    }
}
