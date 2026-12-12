package com.pandora.server.schema;

import jakarta.persistence.*;

@Entity
@Table(name = "tag_target")
public class TagTarget {
    @Id @GeneratedValue(strategy = GenerationType.IDENTITY) private Long id;
    @Column(name = "tag_id", nullable = false) private long tagId;
    @Enumerated(EnumType.STRING) @Column(name = "target_type", nullable = false, length = 16)
    private TargetType targetType;
    @Column(name = "target_id", nullable = false) private long targetId;
    @Column(name = "selection_order", nullable = false) private long selectionOrder;
    @Column(nullable = false) private boolean disabled;
    protected TagTarget() { }
    public TagTarget(long tagId, TargetType type, long targetId, long order) {
        this.tagId = tagId; this.targetType = type; this.targetId = targetId; this.selectionOrder = order;
    }
    public long getTagId() { return tagId; }
    public long getTargetId() { return targetId; }
    public TargetType getTargetType() { return targetType; }
    public long getSelectionOrder() { return selectionOrder; }
    public void reorder(long order) { selectionOrder = order; }
    public boolean isDisabled() { return disabled; }
    public void disable() { disabled = true; }
    public void restore(long order) { disabled = false; selectionOrder = order; }
}
