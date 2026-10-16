package com.pandora.server.schema;

import jakarta.persistence.AttributeConverter;
import jakarta.persistence.Converter;

/**
 * 账号与记录的存活标记。全系统实体表共用同一套取值。
 *
 * <p><b>删除以 {@link #DISABLED} 表达，记录保留</b>：人员的「离职」、
 * 报告的「不再对外」都用它表达，任何地方都不做物理删除。
 *
 * <p>取值字面量与数据库 {@code ENUM('ENABLED','DISABLED')} 一一对应，
 * 转换只在 {@link Converter} 里发生一次。
 */
public enum AccountStatus {

    /** 在用。 */
    ENABLED,

    /** 已离职 / 已停用 / 已删除。记录仍在表里，只是不再参与业务。 */
    DISABLED;

    /** 判断是否为在用状态。 */
    public boolean isEnabled() {
        return this == ENABLED;
    }

    /**
     * 与数据库 {@code ENUM} 字面量的双向转换。
     *
     * <p>{@code autoApply} 打开，使实体字段无需逐个标注：
     * 只要字段类型是 {@link AccountStatus}，映射就是这里这一份。
     */
    @Converter(autoApply = true)
    public static class JpaConverter implements AttributeConverter<AccountStatus, String> {

        @Override
        public String convertToDatabaseColumn(AccountStatus attribute) {
            return attribute == null ? null : attribute.name();
        }

        @Override
        public AccountStatus convertToEntityAttribute(String dbData) {
            return dbData == null ? null : AccountStatus.valueOf(dbData);
        }
    }
}
