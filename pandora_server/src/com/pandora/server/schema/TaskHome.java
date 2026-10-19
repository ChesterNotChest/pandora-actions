package com.pandora.server.schema;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

/** 公司十大任务配置根；revision 为并发写入令牌。 */
@Entity
@Table(name = "task_home")
public class TaskHome {
    @Id
    private Long id;
    @Column(nullable = false)
    private long revision;
    @Column(nullable = false)
    private boolean disabled;

    protected TaskHome() {}

    public long getRevision() { return revision; }
    public void advance() { revision++; }
}
