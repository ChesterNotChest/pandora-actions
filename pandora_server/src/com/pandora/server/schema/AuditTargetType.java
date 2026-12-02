package com.pandora.server.schema;

/**
 * 系统日志中的目标类型。
 *
 * <p>取值是稳定合同，不随实体类名或界面文案变化。{@link #GOAL_HOME} 是唯一的
 * 无单一目标标识类型：目标首页配置是一个全局单例。
 */
public enum AuditTargetType {
    USER,
    DEPARTMENT,
    TEAM,
    GOAL,
    GOAL_HOME,
    TASK,
    JOURNAL,
    TAG,
    COMMENT,
    CUSTOMER,
    MEMBERSHIP,
    CUSTOMER_MEMBERSHIP,
    CUSTOMER_USER,
    EMPLOYEE_CONTRACT
}
