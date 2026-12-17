package com.pandora.server.services.CustomerModule;

import org.springframework.beans.factory.InitializingBean;
import org.springframework.boot.sql.init.dependency.DependsOnDatabaseInitialization;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Component;

/**
 * 客户目录目标结构的只读启动检查（add-app-customer-alphabet-index）。
 *
 * <p>迁移完成后才允许开放：列、约束、索引列序与数据必须全部就绪，任何缺失都
 * 阻止启动，不降级运行、不切换旧路径。检查只执行 SELECT。
 */
@Component
@DependsOnDatabaseInitialization
public class CustomerDirectoryReadiness implements InitializingBean {

    private static final String CHECK =
            "SELECT COUNT(*) FROM information_schema.columns WHERE table_schema=DATABASE() "
                    + "AND table_name='customer' AND column_name IN "
                    + "('directory_group','directory_key','directory_name_bytes')";

    private final JdbcTemplate db;

    public CustomerDirectoryReadiness(JdbcTemplate db) {
        this.db = db;
    }

    @Override
    public void afterPropertiesSet() {
        require(longQuery(CHECK) == 3, "客户目录列未就绪：保持应用关闭并完成 V68 前向迁移");

        require(longQuery("SELECT COUNT(*) FROM information_schema.columns "
                        + "WHERE table_schema=DATABASE() AND table_name='customer' "
                        + "AND column_name IN ('directory_group','directory_key','directory_name_bytes') "
                        + "AND IS_NULLABLE='NO'") == 3,
                "客户目录列非空约束未就绪：保持应用关闭并完成 V68 前向迁移");

        require(longQuery("SELECT COUNT(*) FROM information_schema.columns "
                        + "WHERE table_schema=DATABASE() AND table_name='customer' AND ("
                        + "(column_name='directory_group' AND LOWER(DATA_TYPE)='tinyint' "
                        + "AND LOWER(COLUMN_TYPE) LIKE '%unsigned%') OR "
                        + "(column_name='directory_key' AND LOWER(DATA_TYPE)='varbinary' "
                        + "AND CHARACTER_MAXIMUM_LENGTH=768) OR "
                        + "(column_name='directory_name_bytes' AND LOWER(DATA_TYPE)='varbinary' "
                        + "AND CHARACTER_MAXIMUM_LENGTH=512 "
                        + "AND UPPER(EXTRA) LIKE '%STORED GENERATED%'))") == 3,
                "客户目录列类型或生成列未就绪：保持应用关闭并完成 V68 前向迁移");

        require(longQuery("SELECT COUNT(*) FROM information_schema.table_constraints "
                        + "WHERE table_schema=DATABASE() AND table_name='customer' "
                        + "AND constraint_type='CHECK' AND ENFORCED='YES' "
                        + "AND constraint_name IN ('ck_customer_directory_group',"
                        + "'ck_customer_directory_key','ck_customer_directory_name_bytes')") == 3,
                "客户目录 CHECK 未启用：保持应用关闭并完成 V68 前向迁移");

        var indexRows = db.queryForList(
                "SELECT column_name,sub_part,non_unique FROM information_schema.statistics "
                        + "WHERE table_schema=DATABASE() AND table_name='customer' "
                        + "AND index_name='idx_customer_directory' ORDER BY seq_in_index");
        var indexColumns = indexRows.stream()
                .map(row -> String.valueOf(row.get("COLUMN_NAME")))
                .toList();
        require(indexColumns.equals(java.util.List.of(
                        "directory_group", "directory_key", "directory_name_bytes", "id")),
                "客户目录索引列序不完整：保持应用关闭并完成 V68 前向迁移");
        require(indexRows.stream().allMatch(row -> row.get("SUB_PART") == null),
                "客户目录索引含前缀：保持应用关闭并完成 V68 前向迁移");
        require(indexRows.stream().allMatch(row ->
                        row.get("NON_UNIQUE") instanceof Number number && number.intValue() == 1),
                "客户目录索引不是普通索引：保持应用关闭并完成 V68 前向迁移");

        require(longQuery("SELECT COUNT(*) FROM customer WHERE directory_key IS NULL "
                        + "OR directory_key='' OR OCTET_LENGTH(directory_key)>768 "
                        + "OR directory_group<0 OR directory_group>26 "
                        + "OR directory_name_bytes IS NULL "
                        + "OR directory_name_bytes<>CAST(name AS BINARY)") == 0,
                "客户目录数据校验失败：保持应用关闭并完成 V68 前向迁移");
    }

    private long longQuery(String sql) {
        Long value = db.queryForObject(sql, Long.class);
        return value == null ? 0 : value;
    }

    private static void require(boolean valid, String message) {
        if (!valid) {
            throw new IllegalStateException(message);
        }
    }
}
