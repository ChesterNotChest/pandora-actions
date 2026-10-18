package com.pandora.server.schema;

import jakarta.persistence.*;

/** 单份主页配置根；所有配置和目标退出操作均先锁定本记录。 */
@Entity @Table(name = "goal_home")
public class GoalHome {
    @Id private Long id;
    @Column(nullable = false) private long revision;
    @Column(nullable = false) private boolean disabled;
    protected GoalHome() {}
    public long getRevision() { return revision; }
    public void advance() { revision++; }
}
