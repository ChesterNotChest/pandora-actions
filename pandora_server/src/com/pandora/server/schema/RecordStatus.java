package com.pandora.server.schema;

import jakarta.persistence.AttributeConverter;
import jakarta.persistence.Converter;

/**
 * 逻辑删除标记。全系统所有实体表共用这一套取值，见 {@code data-model} 的
 * 「所有实体只做逻辑删除」。
 *
 * <p><b>这是一条实现层约束而非调用约定。</b>需求方的原话是「repo 层面不提供
 * 实体表的物理删除能力」—— 不是「不要调用删除」，而是<b>把删除能力从数据访问层
 * 拿掉</b>，使误用无从发生。故：
 *
 * <ul>
 *   <li>本枚举没有 {@code DELETED} —— 删除表达为 {@link #DISABLED}，
 *       记录仍在存储中</li>
 *   <li>{@code repositories/} 下的接口一律继承只读的
 *       {@code Repository}，不继承 {@code JpaRepository}，
 *       因此根本不存在 {@code delete} 方法可调（见 {@code LogicalRepository}）</li>
 * </ul>
 *
 * <p>人员「离职」也用 {@link #DISABLED} 表达 —— 见 {@code personnel-management}
 * 的「完整的人员生命周期」：离职不删除记录。
 */
public enum RecordStatus {

    /** 有效。 */
    ACTIVE("ACTIVE"),

    /** 已停用。删除与离职都落在这一取值上。 */
    DISABLED("DISABLED");

    private final String label;

    RecordStatus(String label) {
        this.label = label;
    }

    public String label() {
        return label;
    }

    public boolean isActive() {
        return this == ACTIVE;
    }

    public static RecordStatus of(String label) {
        for (RecordStatus s : values()) {
            if (s.label.equals(label)) {
                return s;
            }
        }
        throw new IllegalArgumentException("未知记录状态: " + label);
    }

    @Converter(autoApply = true)
    public static class Mapper implements AttributeConverter<RecordStatus, String> {

        @Override
        public String convertToDatabaseColumn(RecordStatus attribute) {
            return attribute == null ? null : attribute.label;
        }

        @Override
        public RecordStatus convertToEntityAttribute(String dbData) {
            return dbData == null ? null : RecordStatus.of(dbData);
        }
    }
}
