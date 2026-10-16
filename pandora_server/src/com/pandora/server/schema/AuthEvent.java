package com.pandora.server.schema;

import jakarta.persistence.*;
import java.time.Instant;

@Entity
@Table(name = "auth_event")
public class AuthEvent {
    @Id @GeneratedValue(strategy = GenerationType.IDENTITY) private Long id;
    @Column(name = "occurred_at", nullable = false) private Instant occurredAt;
    @Column(nullable = false, length = 64) private String source;
    @Column(nullable = false, length = 32) private String outcome;
    protected AuthEvent() { }
    public AuthEvent(Instant at, String source, String outcome) {
        this.occurredAt = at; this.source = source; this.outcome = outcome;
    }
}
