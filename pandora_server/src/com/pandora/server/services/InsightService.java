package com.pandora.server.services;

import com.pandora.server.repositories.AIReportRepository;
import com.pandora.server.repositories.UserRepository;
import com.pandora.server.requests.AIReportDtos;
import com.pandora.server.requests.AIReportDtos.GenerationAttempt;
import com.pandora.server.requests.AIReportDtos.ReportStatus;
import com.pandora.server.requests.ReportContent;
import com.pandora.server.schema.AIReport;
import com.pandora.server.schema.AccessTarget;
import com.pandora.server.schema.PermissionEntity.Operation;
import com.pandora.server.schema.PermissionEntity.Resource;
import com.pandora.server.schema.User;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.context.event.EventListener;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.event.TransactionPhase;
import org.springframework.transaction.event.TransactionalEventListener;
import org.springframework.stereotype.Service;

import java.time.LocalDate;
import java.util.Optional;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.ConcurrentMap;

/**
 * 报告生成与读取。输入是<b>已保存的日志原文</b>与用户个人上下文，
 * 输出是固定键的 JSON，落库前逐条校验。
 *
 * <h2>触发</h2>
 *
 * <p>由日志原文保存成功后发布的 {@link JournalContentSavedEvent} 触发，
 * 监听在 {@code AFTER_COMMIT}：原文没提交就不触发；报告生成失败也不回滚
 * 原文 —— 两者的事务边界是分开的，这是规格明写的。
 *
 * <h2>只用当前已保存的原文</h2>
 *
 * <p>同一天日志被改写多次时，先发出的那次分析可能后回来。报告表里存着每
 * 一份报告对应的原文版本（{@code source_version}），版本比库里旧的结果直接
 * 判为过时、不写库、报 {@code STATE_CONFLICT} —— 于是「过时」与「成功更新」
 * 是两件可分辨的事。
 *
 * <p>这里<b>不去回读日志表</b>：规格把报告模块的输入限定为「合同提供的已保存
 * 输入」。回读日志表会让两模块在事务上重新缠在一起，恰恰是它想避免的。
 *
 * <h2>没人改写原文</h2>
 *
 * <p>生成过程对日志原文<b>只读</b>，不改、不回写、不删除。
 *
 * <h2>并发</h2>
 *
 * <p>同一个人同一天的生成在进程内串行（单容器部署）；跨实例时由报告表的
 * 唯一键兜底，最多一份。
 */
@Service
public class InsightService {

    private static final Logger log = LoggerFactory.getLogger(InsightService.class);

    private static final String SYSTEM_PROMPT = """
            你是公司内部工作系统里的分析助手。你只依据用户提供的日志原文与个人基础信息，
            给出个人画像、近期工作建议与职业规划建议。不要臆造材料里没有的经历、成绩或头衔。

            """ + AiSchemas.OUTPUT_CONTRACT;

    private final AIReportRepository reportRepository;
    private final UserRepository userRepository;
    private final PermissionService permissionService;
    private final ExternalModelClient modelClient;
    private final ReportAttemptLog attemptLog;

    /** 进程内的「人 + 日」串行锁，避免同一份报告被两次并发生成。 */
    private final ConcurrentMap<String, Object> generateLocks = new ConcurrentHashMap<>();

    public InsightService(AIReportRepository reportRepository,
                          UserRepository userRepository,
                          PermissionService permissionService,
                          ExternalModelClient modelClient,
                          ReportAttemptLog attemptLog) {
        this.reportRepository = reportRepository;
        this.userRepository = userRepository;
        this.permissionService = permissionService;
        this.modelClient = modelClient;
        this.attemptLog = attemptLog;
    }

    /**
     * 日志原文保存成功后触发报告生成。
     *
     * <p>只监听已提交的事务：原文没落库就不触发。报告失败时异常照常抛出，
     * <b>它不会回滚已经提交的原文</b> —— 这正是分开两个事务的目的。
     *
     * @param event 日志模块发布的事件
     */
    @TransactionalEventListener(phase = TransactionPhase.AFTER_COMMIT)
    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public void onJournalSaved(JournalContentSavedEvent event) {
        generate(event.holderId(), event.reportDate(), event.journalContent(), event.sourceVersion());
    }

    /**
     * 生成或更新某人在某日的报告。
     *
     * @param holderId       被分析用户
     * @param reportDate     报告日期
     * @param journalContent 已保存的日志原文
     * @param sourceVersion  该原文的版本
     * @throws ApiException {@code AI_UPSTREAM_FAILED}（模型不可用或输出不合格）、
     *                      {@code STATE_CONFLICT}（过时结果）、{@code NOT_FOUND}（用户不存在）
     */
    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public void generate(Long holderId, LocalDate reportDate, String journalContent, long sourceVersion) {
        if (holderId == null || reportDate == null) {
            throw ApiException.validation("holderId", "被分析用户与报告日期不能为空");
        }
        Object lock = generateLocks.computeIfAbsent(key(holderId, reportDate), ignored -> new Object());
        synchronized (lock) {
            try {
                doGenerate(holderId, reportDate, journalContent, sourceVersion);
            } finally {
                generateLocks.remove(key(holderId, reportDate), lock);
            }
        }
    }

