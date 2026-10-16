package com.pandora.server.services;

import com.pandora.server.repositories.*;
import com.pandora.server.requests.*;
import com.pandora.server.schema.*;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.*;
import java.time.LocalDate;
import java.util.*;

@Service
@Transactional(propagation=Propagation.REQUIRES_NEW)
public class ReportStore {
    private final UserRepository users;
    private final JournalRepository journals;
    private final AiReportRepository reports;
    private final ReportAttemptRepository attempts;
    private final PermissionService permissions;
    private final ReportValidator validator;
    public ReportStore(UserRepository users, JournalRepository journals, AiReportRepository reports,
                       ReportAttemptRepository attempts, PermissionService permissions, ReportValidator validator) {
        this.users=users; this.journals=journals; this.reports=reports; this.attempts=attempts;
        this.permissions=permissions; this.validator=validator;
    }
    public ReportInput input(JournalView saved) {
        User holder=users.lock(saved.creatorId()).orElseThrow(BusinessException::notFound);
        List<JournalView> originals=journals.reportInputs(holder.getId());
        if(!originals.contains(saved)) throw BusinessException.conflict();
        return new ReportInput(holder.getId(),saved.date(),holder.getAge(),holder.getRole(),holder.getMbti(),originals);
    }
    private void current(ReportInput input) {
        users.lock(input.holderId()).orElseThrow(BusinessException::notFound);
        if(!journals.reportInputs(input.holderId()).equals(input.journals())) throw BusinessException.conflict();
    }
    public ReportView complete(ReportInput input, String output) {
        current(input); validator.validate(output);
        AiReport report=reports.daily(input.holderId(),input.date()).orElse(null);
        if(report==null) report=reports.save(new AiReport(input.holderId(),input.date(),output));
        else report.replace(output);
        outcome(input,"SUCCESS");
        return view(report,"SUCCESS");
    }
    public void failure(ReportInput input, String code) { current(input); outcome(input,code); }
    private void outcome(ReportInput input, String code) {
        ReportAttempt attempt=attempts.daily(input.holderId(),input.date()).orElse(null);
        if(attempt==null) attempts.save(new ReportAttempt(input.holderId(),input.date(),code));
        else attempt.replace(code);
    }
    @Transactional(readOnly=true,propagation=Propagation.REQUIRES_NEW)
    public ReportView read(User actor, long holderId, LocalDate date) {
        if(date==null) throw BusinessException.invalid("date","报告日期不能为空");
        User holder=users.find(holderId).orElseThrow(BusinessException::notFound);
        permissions.require(new PermissionEvaluator.UserFact(actor.getId(),actor.getRole()),PermissionOperation.view,
                PermissionResource.airp,PermissionEvaluator.ResourceFacts.ownedBy(
                        new PermissionEvaluator.UserFact(holderId,holder.getRole())));
        String code=attempts.daily(holderId,date).map(ReportAttempt::getCode).orElse("NOT_GENERATED");
        return reports.daily(holderId,date).map(report->view(report,code))
                .orElseGet(()->new ReportView(false,null,holderId,date,null,code));
    }
    private ReportView view(AiReport report, String code) {
        return new ReportView(true,report.getId(),report.getHolderId(),report.getDate(),
                validator.validate(report.getContent()),code);
    }
}
