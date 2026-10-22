package com.pandora.server.schema;

import jakarta.persistence.*;
import java.time.Instant;

@Entity
@Table(name = "comment")
public class Comment {
    @Id @GeneratedValue(strategy = GenerationType.IDENTITY)
    @Column(name = "comment_id") private Long id;
    @Column(nullable = false, columnDefinition = "LONGTEXT") private String comment;
    @Enumerated(EnumType.STRING) @Column(name = "target_type", nullable = false, length = 16)
    private TargetType targetType;
    @Column(name = "target_id", nullable = false) private long targetId;
    @Column(name = "creator_id", nullable = false, updatable = false) private long creatorId;
    @Column(name = "created_at", nullable = false, updatable = false, columnDefinition = "DATETIME(3)")
    private Instant createdAt;
    @Column(nullable = false) private boolean disabled;
    protected Comment() { }
    public Comment(String comment, TargetType type, long targetId, long creatorId, Instant createdAt) {
        this.comment = comment; this.targetType = type; this.targetId = targetId;
        this.creatorId = creatorId; this.createdAt = createdAt;
    }
    public Long getId() { return id; }
    public String getComment() { return comment; }
    public TargetType getTargetType() { return targetType; }
    public long getTargetId() { return targetId; }
    public long getCreatorId() { return creatorId; }
    public Instant getCreatedAt() { return createdAt; }
    public boolean isDisabled() { return disabled; }
    public void disable() { disabled = true; }
}
