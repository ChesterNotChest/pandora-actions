package com.pandora.server.schema;

import jakarta.persistence.*;
import java.time.Instant;

@Entity
@Table(name = "login_guard")
public class LoginGuard {
    @Id @Column(name = "guard_key", length = 64) private String guardKey;
    @Column(name = "window_start", nullable = false) private Instant windowStart;
    @Column(nullable = false) private int failures;
    @Column(name = "blocked_until") private Instant blockedUntil;
    protected LoginGuard() { }
    public boolean blockedAt(Instant now) { return blockedUntil != null && now.isBefore(blockedUntil); }
    public void reset(Instant now) { windowStart = now; failures = 0; blockedUntil = null; }
    public void fail(Instant now, int threshold, long windowSeconds, long blockSeconds) {
        if (!now.isBefore(windowStart.plusSeconds(windowSeconds))) {
            windowStart = now; failures = 0;
        }
        failures++;
        if (failures >= threshold) blockedUntil = now.plusSeconds(blockSeconds);
    }
}
