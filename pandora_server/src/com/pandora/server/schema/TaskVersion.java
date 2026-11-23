package com.pandora.server.schema;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import org.hibernate.annotations.Immutable;

import java.time.Instant;

/** 任务版本的不可变持久化事实；只允许仓储追加，不提供 setter/更新/删除能力。 */
@Entity
@Immutable
@Table(name = "task_version")
public class TaskVersion {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(name = "task_id", nullable = false)
    private Long taskId;

    @Column(name = "version_no", nullable = false)
    private long versionNo;

    @Column(name = "recorded_at", nullable = false)
    private Instant recordedAt;

    @Column(name = "actor_user_id", nullable = false)
    private long actorUserId;

    @Column(name = "actor_name", nullable = false, length = 200)
    private String actorName;

    @Column(name = "action_code", nullable = false, length = 64)
    private String actionCode;

    @Column(name = "source_version_id")
    private Long sourceVersionId;

    @Column(name = "change_summary", nullable = false, length = 400)
    private String changeSummary;

    @Column(name = "snapshot_json", nullable = false, columnDefinition = "MEDIUMTEXT")
    private String snapshotJson;

    @Column(name = "content_hash", nullable = false, length = 64)
    private String contentHash;

    protected TaskVersion() {
    }

    public TaskVersion(Long taskId, long versionNo, Instant recordedAt, long actorUserId,
                       String actorName, String actionCode, Long sourceVersionId,
                       String changeSummary, String snapshotJson, String contentHash) {
        this.taskId = taskId;
        this.versionNo = versionNo;
        this.recordedAt = recordedAt;
        this.actorUserId = actorUserId;
        this.actorName = actorName;
        this.actionCode = actionCode;
        this.sourceVersionId = sourceVersionId;
        this.changeSummary = changeSummary;
        this.snapshotJson = snapshotJson;
        this.contentHash = contentHash;
    }

    public Long getId() { return id; }
    public Long getTaskId() { return taskId; }
    public long getVersionNo() { return versionNo; }
    public Instant getRecordedAt() { return recordedAt; }
    public long getActorUserId() { return actorUserId; }
    public String getActorName() { return actorName; }
    public String getActionCode() { return actionCode; }
    public Long getSourceVersionId() { return sourceVersionId; }
    public String getChangeSummary() { return changeSummary; }
    public String getSnapshotJson() { return snapshotJson; }
    public String getContentHash() { return contentHash; }
}
