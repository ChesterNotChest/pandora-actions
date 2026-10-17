package com.pandora.server.schema;

import jakarta.persistence.AttributeConverter;
import jakarta.persistence.Converter;

/**
 * 职位名。
 *
 * <p>取值集合固定为五个，与 {@code backend--user} 的职位集合一致；落库取值是中文职位名
 * （而不是枚举名），故本枚举自带转换器。权限判定使用 {@link Role}，两者通过
 * {@link #toRole()} 对应 —— 持久化取值与判定取值分开，改名不必动配置表。
 */
public enum PositionName {

    /** 管理员。 */
    ADMIN("管理员", Role.ADMIN),

    /** 创始人。与管理员同级，取值不合并。 */
    FOUNDER("创始人", Role.FOUNDER),

    /** 部门老总。 */
    DEPARTMENT_HEAD("部门老总", Role.DEPARTMENT_HEAD),

    /** 团队长。 */
    TEAM_LEADER("团队长", Role.TEAM_LEAD),

    /** 员工。 */
    STAFF("员工", Role.EMPLOYEE);

    private final String label;

    private final Role role;

    PositionName(String label, Role role) {
        this.label = label;
        this.role = role;
    }

    /** 落库与展示用的中文职位名。 */
    public String label() {
        return label;
    }

    /** 权限矩阵与判定使用的职位取值。 */
    public Role toRole() {
        return role;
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
