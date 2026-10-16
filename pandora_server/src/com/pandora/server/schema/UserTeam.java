package com.pandora.server.schema;

import jakarta.persistence.Column;
import jakarta.persistence.Convert;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

/**
 * 用户—团队关系（表 {@code user_team}）。
 *
 * <p><b>⚠️ 这是依赖投影，不是团队成员模块的实体。</b>本表属 {@code backend--user-team}；
 * {@code backend--user-department} 的「移除部门关系不得破坏团队归属一致性」需要成员一侧的事实，
 * 故本类只映射两端标识。团队成员模块落地后应替换本类，见 {@code QUESTIONS.md}。
 *
 * <p>本类只读：组织模块不维护团队成员关系。
 */
@Entity
@Table(name = "user_team")
public class UserTeam {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    @Column(name = "id")
    private Integer id;

    /** 逻辑外键 → {@code app_user.user_id}。 */
    @Column(name = "user_id", nullable = false)
    private Integer userId;

    /** 逻辑外键 → {@code team.team_id}。 */
    @Column(name = "team_id", nullable = false)
    private Integer teamId;

    @Convert(converter = RecordStatus.RecordStatusConverter.class)
    @Column(name = "status", nullable = false, columnDefinition = "ENUM('ENABLED','DISABLED')")
    private RecordStatus status = RecordStatus.ENABLED;

    protected UserTeam() {
    }

    public Integer getId() {
        return id;
    }

    public Integer getUserId() {
        return userId;
    }

    public Integer getTeamId() {
        return teamId;
    }

    public RecordStatus getStatus() {
        return status;
    }
}
