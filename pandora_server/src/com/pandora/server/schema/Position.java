package com.pandora.server.schema;

import jakarta.persistence.AttributeConverter;
import jakarta.persistence.Converter;

/**
 * 职位集合与分层。
 *
 * <p>分层为「管理员 ＝ 创始人 ＞ 部门老总 ＞ 团队长 ＞ 员工」：
 * <b>层级用于判定放行，取值用于记录身份</b>。管理员与创始人是两个
 * 独立取值，不合并；两者层级相同，因此互相看对方都算「同级」而非
 * 「下级」。
 *
 * <p>各职位对资源的放行范围见权限矩阵（{@code role_permission}），
 * 本枚举只提供分层这一项事实，不含任何放行判断。
 *
 * <p>中文名就是数据库 {@code ENUM} 里的字面量，也是权限矩阵里
 * {@code role_name} 的字面量，转换只在 {@link JpaConverter} 里发生一次。
 */
public enum Position {

    /** 管理员。 */
    ADMIN("管理员", 3),

    /** 创始人。与管理员层级相同，但取值独立。 */
    FOUNDER("创始人", 3),

    /** 部门老总。 */
    DEPT_HEAD("部门老总", 2),

    /** 团队长。 */
    TEAM_LEAD("团队长", 1),

    /** 员工。 */
    STAFF("员工", 0);

    private final String label;
    private final int level;

    Position(String label, int level) {
        this.label = label;
        this.level = level;
    }

    /** 数据库与界面使用的中文职位名。 */
    public String label() {
        return label;
    }

    /** 分层序号，数值越大层级越高。同层级的职位返回相同数值。 */
    public int level() {
        return level;
    }

    /**
     * 对应权限矩阵的行名。
     *
     * <p>两套取值不同：本枚举是用户表与界面用的中文职位名，
     * {@link Role} 是 {@code role_permission} 的行名。语义一一对应，
     * 转换只在这里发生一次 —— 服务层不自己拼字符串，否则矩阵的行名与
     * 用户表的取值会各说各话。
     *
     * <p>用穷举 {@code switch} 而不是按名称拼接：新增职位时编译期就会漏出来。
     */
    public Role role() {
        return switch (this) {
            case ADMIN -> Role.ADMIN;
            case FOUNDER -> Role.FOUNDER;
            case DEPT_HEAD -> Role.DEPARTMENT_HEAD;
            case TEAM_LEAD -> Role.TEAM_LEAD;
            case STAFF -> Role.EMPLOYEE;
        };
    }

    /**
     * 本职位是否严格高于另一个职位。
     *
     * <p>这是「下级」判定的唯一依据：{@code actor} 严格高于 {@code target}
     * 才叫下级，同级不算。员工没有更低的层级，因此员工的「自己或下级」
     * 自动退化为「只有自己」—— 这是有意设计，不是漏判。
     */
    public boolean isHigherThan(Position other) {
        return other != null && this.level > other.level;
    }

    /**
     * 本职位是否属于管理端准入名单（管理员、创始人、部门老总、团队长）。
     *
     * <p>只是名单本身的事实，准入判定归 {@code services} 的公开方法；
     * 且名单会随职位变更而变，故调用方每次判定都要用**当前**职位重取。
     */
    public boolean mayEnterAdminConsole() {
        return this != STAFF;
    }

    /**
     * 按中文职位名解析。找不到时抛出，不返回 {@code null} ——
     * 静默兜底会把「配置里写了错别字」变成「权限悄悄错一格」。
     *
     * @param label 中文职位名
     * @throws IllegalArgumentException 取值不在集合内
     */
    public static Position ofLabel(String label) {
        for (Position position : values()) {
            if (position.label.equals(label)) {
                return position;
            }
        }
        throw new IllegalArgumentException("未知职位名：" + label);
    }

    /** 与数据库 {@code ENUM} 字面量的双向转换。 */
    @Converter(autoApply = true)
    public static class JpaConverter implements AttributeConverter<Position, String> {

        @Override
        public String convertToDatabaseColumn(Position attribute) {
            return attribute == null ? null : attribute.label;
        }

        @Override
        public Position convertToEntityAttribute(String dbData) {
            return dbData == null ? null : Position.ofLabel(dbData);
        }
    }
}
