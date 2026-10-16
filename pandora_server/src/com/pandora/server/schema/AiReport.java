package com.pandora.server.schema;

import jakarta.persistence.*;
import java.time.LocalDate;

@Entity @Table(name="ai_report")
public class AiReport {
    @Id @GeneratedValue(strategy=GenerationType.IDENTITY) private Long id;
    @Column(nullable=false,columnDefinition="longtext") private String content;
    @Column(name="holder_id",nullable=false,updatable=false) private Long holderId;
    @Column(name="business_date",nullable=false,updatable=false) private LocalDate date;
    @Column(nullable=false) private boolean disabled;
    protected AiReport() { }
    public AiReport(long holderId, LocalDate date, String content) {
        this.holderId=holderId; this.date=date; this.content=content;
    }
    public Long getId() { return id; }
    public Long getHolderId() { return holderId; }
    public LocalDate getDate() { return date; }
    public String getContent() { return content; }
    public void replace(String content) { this.content=content; }
}
