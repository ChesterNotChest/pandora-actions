package com.pandora.server.schema;

import jakarta.persistence.*;
import java.time.Instant;
import java.time.LocalDate;

@Entity
@Table(name = "journal")
public class Journal {
    @Id @GeneratedValue(strategy = GenerationType.IDENTITY) private Long id;
    @Column(nullable = false, columnDefinition = "longtext") private String content;
    @Column(name = "creator_id", nullable = false, updatable = false) private Long creatorId;
    @Column(name = "business_date", nullable = false, updatable = false) private LocalDate date;
    @Column(nullable = false) private boolean disabled;
    /** 创建时刻：写窗口「新建后 24 小时内」的唯一依据，创建后不再改变。 */
    @Column(name = "created_at", nullable = false, updatable = false, columnDefinition = "DATETIME(3)")
    private Instant createdAt;
    protected Journal() { }
    public Journal(String content, long creatorId, LocalDate date) {
        this(content, creatorId, date, Instant.now());
    }
    public Journal(String content, long creatorId, LocalDate date, Instant createdAt) {
        this.content = content; this.creatorId = creatorId; this.date = date;
        this.createdAt = createdAt;
    }
    public Long getId() { return id; }
    public String getContent() { return content; }
    public Long getCreatorId() { return creatorId; }
    public LocalDate getDate() { return date; }
    public Instant getCreatedAt() { return createdAt; }
    public boolean isDisabled() { return disabled; }
    public void rewrite(String content) { this.content = content; }
}
