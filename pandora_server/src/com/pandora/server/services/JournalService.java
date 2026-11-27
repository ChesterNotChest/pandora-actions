package com.pandora.server.services;

import com.pandora.server.ports.JournalReportPort;
import com.pandora.server.requests.*;
import com.pandora.server.requests.JournalSaveResult.GenerationResult;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Service;

import java.time.LocalDate;
import java.util.List;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;

/** 原文独立事务提交后只投递报告后台任务；HTTP 不等待模型。 */
@Service
public class JournalService {

    private static final Logger log = LoggerFactory.getLogger(JournalService.class);

    private final JournalWriter writer;
    private final JournalReportPort reports;

    public JournalService(JournalWriter writer, JournalReportPort reports) {
        this.writer = writer;
        this.reports = reports;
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
