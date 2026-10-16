package com.pandora.server.schema;

/**
 * 权限实体的前缀：放行准则。
 *
 * <p>准则的语义由 {@code backend--role-permission} 定义，本枚举只承载取值与解析，
 * 判定落在服务层 —— 准则不是「配置的字符串」，而是五选一的行为。
 */
public enum PermissionCriterion {

    /** 完全放行。 */
    MNG("mng"),

    /** 自己或下级；无下级时退化为「自己」。 */
    HIE("hie"),

    /** 自己相关。 */
    SLF("slf"),

    /** 仅资源本身关联人：任务比较创建者，部门与团队比较负责人。 */
    CRT("crt"),

    /** 拦截。 */
    STP("stp");

    private final String prefix;

    PermissionCriterion(String prefix) {
        this.prefix = prefix;
    }

    /** 权限实体串中的前缀。 */
    public String prefix() {
        return prefix;
    }

    /** 以该准则判定时是否需要读取资源本身的关联人（负责人或创建者）。 */
    public boolean usesResourceOwner() {
        return this == CRT || this == HIE || this == SLF;
    }

    /** 按前缀解析；未知前缀返回 {@code null}，由调用方按配置错误处理。 */
    public static PermissionCriterion fromPrefix(String prefix) {
        for (PermissionCriterion candidate : values()) {
            if (candidate.prefix.equalsIgnoreCase(prefix)) {
                return candidate;
            }
        }
        return null;
    }
}
