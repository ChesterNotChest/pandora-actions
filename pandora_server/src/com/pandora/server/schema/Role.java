package com.pandora.server.schema;

/** 用户职位；管理员和创始人是不同取值，但层级相同。 */
public enum Role {
    ADMIN, FOUNDER, DEPARTMENT_HEAD, TEAM_LEAD, EMPLOYEE
}
