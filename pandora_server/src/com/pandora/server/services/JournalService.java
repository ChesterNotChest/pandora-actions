package com.pandora.server.services;
import com.pandora.server.services.JournalModule.JournalReader;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;


import com.pandora.server.services.AIReportModule.JournalReportPort;
import com.pandora.server.requests.*;
import com.pandora.server.requests.JournalSaveResult.GenerationResult;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDate;
import java.util.List;

/** 原文独立事务提交后只投递报告后台任务；HTTP 不等待模型。 */
@Service
public class JournalService {

    private static final Logger log = LoggerFactory.getLogger(JournalService.class);

    private final JournalWriteService writer;
    private final JournalReportPort reports;
    private final JournalReader reader;

    public JournalService(JournalWriteService writer, JournalReader reader, JournalReportPort reports) {
        this.writer = writer;
        this.reports = reports;
        this.reader = reader;
    }

    @Transactional(readOnly = true)
    public JournalView get(UserFact actor, long id) {
        return reader.get(actor, id);
    }

    @Transactional(readOnly = true)
    public PageResult<JournalView> page(UserFact actor, long creatorId, LocalDate start, LocalDate end, int page, int size) {
        return reader.page(actor, creatorId, start, end, page, size);
    }

    @Transactional(readOnly = true)
    public PageResult<JournalView> recent(UserFact actor, long creatorId, int page, int size) {
        return reader.recent(actor, creatorId, page, size);
    }

    @Transactional(readOnly = true)
    public List<JournalDayCount> greenWall(UserFact actor, LocalDate start, LocalDate end) {
        return reader.greenWall(actor, start, end);
    }

    @Transactional(readOnly = true)
    public PageResult<JournalScopeView> subordinates(UserFact actor, LocalDate start, LocalDate end, int page, int size) {
        return reader.subordinates(actor, start, end, page, size);
    }

    @Transactional(readOnly = true)
    public PageResult<JournalScopeView> subordinates(UserFact actor, LocalDate start, LocalDate end, String creatorKeyword, int page, int size) {
        return reader.subordinates(actor, start, end, creatorKeyword, page, size);
    }

    public JournalSaveResult save(UserFact actor, long creatorId, LocalDate date, String content) {
        return submit(writer.save(actor, creatorId, date, content));
    }

    public JournalSaveResult save(UserFact actor, long creatorId, LocalDate date, String content,
                                  List<Long> initialTagIds) {
        // 初始标签随创建一起提交；只有 writer 成功返回后才投递报告。
        return submit(writer.save(actor, creatorId, date, content, initialTagIds));
    }

    public JournalSaveResult rewrite(UserFact actor, long id, String content) {
        return submit(writer.rewrite(actor, id, content));
    }

    private JournalSaveResult submit(JournalView saved) {
        GenerationResult generation;
        try {
            generation = reports.submit(saved);
        } catch (RuntimeException ex) {
            log.error("报告生成任务投递失败：日志 {} 已保存", saved.id(), ex);
            generation = new GenerationResult(false, GenerationResult.FAILED, "INTERNAL_ERROR", null);
        }
        if (generation == null) {
            generation = new GenerationResult(false, GenerationResult.FAILED, "INTERNAL_ERROR", null);
        }
        return new JournalSaveResult(true, saved, generation);
    }
}
