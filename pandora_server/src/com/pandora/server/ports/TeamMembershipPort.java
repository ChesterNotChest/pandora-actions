package com.pandora.server.ports;
/** 团队成员模块提供有效成员在部门团队中的归属事实。 */
public interface TeamMembershipPort { boolean memberOfDepartmentTeam(Long userId, Integer deptId); }
