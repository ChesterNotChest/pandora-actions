package com.pandora.server.schema;

import jakarta.persistence.*;
import java.time.Instant;

@Entity
@Table(name = "auth_session")
public class AuthSession {
    @Id @Column(name = "token_digest", length = 64) private String tokenDigest;
    @Column(name = "user_id", nullable = false) private Long userId;
    @Column(name = "expires_at", nullable = false) private Instant expiresAt;
    @Column(nullable = false) private boolean revoked;
    protected AuthSession() { }
    public AuthSession(String digest, long userId, Instant expiresAt) {
        this.tokenDigest = digest; this.userId = userId; this.expiresAt = expiresAt;
    }
    public Long getUserId() { return userId; }
    public boolean validAt(Instant now) { return !revoked && now.isBefore(expiresAt); }
    public void revoke() { revoked = true; }
}
