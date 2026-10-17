package com.pandora.server.schema;

import jakarta.persistence.AttributeConverter;
import jakarta.persistence.Converter;

/**
 * 逻辑删除标志。
 *
 * <p>全系统实体表只做逻辑删除：删除、离职、停用一律置 {@link #DISABLED}，记录仍在存储中。
 * 持久层不提供物理删除能力，见 {@code openspec/specs/standard--backend-data-model-common}。
 *
 * <p>落库取值为 {@code ENABLED} / {@code DISABLED}，与迁移脚本的 ENUM 取值一致。
 */
public enum RecordStatus {

    /** 有效。 */
    ENABLED,

    /** 已停用；表达删除、离职或停用，不表示记录被移除。 */
    DISABLED;

    /**
     * 枚举名与落库取值一致，转换只做透传。
     *
     * <p>转换器存在的意义不在取名，而在让实体声明「这一列是受控取值」，
     * 从而不会有人把一个随意字符串写进去。
     */
    @Converter
    public static class RecordStatusConverter implements AttributeConverter<RecordStatus, String> {

        @Override
        public String convertToDatabaseColumn(RecordStatus attribute) {
            return attribute == null ? null : attribute.name();
        }

        @Override
        public RecordStatus convertToEntityAttribute(String dbData) {
            return dbData == null ? null : RecordStatus.valueOf(dbData);
        }
    }
}
