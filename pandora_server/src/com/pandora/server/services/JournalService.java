package com.pandora.server.services;

import com.pandora.server.ports.JournalReportPort;
import com.pandora.server.requests.*;
import com.pandora.server.requests.JournalSaveResult.GenerationResult;
import com.pandora.server.services.PermissionEvaluator.UserFact;
import org.springframework.stereotype.Service;
import java.time.LocalDate;

/** 门面不包事务；调用报告接口之前，原文独立事务已提交。 */
@Service
public class JournalService {
    private final JournalWriter writer;
    private final JournalReportPort reports;
    public JournalService(JournalWriter writer, JournalReportPort reports) {
        this.writer=writer; this.reports=reports;
    }
    public JournalSaveResult save(UserFact actor, long creatorId, LocalDate date, String content) {
        return generate(writer.save(actor,creatorId,date,content));
    }
    public JournalSaveResult rewrite(UserFact actor, long id, String content) {
        return generate(writer.rewrite(actor,id,content));
    }
    private JournalSaveResult generate(JournalView saved) {
        try {
            ReportView report=reports.generate(saved);
            if (report == null) throw new BusinessException("INTERNAL_ERROR",500,"报告接口未返回结果");
            return new JournalSaveResult(true,saved,new GenerationResult(true,200,"SUCCESS",report));
        } catch(Exception failure) {
            BusinessException error=failure instanceof BusinessException business ? business
                    : new BusinessException("INTERNAL_ERROR",500,"报告生成失败");
            return new JournalSaveResult(true,saved,new GenerationResult(false,error.status(),error.code(),null));
        }
    }
}
