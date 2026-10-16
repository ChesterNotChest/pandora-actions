package com.pandora.server.schema;

/**
 * 权限实体的后缀：作用资源。
 *
 * <p>七类资源各有一个后缀；本变更的部门、团队与用户—部门三个模块只使用
 * {@link #DEPT} 与 {@link #TEAM}，其余取值列出是为了让「权限实体三段」在本枚举里是完整的，
 * 不必等别的模块落地才补一个取值。
 */
public enum PermissionResource {

    /** 用户。 */
    USER("user"),

    /** 任务。 */
    TASK("task"),

    /** 部门。 */
    DEPT("dept"),

    /** 团队。 */
    TEAM("team"),

    /** 日志。 */
    JRNL("jrnl"),

    /** AI 分析报告。 */
    AIRP("airp"),

    /** 目标。 */
    GOAL("goal");

    private final String suffix;

    PermissionResource(String suffix) {
        this.suffix = suffix;
    }

    /** 权限实体串中的后缀。 */
    public String suffix() {
        return suffix;
    }

    /** 由「前缀:中缀:后缀」拼出权限实体名。 */
    public static String entityName(PermissionCriterion criterion, PermissionOperation operation, PermissionResource resource) {
        return criterion.prefix() + ":" + operation.infix() + ":" + resource.suffix();
    }
}
