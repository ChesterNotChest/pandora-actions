package com.pandora.server.schema;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import java.time.Instant;

/**
 * 客户对接记录的最小事实：客户、书写人、业务对接时刻与完整正文。
 *
 * <p>只提供读取映射，不提供修改方法；本轮没有写入或删除入口。{@code id} 只是
 * 技术主键，不作为业务序号；排序由 {@code liaisonAt DESC, id DESC} 决定。
 * 作者姓名不在本实体持久化，由读取查询投影。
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

    protected Liaison() {
    }

    private Liaison(Long customerId, Long authorUserId, Instant liaisonAt, String content) {
        this.customerId = customerId;
        this.authorUserId = authorUserId;
        this.liaisonAt = liaisonAt;
        this.content = content;
    }

    /** 创建一条对接记录；字段已由服务层完成校验，作者来自认证身份。 */
    public static Liaison create(long customerId, long authorUserId, Instant liaisonAt,
                                 String content) {
        return new Liaison(customerId, authorUserId, liaisonAt, content);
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
}
