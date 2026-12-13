package com.pandora.server.schema;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import java.time.Instant;

/**
 * 客户对接记录的事实：客户、书写人、业务对接时刻、完整正文与审核终态。
 *
 * <p>作者姓名不在本实体持久化，由读取查询投影。历史迁移行允许
 * {@code APPROVED} 且审核字段为空，不伪造历史审核事实。
 */
@Entity
@Table(name = "liaison")
public class Liaison {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(name = "customer_id", nullable = false, updatable = false)
    private Long customerId;

    @Column(name = "author_user_id", nullable = false, updatable = false)
    private Long authorUserId;

    @Column(name = "liaison_at", nullable = false, updatable = false,
            columnDefinition = "DATETIME(3)")
    private Instant liaisonAt;

    @Column(name = "content", nullable = false, updatable = false,
            columnDefinition = "TEXT")
    private String content;

    @Enumerated(EnumType.STRING)
    @Column(name = "status", nullable = false, length = 16)
    private LiaisonStatus status;

    @Column(name = "reviewer_user_id")
    private Long reviewerUserId;

    @Column(name = "reviewed_at", columnDefinition = "DATETIME(3)")
    private Instant reviewedAt;

    @Column(name = "review_comment", columnDefinition = "TEXT")
    private String reviewComment;

    protected Liaison() {
    }

    private Liaison(Long customerId, Long authorUserId, Instant liaisonAt, String content,
                    LiaisonStatus status, Long reviewerUserId, Instant reviewedAt,
                    String reviewComment) {
        this.customerId = customerId;
        this.authorUserId = authorUserId;
        this.liaisonAt = liaisonAt;
        this.content = content;
        this.status = status;
        this.reviewerUserId = reviewerUserId;
        this.reviewedAt = reviewedAt;
        this.reviewComment = reviewComment;
    }

    /**
     * 兼容历史/迁移测试的默认创建路径：直接落 APPROVED 且不带审核事实。
     *
     * <p>API 创建不得使用本方法绕过创始人免审查/员工待审分流。
     */
    public static Liaison create(long customerId, long authorUserId, Instant liaisonAt,
                                 String content) {
        return new Liaison(customerId, authorUserId, liaisonAt, content,
                LiaisonStatus.APPROVED, null, null, null);
    }

    /** 员工新增：进入待审，审核字段为空。 */
    public static Liaison pending(long customerId, long authorUserId, Instant liaisonAt,
                                  String content) {
        return new Liaison(customerId, authorUserId, liaisonAt, content,
                LiaisonStatus.PENDING, null, null, null);
    }

    /** 创始人免审查：创建事务内由本人审核并直接 APPROVED。 */
    public static Liaison approvedByFounder(long customerId, long authorUserId, Instant liaisonAt,
                                            String content, Instant reviewedAt) {
        return new Liaison(customerId, authorUserId, liaisonAt, content,
                LiaisonStatus.APPROVED, authorUserId, reviewedAt, null);
    }

    /** 创始人显式审核一条待审记录；调用方已持有行锁并复核 PENDING。 */
    public void review(long reviewerUserId, Instant reviewedAt, boolean accepted,
                       String reviewComment) {
        if (status != LiaisonStatus.PENDING) {
            throw new IllegalStateException("liaison is not pending");
        }
        this.status = accepted ? LiaisonStatus.APPROVED : LiaisonStatus.REJECTED;
        this.reviewerUserId = reviewerUserId;
        this.reviewedAt = reviewedAt;
        this.reviewComment = reviewComment;
    }

    public Long getId() {
        return id;
    }

    public Long getCustomerId() {
        return customerId;
    }

    public Long getAuthorUserId() {
        return authorUserId;
    }

    public Instant getLiaisonAt() {
        return liaisonAt;
    }

    public String getContent() {
        return content;
    }

    public LiaisonStatus getStatus() {
        return status;
    }

    public Long getReviewerUserId() {
        return reviewerUserId;
    }

    public Instant getReviewedAt() {
        return reviewedAt;
    }

    public String getReviewComment() {
        return reviewComment;
    }
}
