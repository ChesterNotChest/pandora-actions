package com.pandora.server.schema;

import jakarta.persistence.AttributeConverter;
import jakarta.persistence.Converter;

/**
 * 职位名 —— 权限判定的<b>唯一依据</b>。
 *
 * <p>取值集合照抄 {@code access-control} 的「职位集合与分层」：管理员、创始人、
 * 部门老总、团队长、员工。中文即存储值，不做翻译。
 *
 * <p><b>管理员与创始人同级但不合并。</b>二者的层级相同（都高于部门老总），
 * 但取值是两个 —— 需求方给出的理由是「权限实体分配切实存在差异」。
 * 等号的语义服务的是「下属与自己」这件事，即两者在判定上下级时同级，
 * 而不是它们是同一个东西。故 {@link #level()} 相同而枚举常量各自独立。
 *
 * <p>本枚举与 {@link JobTitle} 是两个不同的概念，勿混：职位名参与权限判定，
 * 职称不参与。
 */
public enum Position {

    ADMIN("管理员", 4),
    FOUNDER("创始人", 4),
    DEPT_HEAD("部门老总", 3),
    TEAM_LEAD("团队长", 2),
    STAFF("员工", 1);

    private final String label;
    private final int level;

    Position(String label, int level) {
        this.label = label;
        this.level = level;
    }

    /** 中文取值，也是数据库中的存储值。 */
    public String label() {
        return label;
    }

    /** 层级数字，越大越高。管理员与创始人同级。 */
    public int level() {
        return level;
    }

    /** 本职位是否严格高于另一职位。同级返回 false。 */
    public boolean higherThan(Position other) {
        return this.level > other.level;
    }

    public static Position of(String label) {
        for (Position p : values()) {
            if (p.label.equals(label)) {
                return p;
            }
        }
        throw new IllegalArgumentException("未知职位名: " + label);
    }

    /**
     * 枚举 ↔ 中文标签。存进数据库的是规格里写的那个中文值，不是常量名 ——
     * 这样规格改字面量时改的只有 {@link #label}，而不是全库的数据。
     */
    @Converter(autoApply = true)
    public static class Mapper implements AttributeConverter<Position, String> {

        @Override
        public String convertToDatabaseColumn(Position attribute) {
            return attribute == null ? null : attribute.label;
        }

        @Override
        public Position convertToEntityAttribute(String dbData) {
            return dbData == null ? null : Position.of(dbData);
        }
    }
}