    private void doGenerate(Long holderId, LocalDate reportDate, String journalContent, long sourceVersion) {
        User holder = userRepository.findById(holderId)
                .orElseThrow(() -> ApiException.notFound("被分析用户不存在"));

        if (journalContent == null || journalContent.isBlank()) {
            // 没有原文就不调用模型：不让它凭空写一份画像出来。
            attemptLog.record(holderId, reportDate, GenerationAttempt.noContent());
            log.info("报告未生成：用户 {} 在 {} 没有已保存的原文", holderId, reportDate);
            return;
        }

        Optional<AIReport> existing = reportRepository.findByHolderIdAndReportDate(holderId, reportDate);
        if (existing.isPresent() && isStale(existing.get(), sourceVersion)) {
            String reason = "过时的生成结果，未覆盖当前报告";
            attemptLog.record(holderId, reportDate, GenerationAttempt.failed(reason));
            // 不调用模型：这一版原文已经被更新的一版取代，生成出来也只会被丢掉。
            throw ApiException.stateConflict(reason);
        }

        String raw;
        try {
            raw = modelClient.complete(SYSTEM_PROMPT, buildUserPrompt(holder, reportDate, journalContent));
            ReportContent content = AiSchemas.parseAndValidate(raw);
            writeReport(existing, holderId, reportDate, AiSchemas.toJson(content), sourceVersion);
            attemptLog.record(holderId, reportDate, GenerationAttempt.succeeded());
        } catch (ApiException ex) {
            // 模型不可用或输出不合格：本次生成失败，存储里不留部分结果。
            attemptLog.record(holderId, reportDate, GenerationAttempt.failed(ex.getMessage()));
            throw ex;
        }
    }

    /**
     * 读取报告。
     *
     * <p>三种情形分得很开：<b>缺席</b>是成功的读取结果（不是 404），
     * <b>拦截</b>是 {@code FORBIDDEN}，<b>生成失败</b>随最近一次尝试一并给出。
     * 旧报告不会被标成本次生成的结果 —— 它带着自己的报告日期返回。
     *
     * @param actor    操作者
     * @param holderId 被分析用户；为空时取操作者本人
     * @param date     报告日期；为空时取服务端当天
     * @return 读取结果
     */
    @Transactional(readOnly = true)
    public AIReportDtos.ReportReadResult read(User actor, Long holderId, LocalDate date) {
        Long targetId = holderId == null ? actor.getId() : holderId;
        LocalDate reportDate = date == null ? LocalDate.now() : date;

        User holder = userRepository.findById(targetId)
                .orElseThrow(() -> ApiException.notFound("目标用户不存在"));

        // airp 的查看准则：管理员完全放行，创始人放行自己或下级，其余只放行自己。
        permissionService.require(actor, Resource.AIRP, Operation.VIEW,
                AccessTarget.ownedBy(holder.getId(), holder.getPosition()),
                "没有查看该用户分析报告的权限");

        Optional<AIReport> found = reportRepository.findByHolderIdAndReportDate(targetId, reportDate);
        ReportContent content = found.map(report -> AiSchemas.fromJson(report.getReportContent())).orElse(null);
        return new AIReportDtos.ReportReadResult(
                targetId,
                found.map(AIReport::getReportDate).orElse(reportDate),
                (found.isPresent() ? ReportStatus.AVAILABLE : ReportStatus.ABSENT).value(),
                content,
                found.map(AIReport::getUpdatedAt).orElse(null),
                attemptLog.last(targetId, reportDate).orElse(null));
    }

    /**
     * 库里那一份对应的原文版本是否比本次输入更新。
     *
     * <p>版本号缺失（历史数据）时连比较的依据都没有，只能按「不挡」处理 ——
     * 挡错会把一份合格的新报告丢掉。
     */
    private static boolean isStale(AIReport existing, long sourceVersion) {
        String stored = existing.getSourceVersion();
        if (stored == null || stored.isBlank()) {
            return false;
        }
        try {
            return Long.parseLong(stored) > sourceVersion;
        } catch (NumberFormatException ex) {
            return false;
        }
    }

    private void writeReport(Optional<AIReport> existing, Long holderId, LocalDate reportDate,
                             String json, long sourceVersion) {
        String version = Long.toString(sourceVersion);
        if (existing.isPresent()) {
            // 更新保留 report_id、持有者与日期，只换内容。
            AIReport report = existing.get();
            report.replaceContent(json, version);
            reportRepository.save(report);
        } else {
            reportRepository.save(new AIReport(holderId, reportDate, json, version));
        }
    }

    private static String buildUserPrompt(User holder, LocalDate reportDate, String journalContent) {
        String age = holder.getAge() == null ? "未填写" : holder.getAge() + " 岁";
        String position = holder.getPosition() == null ? "未填写" : holder.getPosition().label();
        String mbti = holder.getMbti() == null || holder.getMbti().isBlank() ? "未填写" : holder.getMbti();

        return """
                【被分析人】姓名：%s；年龄：%s；职位：%s；MBTI：%s
                【报告日期】%s
                【已保存的日志原文】
                %s
                【要求】依据以上原文与他本人的基础信息，给出个人画像、近期工作建议与职业规划建议。
                建议要贴着他写的事情，不要写成通用鸡汤。
                """.formatted(holder.getRealName(), age, position, mbti, reportDate, journalContent);
    }

    private static String key(Long holderId, LocalDate date) {
        return holderId + "@" + date;
    }
}
