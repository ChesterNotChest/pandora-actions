package com.pandora.server.services;

import com.pandora.server.requests.*;
import com.pandora.server.requests.JournalSaveResult.GenerationResult;
import com.pandora.server.schema.User;
import org.springframework.stereotype.Service;
import java.time.LocalDate;

/** 门面不包事务；原文提交、外部调用、报告提交分别完成。 */
@Service
public class JournalService {
    private final JournalWriter writer;
    private final ReportStore reports;
    private final AiReportClient model;
    private final ReportValidator validator;
    public JournalService(JournalWriter writer, ReportStore reports, AiReportClient model, ReportValidator validator) {
        this.writer=writer; this.reports=reports; this.model=model; this.validator=validator;
    }
    public JournalSaveResult save(User actor, long creatorId, LocalDate date, String content) {
        return generate(writer.save(actor,creatorId,date,content));
    }
    public JournalSaveResult rewrite(User actor, long id, String content) {
        return generate(writer.rewrite(actor,id,content));
    }
    private JournalSaveResult generate(JournalView saved) {
        ReportInput input=null;
        try {
            input=reports.input(saved);
            String output=model.generate(input); validator.validate(output);
            ReportView report=reports.complete(input,output);
            return new JournalSaveResult(true,saved,new GenerationResult(true,200,"SUCCESS",report));
        } catch(Exception failure) {
            BusinessException error=failure instanceof BusinessException business ? business
                    : new BusinessException("INTERNAL_ERROR",500,"报告保存失败");
            if(input!=null && error.status()!=409) {
                try { reports.failure(input,error.code()); }
                catch(BusinessException stale) { error=stale; }
                catch(Exception storage) { error=new BusinessException("INTERNAL_ERROR",500,"报告保存失败"); }
            }
            return new JournalSaveResult(true,saved,new GenerationResult(false,error.status(),error.code(),null));
        }
    }
}
