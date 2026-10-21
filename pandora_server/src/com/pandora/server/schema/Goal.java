package com.pandora.server.schema;

import jakarta.persistence.*;
import java.time.Instant;

@Entity
@Table(name = "goal")
public class Goal {
    @Id @GeneratedValue(strategy = GenerationType.IDENTITY) private Long id;
    @Column(nullable = false, columnDefinition = "longtext") private String content;
    @Column(name = "creator_id", nullable = false, updatable = false) private Long creatorId;
    @Column(name = "edited_at", nullable = false, columnDefinition = "DATETIME(3)") private Instant editedAt;
    @Enumerated(EnumType.STRING) @Column(nullable = false, length = 16) private GoalState state;
    @Column(nullable = false) private boolean disabled;

    protected Goal() {}
    public Goal(String content, long creatorId, Instant now) {
        this.content = content; this.creatorId = creatorId; this.editedAt = now;
        this.state = GoalState.IN_PROGRESS;
    }
    public Long getId() { return id; }
    public String getContent() { return content; }
    public Long getCreatorId() { return creatorId; }
    public Instant getEditedAt() { return editedAt; }
    public GoalState getState() { return state; }
    public boolean isDisabled() { return disabled; }
    public void edit(String content, Instant now) { this.content = content; this.editedAt = now; }
    public void archive(Instant now) { state = GoalState.ARCHIVED; editedAt = now; }
    public void disable(Instant now) { disabled = true; editedAt = now; }
}
