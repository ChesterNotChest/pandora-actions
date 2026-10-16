package com.pandora.server.schema;

import jakarta.persistence.*;
import java.time.LocalDate;

/** 技术执行状态，与报告内容分离，失败不能改写既有报告。 */
@Entity @Table(name="report_attempt")
public class ReportAttempt {
    @Id @GeneratedValue(strategy=GenerationType.IDENTITY) private Long id;
    @Column(name="holder_id",nullable=false,updatable=false) private Long holderId;
    @Column(name="business_date",nullable=false,updatable=false) private LocalDate date;
    @Column(nullable=false,length=32) private String code;
    protected ReportAttempt() { }
    public ReportAttempt(long holderId, LocalDate date, String code) {
        this.holderId=holderId; this.date=date; this.code=code;
    }
    public String getCode() { return code; }
    public void replace(String code) { this.code=code; }
}
