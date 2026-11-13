package com.pandora.server.schema;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import java.time.Instant;

/**
 * 服务端会话记录。
 *
 * <p>访问令牌与长期刷新令牌本身都不落库：只保存各自的 SHA-256 摘要。即使
 * 数据库被读走，摘要在不知道原令牌的情况下也不能直接拿来访问接口。退出把
 * 记录标为撤销而不删除，重复退出不会把凭据退活。
 *
 * <p>访问凭据的到期时刻由签发时写入，且始终是一个绝对时刻：过期访问凭据
 * 一律按未认证处理。员工端（{@link AuthChannel#FIELD}）的访问凭据之外另有
 * 一个长期刷新凭据摘要 {@link #refreshDigest}，它不随时间到期，只由显式
 * 退出、改密、重置、停用等安全撤销终止；刷新只签发新的访问凭据，不会让
 * 已撤销的会话恢复。管理端通道没有刷新凭据，仍按签发时的绝对到期时刻失效。
 */
@Entity
@Table(name = "auth_session")
public class AuthSession {

    /** 访问令牌摘要，主键。 */
    @Id
    @Column(name = "token_digest", nullable = false, length = 64)
    private String tokenDigest;

    /**
     * 员工端长期刷新凭据摘要。
     *
     * <p>只保存摘要，原文只在登录/刷新响应中交付；为空表示该会话没有刷新
     * 能力（管理端与改造前的历史会话）。刷新凭据不随访问凭据到期，退出与
     * 安全撤销会把同一刷新凭据下所有访问记录一并撤销。
     */
    @Column(name = "refresh_digest", length = 64)
    private String refreshDigest;

    /** 持有者。 */
    @Column(name = "user_id", nullable = false)
    private Long userId;

    /** 签发通道；只用于凭据隔离，管理端通道不按职位复核。 */
    @Enumerated(EnumType.STRING)
    @Column(name = "channel", nullable = false, length = 16)
    private AuthChannel channel;

    @Column(name = "issued_at", nullable = false, columnDefinition = "DATETIME(3)")
    private Instant issuedAt;

    @Column(name = "expires_at", nullable = false, columnDefinition = "DATETIME(3)")
    private Instant expiresAt;

    @Column(name = "revoked", nullable = false)
    private boolean revoked;

    protected AuthSession() {
        // JPA 需要无参构造。
    }

    public AuthSession(String tokenDigest, Long userId, AuthChannel channel,
                       Instant issuedAt, Instant expiresAt) {
        this(tokenDigest, userId, channel, issuedAt, expiresAt, null);
    }

    public AuthSession(String tokenDigest, Long userId, AuthChannel channel,
                       Instant issuedAt, Instant expiresAt, String refreshDigest) {
        this.tokenDigest = tokenDigest;
        this.userId = userId;
        this.channel = channel;
        this.issuedAt = issuedAt;
        this.expiresAt = expiresAt;
        this.refreshDigest = refreshDigest;
        this.revoked = false;
    }

    public String getTokenDigest() {
        return tokenDigest;
    }

    public Long getUserId() {
        return userId;
    }

    public AuthChannel getChannel() {
        return channel;
    }

    public String getRefreshDigest() {
        return refreshDigest;
    }

    public boolean hasRefreshCredential() {
        return refreshDigest != null;
    }

    public Instant getIssuedAt() {
        return issuedAt;
    }

    public Instant getExpiresAt() {
        return expiresAt;
    }

    public boolean isRevoked() {
        return revoked;
    }

    /** 当前是否可用：未撤销且未到期。 */
    public boolean usableAt(Instant now) {
        return !revoked && now.isBefore(expiresAt);
    }

    public void revoke() {
        this.revoked = true;
    }
}
