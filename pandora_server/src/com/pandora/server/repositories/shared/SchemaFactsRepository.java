package com.pandora.server.repositories.shared;

import org.springframework.jdbc.core.JdbcTemplate;
import com.pandora.server.services.shared.TargetSchemaContractValidator.SchemaFacts;
import com.pandora.server.services.shared.TargetSchemaContractValidator.ColumnFact;
import java.sql.*;
import java.util.*;
import org.springframework.stereotype.Repository;

/**
 * 启动期 schema 事实的只读取数：承接原组织启动检查的四段计数 SQL。
 *
 * <p>只读、不运行迁移、不改变判定阈值；由 {@code OrganizationSchemaReadiness}
 * 在既有启动时机调用。
 */
@Repository
public class SchemaFactsRepository implements SchemaFacts {

    private final JdbcTemplate db;

    public SchemaFactsRepository(JdbcTemplate db) {
        this.db = db;
    }

    /** 旧组织表（user_department / user_team）是否仍存在。 */
    public long legacyOrganizationTables() {
        Long value = db.queryForObject(
                "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema=DATABASE() "
                        + "AND table_name IN ('user_department','user_team')",
                Long.class);
        return value == null ? 0 : value;
    }

    /** 迁移完成标记：organization_write_guard 的 id=1 已 retired。 */
    public long writeGuardRetired() {
        Long value = db.queryForObject(
                "SELECT COUNT(*) FROM organization_write_guard WHERE id=1 AND retired=TRUE",
                Long.class);
        return value == null ? 0 : value;
    }

    /** 新组织/任务列是否齐备。 */
    public long organizationColumns() {
        Long value = db.queryForObject(
                "SELECT COUNT(*) FROM information_schema.columns WHERE table_schema=DATABASE() "
                        + "AND ((table_name='app_user' AND column_name IN ('department_id','team_id')) "
                        + "OR (table_name='task' AND column_name IN ('department_id','responsible_user_id') "
                        + "AND is_nullable='NO'))",
                Long.class);
        return value == null ? 0 : value;
    }

    /** 旧 task.disabled 列是否已清除。 */
    public long legacyTaskDisabledColumns() {
        Long value = db.queryForObject(
                "SELECT COUNT(*) FROM information_schema.columns WHERE table_schema=DATABASE() "
                        + "AND table_name='task' AND column_name='disabled'",
                Long.class);
        return value == null ? 0 : value;
    }
    @Override
    public boolean tableExists(String table) {
        String sql = "SELECT COUNT(*) FROM information_schema.TABLES "
                + "WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = ?";
        try (Connection connection = connection();
             PreparedStatement statement = connection.prepareStatement(sql)) {
            statement.setString(1, table);
            try (ResultSet rows = statement.executeQuery()) {
                return rows.next() && rows.getLong(1) > 0;
            }
        } catch (SQLException failure) {
            throw new IllegalStateException("读取表是否存在失败：" + table, failure);
        }
    }

    @Override
    public Optional<ColumnFact> column(String table, String column) {
        String sql = "SELECT DATA_TYPE, COLUMN_TYPE, IS_NULLABLE "
                + "FROM information_schema.COLUMNS "
                + "WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = ? AND COLUMN_NAME = ?";
        try (Connection connection = connection();
             PreparedStatement statement = connection.prepareStatement(sql)) {
            statement.setString(1, table);
            statement.setString(2, column);
            try (ResultSet rows = statement.executeQuery()) {
                if (!rows.next()) {
                    return Optional.empty();
                }
                return Optional.of(new ColumnFact(
                        rows.getString("DATA_TYPE"),
                        rows.getString("COLUMN_TYPE"),
                        "YES".equalsIgnoreCase(rows.getString("IS_NULLABLE"))));
            }
        } catch (SQLException failure) {
            throw new IllegalStateException("读取列事实失败：" + table + "." + column, failure);
        }
    }

    @Override
    public Set<String> columnNames(String table) {
        String sql = "SELECT COLUMN_NAME FROM information_schema.COLUMNS "
                + "WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = ? "
                + "ORDER BY ORDINAL_POSITION";
        try (Connection connection = connection();
             PreparedStatement statement = connection.prepareStatement(sql)) {
            statement.setString(1, table);
            try (ResultSet rows = statement.executeQuery()) {
                Set<String> names = new LinkedHashSet<>();
                while (rows.next()) {
                    names.add(rows.getString(1));
                }
                return Set.copyOf(names);
            }
        } catch (SQLException failure) {
            throw new IllegalStateException("读取表列清单失败：" + table, failure);
        }
    }

    private Connection connection() throws SQLException {
        Connection connection = Objects.requireNonNull(db.getDataSource()).getConnection();
        try {
            connection.setReadOnly(true);
        } catch (SQLException ignored) {
            // 校验语句本身只有 SELECT；驱动不支持只读提示时不改变只读行为。
        }
        return connection;
    }
}
