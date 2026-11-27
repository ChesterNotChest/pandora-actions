package com.pandora.server.repositories.shared;

import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Repository;

/**
 * 启动期 schema 事实的只读取数：承接原组织启动检查的四段计数 SQL。
 *
 * <p>只读、不运行迁移、不改变判定阈值；由 {@code OrganizationSchemaReadiness}
 * 在既有启动时机调用。
 */
@Repository
public class SchemaFactsRepository {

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
}
