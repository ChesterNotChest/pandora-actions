package com.pandora.server.schema;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import org.hibernate.annotations.CreationTimestamp;
import org.hibernate.annotations.UpdateTimestamp;

import java.time.Instant;

/**
 * 会员定义；客户通过 {@link CustomerMembership} 引用它，不在客户侧复制权益正文。
 *
 * <p>长度上限（名称 64、权益 4000 码点）由服务层按码点校验；本实体只保存事实。
 */
@Entity
@Table(name = "membership")
public class Membership {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(name = "name", nullable = false, length = 64)
    private String name;

    @Column(name = "benefits_content", nullable = false, columnDefinition = "TEXT")
    private String benefitsContent;

    @CreationTimestamp
    @Column(name = "created_at", nullable = false, updatable = false, columnDefinition = "DATETIME(3)")
    private Instant createdAt;

    @UpdateTimestamp
    @Column(name = "updated_at", nullable = false, columnDefinition = "DATETIME(3)")
    private Instant updatedAt;

    protected Membership() {
    }

    public Membership(String name, String benefitsContent) {
        this.name = name;
        this.benefitsContent = benefitsContent;
    }

    /** 目录维护是全量替换，名称和权益正文都由服务层重新校验。 */
    public void update(String name, String benefitsContent) {
        this.name = name;
        this.benefitsContent = benefitsContent;
    }

    public Long getId() {
        return id;
    }

    public String getName() {
        return name;
    }

    public String getBenefitsContent() {
        return benefitsContent;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }

    public Instant getUpdatedAt() {
        return updatedAt;
    }
}