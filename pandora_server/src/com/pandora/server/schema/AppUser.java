package com.pandora.server.schema;

import jakarta.persistence.Column;
import jakarta.persistence.Convert;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

/**
 * 用户（表 {@code app_user}）。
 *
 * <p><b>⚠️ 这是依赖投影，不是用户模块的实体。</b>本表属 {@code backend--user}；
 * 组织三模块只需要「用户是否存在」「负责人姓名」「职位」三项事实，故本类只映射这三项
 * 所在的列，刻意不映射口令散列、年龄、电话与 MBTI。用户模块落地后应替换本类，
 * 见 {@code QUESTIONS.md}。
 *
 * <p>本类只读，不提供写入入口：组织模块不修改用户记录。
 */
@Entity
@Table(name = "app_user")
public class AppUser {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    @Column(name = "user_id")
    private Integer userId;

    @Column(name = "real_name", nullable = false, length = 64)
    private String realName;

    @Convert(converter = PositionName.PositionNameConverter.class)
    @Column(name = "position_name", nullable = false, columnDefinition = "ENUM('管理员','创始人','部门老总','团队长','员工')")
    private PositionName positionName;

    @Convert(converter = RecordStatus.RecordStatusConverter.class)
    @Column(name = "status", nullable = false, columnDefinition = "ENUM('ENABLED','DISABLED')")
    private RecordStatus status = RecordStatus.ENABLED;

    protected AppUser() {
    }

    public Integer getUserId() {
        return userId;
    }

    public String getRealName() {
        return realName;
    }

    public PositionName getPositionName() {
        return positionName;
    }

    public RecordStatus getStatus() {
        return status;
    }
}
