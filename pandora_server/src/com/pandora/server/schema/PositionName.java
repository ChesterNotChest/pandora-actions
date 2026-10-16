package com.pandora.server.schema;

import jakarta.persistence.AttributeConverter;
import jakarta.persistence.Converter;

/**
 * 职位名。
 *
 * <p>取值集合固定为五个，与 {@code backend--user} 的职位集合一致。分层为
 * 「管理员 ＝ 创始人 ＞ 部门老总 ＞ 团队长 ＞ 员工」：管理员与创始人在判定上下级时同级，
 * 但仍是两个独立取值，不合并 —— 两者在权限配置上的差异是真实存在的。
 *
 * <p>落库取值是中文职位名（而不是枚举名），故本枚举自带转换器。
 */
public enum PositionName {

    /** 管理员。 */
    ADMIN("管理员", 4),

    /** 创始人。与管理员同级，取值不合并。 */
    FOUNDER("创始人", 4),

    /** 部门老总。 */
    DEPARTMENT_HEAD("部门老总", 3),

    /** 团队长。 */
    TEAM_LEADER("团队长", 2),

    /** 员工。 */
    STAFF("员工", 1);

    private final String label;

    private final int level;

    PositionName(String label, int level) {
        this.label = label;
        this.level = level;
    }

    /** 落库与展示用的中文职位名。 */
    public String label() {
        return label;
    }

    /** 分层权重，仅用于本枚举内的上下级比较。 */
    public int level() {
        return level;
    }

    /**
     * 是否严格高于另一职位。
     *
     * <p>「严格」是判定下级的关键：同级不算下级（管理员与创始人互为同级）。
     */
    public boolean strictlyAbove(PositionName other) {
        return other != null && level > other.level;
    }

    /** 是否为管理员或创始人 —— 部门创建与全局组织维护的资格判据。 */
    public boolean isAdministratorOrFounder() {
        return this == ADMIN || this == FOUNDER;
    }

    /** 按落库的中文职位名解析。 */
    public static PositionName fromLabel(String label) {
        for (PositionName candidate : values()) {
            if (candidate.label.equals(label)) {
                return candidate;
            }
        }
        return null;
    }

    /** 中文职位名与枚举之间的转换。 */
    @Converter
    public static class PositionNameConverter implements AttributeConverter<PositionName, String> {

        @Override
        public String convertToDatabaseColumn(PositionName attribute) {
            return attribute == null ? null : attribute.label;
        }

        @Override
        public PositionName convertToEntityAttribute(String dbData) {
            return dbData == null ? null : fromLabel(dbData);
        }
    }
}
