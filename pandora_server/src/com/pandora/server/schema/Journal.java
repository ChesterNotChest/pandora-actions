package com.pandora.server.schema;

import jakarta.persistence.*;
import java.time.LocalDate;

@Entity
@Table(name = "journal")
public class Journal {
    @Id @GeneratedValue(strategy = GenerationType.IDENTITY) private Long id;
    @Column(nullable = false, columnDefinition = "longtext") private String content;
    @Column(name = "creator_id", nullable = false, updatable = false) private Long creatorId;
    @Column(name = "business_date", nullable = false, updatable = false) private LocalDate date;
    @Column(nullable = false) private boolean disabled;
    protected Journal() { }
    public Journal(String content, long creatorId, LocalDate date) {
        this.content = content; this.creatorId = creatorId; this.date = date;
    }
    public Long getId() { return id; }
    public String getContent() { return content; }
    public Long getCreatorId() { return creatorId; }
    public LocalDate getDate() { return date; }
    public boolean isDisabled() { return disabled; }
    public void rewrite(String content) { this.content = content; }
    public void restore(String content) { this.content = content; this.disabled = false; }
}
