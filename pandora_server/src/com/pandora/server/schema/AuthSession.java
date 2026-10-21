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
 * <p>令牌本身不落库：只保存它的 SHA-256 摘要。即使数据库被读走，摘要在
 * 不知道原令牌的情况下也不能直接拿来访问接口。退出把记录标为撤销而不删除，
 * 重复退出不会把凭据退活。
 *
 * <p>绝对到期时刻由签发时写入，之后不再延长；过期凭据一律按未认证处理。
 */
@Entity
@Table(name = "auth_session")
public class AuthSession {

    /** 令牌摘要，主键。 */
    @Id
    @Column(name = "token_digest", nullable = false, length = 64)
    private String tokenDigest;

    /** 持有者。 */
    @Column(name = "user_id", nullable = false)
    private Long userId;

    /** 签发通道；管理端通道每次请求都要按当前职位复核准入。 */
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
        this.tokenDigest = tokenDigest;
        this.userId = userId;
        this.channel = channel;
        this.issuedAt = issuedAt;
        this.expiresAt = expiresAt;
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
