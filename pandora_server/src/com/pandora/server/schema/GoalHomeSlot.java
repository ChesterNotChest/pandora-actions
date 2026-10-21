package com.pandora.server.schema;

import jakarta.persistence.*;

/** 固定槽位可清空和复用，仓储不提供物理删除。 */
@Entity @Table(name = "goal_home_slot")
public class GoalHomeSlot {
    @Id private Integer position;
    @Column(name = "goal_id") private Long goalId;
    @Column(nullable = false) private boolean disabled;
    protected GoalHomeSlot() {}
    public Long getGoalId() { return goalId; }
    public boolean isDisabled() { return disabled; }
    public void assign(Long goalId) { this.goalId = goalId; this.disabled = goalId == null; }
}
