package com.pandora.server.schema;

import jakarta.validation.constraints.NotBlank;

import java.util.List;

/**
 * 组织架构相关的数据形状。
 */
public final class OrgDtos {

    private OrgDtos() {
    }

    /**
     * 组织架构树的一个节点。
     *
     * <p>树的构成依据<b>人员、部门与团队三者的关系</b>，不是「部门包含团队」——
     * 团队与部门之间没有硬关联，一个团队归属哪个部门由该团队负责人的所属部门
     * 决定。故节点类型有三：人、部门、团队。
     *
     * @param type     {@code user} / {@code department} / {@code team}
     * @param id       对应实体的 id
     * @param label    展示名
     * @param subtitle 次要说明，例如人的职称或团队的归属部门
     * @param children 下级节点
     */
    public record OrgNode(
            String type,
            Long id,
            String label,
            String subtitle,
            List<OrgNode> children) {
    }

    /** 部门视图。{@code leaderName} 为负责人姓名；团队归属靠它推导。 */
    public record DepartmentView(
            Long id,
            String name,
            Long leaderId,
            String leaderName,
            List<UserDtos.NamedRef> members) {
    }

    /**
     * 团队视图。<b>刻意没有部门字段</b> —— 归属由负责人推导。
     *
     * @param derivedDepartmentId   由负责人推导出的所属部门，可能为空
     *                              （负责人未归属任何部门）
     * @param derivedDepartmentName 该部门的名称
     */
    public record TeamView(
            Long id,
            String name,
            Long leaderId,
            String leaderName,
            Long derivedDepartmentId,
            String derivedDepartmentName,
            List<UserDtos.NamedRef> members) {
    }

    /** 创立部门并任命负责人。创始人逐级建立组织架构的第一步。 */
    public record SaveDepartmentRequest(
            @NotBlank(message = "部门名称不能为空") String name,
            Long leaderId) {
    }

    /** 在部门内创建团队并任命负责人。部门负责人为本部门做这一步。 */
    public record SaveTeamRequest(
            @NotBlank(message = "团队名称不能为空") String name,
            Long leaderId) {
    }

    /** 团队负责人把人员加入本团队。 */
    public record MemberRequest(Long userId) {
    }
}
