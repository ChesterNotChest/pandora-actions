package com.pandora.server.schema;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import jakarta.persistence.UniqueConstraint;

/**
 * 用户—团队关系：一条团队成员归属。
 *
 * <p>字段集合即表结构（{@code V18__user_team.sql}）。团队所属部门与负责人
 * <b>不</b>在此表达：前者取自团队实体的显式部门关联，后者取自团队记录的负责人字段；
 * 成员关系不替代负责人字段，也不复制团队的属性。
 *
 * <p>列类型与两端模块一致：用户标识是共享的 64 位整数，团队标识与团队表同为
 * 32 位无符号整数。没有创建时间列：本表不按创建时间排序或追溯起点，见
 * {@code standard--backend-data-model-common}。手动移除成员关系按两端标识物理删除
 * 关系行；端点停用/用户失权的自动级联复用 {@code disabled} 置失效并保留行，
 * 显式重新加入时由新增恢复旧行。用户与团队实体本身不因移除成员关系而删除。
 *
 * <p>见 openspec/specs/backend--user-team/spec.md。
 */
@Entity
@Table(name = "user_team",
        uniqueConstraints = @UniqueConstraint(name = "uk_user_team_pair",
                columnNames = {"user_id", "team_id"}))
public class UserTeam {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(name = "user_id", nullable = false, updatable = false)
    private Long userId;

    @Column(name = "team_id", nullable = false, updatable = false)
    private Integer teamId;

    /**
     * 失效标记。手动成员移除走物理删除；端点停用/用户失权的自动级联置 true。
     * 重新加入一个失效行时置回 false，不新增第二行。
     */
    @Column(name = "disabled", nullable = false)
    private boolean disabled;

    /** JPA 用。业务代码请用 {@link #create}。 */
    protected UserTeam() {
    }

    private UserTeam(long userId, int teamId) {
        this.userId = userId;
        this.teamId = teamId;
        this.disabled = false;
    }

    public static UserTeam create(long userId, int teamId) {
        return new UserTeam(userId, teamId);
    }

    /** 重新加入一个失效行，复用唯一键恢复。 */
    public void enable() {
        this.disabled = false;
    }

    /**
     * 自动级联失效：端点停用、部门不可见或用户失去查看资格时调用。
     *
     * <p>手动成员移除仍走物理删除，不调用本方法。
     */
    public void disable() {
        this.disabled = true;
    }

    public Long getId() {
        return id;
    }

    public Long getUserId() {
        return userId;
    }

    public Integer getTeamId() {
        return teamId;
    }

    public boolean isDisabled() {
        return disabled;
    }
}
