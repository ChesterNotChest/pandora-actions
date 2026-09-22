package com.pandora.server.schema;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import java.time.LocalDateTime;

/**
 * 用户。对应表 {@code app_user}（{@code user} 是多数数据库的保留字，故加前缀）。
 *
 * <p>见 {@code data-model} 的「用户记录其职位、职称与个人信息」：
 * 一条用户记录包含姓名、年龄、职位名、职称与 MBTI。
 *
 * <p><b>用户与部门、用户与团队均为多对多</b>，故这里<b>没有</b>
 * {@code department_id} 之类的外键列 —— 归属关系存在
 * {@code user_department} 与 {@code user_team} 两张关联表里。
 */
@Entity
@Table(name = "app_user")
public class User {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    /** 登录名。账号由管理员建立，系统不提供自助注册。 */
    @Column(nullable = false, unique = true, length = 64)
    private String username;

    /** BCrypt 口令散列。任何地方都不存明文。 */
    @Column(name = "password_hash", nullable = false, length = 100)
    private String passwordHash;

    @Column(nullable = false, length = 64)
    private String name;

    private Integer age;

    /** 职位名 —— 权限判定的唯一依据。 */
    @Column(nullable = false, length = 16)
    private Position position;

    /** 职称 —— 不参与权限判定，只用于展示、排布与 AI 上下文。 */
    @Column(name = "job_title", length = 32)
    private JobTitle jobTitle;

    @Column(length = 8)
    private String mbti;

    @Column(name = "avatar_url", length = 512)
    private String avatarUrl;

    /** 逻辑删除标记。离职同样以 {@link RecordStatus#DISABLED} 表达，记录保留。 */
    @Column(name = "record_status", nullable = false, length = 16)
    private RecordStatus recordStatus = RecordStatus.ACTIVE;

    @Column(name = "created_at", nullable = false)
    private LocalDateTime createdAt;

    @Column(name = "updated_at", nullable = false)
    private LocalDateTime updatedAt;

    public Long getId() {
        return id;
    }

    public void setId(Long id) {
        this.id = id;
    }

    public String getUsername() {
        return username;
    }

    public void setUsername(String username) {
        this.username = username;
    }

    public String getPasswordHash() {
        return passwordHash;
    }

    public void setPasswordHash(String passwordHash) {
        this.passwordHash = passwordHash;
    }

    public String getName() {
        return name;
    }

    public void setName(String name) {
        this.name = name;
    }

    public Integer getAge() {
        return age;
    }

    public void setAge(Integer age) {
        this.age = age;
    }

    public Position getPosition() {
        return position;
    }

    public void setPosition(Position position) {
        this.position = position;
    }

    public JobTitle getJobTitle() {
        return jobTitle;
    }

    public void setJobTitle(JobTitle jobTitle) {
        this.jobTitle = jobTitle;
    }

    public String getMbti() {
        return mbti;
    }

    public void setMbti(String mbti) {
        this.mbti = mbti;
    }

    public String getAvatarUrl() {
        return avatarUrl;
    }

    public void setAvatarUrl(String avatarUrl) {
        this.avatarUrl = avatarUrl;
    }

    public RecordStatus getRecordStatus() {
        return recordStatus;
    }

    public void setRecordStatus(RecordStatus recordStatus) {
        this.recordStatus = recordStatus;
    }

    public LocalDateTime getCreatedAt() {
        return createdAt;
    }

    public void setCreatedAt(LocalDateTime createdAt) {
        this.createdAt = createdAt;
    }

    public LocalDateTime getUpdatedAt() {
        return updatedAt;
    }

    public void setUpdatedAt(LocalDateTime updatedAt) {
        this.updatedAt = updatedAt;
    }
}
