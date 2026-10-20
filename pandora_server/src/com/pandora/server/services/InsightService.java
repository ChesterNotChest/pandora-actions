package com.pandora.server.services;

import com.pandora.server.ports.UserFactsPort;
import com.pandora.server.repositories.AIReportRepository;
import com.pandora.server.repositories.UserRepository;
import com.pandora.server.requests.AIReportDtos;
import com.pandora.server.requests.AIReportDtos.GenerationAttempt;
import com.pandora.server.requests.AIReportDtos.ReportStatus;
import com.pandora.server.requests.JournalView;
import com.pandora.server.requests.ReportContent;
import com.pandora.server.requests.ReportView;
import com.pandora.server.schema.AIReport;
import com.pandora.server.schema.PermissionOperation;
import com.pandora.server.schema.PermissionResource;
import com.pandora.server.schema.User;
import com.pandora.server.services.PermissionEvaluator.UserFact;
import com.pandora.server.services.ReportAttemptLog.Ticket;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.dao.DataAccessException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.TransactionException;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.time.LocalDate;
import java.util.Optional;

/**
 * 报告生成与读取。输入是<b>已保存的日志原文</b>与用户个人上下文，
 * 输出是固定键的 JSON，落库前逐条校验。
 *
 * <h2>触发</h2>
 *
 * <p>由 {@link AsyncReportGenerationService} 在原文独立事务提交后投递为后台
 * 任务 —— 原文没提交就不会投递；报告失败也不回滚原文，两者的事务边界是
 * 分开的。HTTP 请求线程只负责投递，不等待本类的模型调用。
 *
 * <h2>首次生成与修订</h2>
 *
 * <p>该持有者该日期还没有报告内容时，要求模型一次返回完整三字段 JSON；
 * 已有报告内容时，只开放一个 {@code revise_report} 工具，模型只提交要改的
 * 字段，服务端合并后按同一套三字段判据全量校验，再整份写入。没有自主多工具
 * 循环，也没有把修订参数当差异补丁直接落库。
 *
 * <h2>过时结果不覆盖新原文</h2>
 *
 * <p>同一天日志被改写多次时，先发出的那次分析可能后回来。规格要求
 * <b>提交报告前核验输入仍是当前已保存的原文</b>，因此核验与写入被压成
 * 一条 SQL（{@link AIReportRepository#writeIfSourceCurrent}）：日志行内容
 * 变了，影响行数就是 0，本次结果不落库、报 {@code STATE_CONFLICT}。
 *
 * <p>这样「较早分析晚到」与「并发分析」用同一套判据解决，不依赖进程内锁 ——
 * 锁只在单实例内成立，且无法跨实例。
 *
 * <p>报告表里同时留下 {@code source_digest}：它回答「这份报告由哪一版原文
 * 生成」，也让「同一个人的同一天」在库里始终只有一份。
 *
 * <h2>没人改写原文</h2>
 *
 * <p>核验只读日志表，生成过程对日志原文<b>不改、不回写、不删除</b>。
 */
@Service
public class InsightService {

    private static final Logger log = LoggerFactory.getLogger(InsightService.class);

    private static final String SYSTEM_PROMPT = """
            你是公司内部工作系统里的分析助手。你只依据用户提供的日志原文与个人基础信息，
            给出个人画像、近期工作建议与职业规划建议。不要臆造材料里没有的经历、成绩或头衔。

            """ + AiSchemas.OUTPUT_CONTRACT;

    private static final String REVISION_SYSTEM_PROMPT = """
            你是公司内部工作系统里的分析助手。本次报告已经存在，只需在原文变化后修订
            需要调整的字段。你只能调用一次 revise_report 工具，不能输出普通报告文本，
            也不能调用其它工具。不要臆造材料里没有的经历、成绩或头衔。

            """ + AiSchemas.REVISION_CONTRACT;

    private final AIReportRepository reportRepository;
    private final UserRepository userRepository;
    private final UserFactsPort userFacts;
    private final PermissionService permissions;
    private final ExternalModelClient modelClient;
    private final ReportAttemptLog attemptLog;
    private final BusinessDate businessDate;
    private final CurrentJournalReader currentJournals;

    public InsightService(AIReportRepository reportRepository,
                          UserRepository userRepository,
                          UserFactsPort userFacts,
                          PermissionService permissions,
                          ExternalModelClient modelClient,
                          ReportAttemptLog attemptLog,
                          BusinessDate businessDate,
                          CurrentJournalReader currentJournals) {
        this.reportRepository = reportRepository;
        this.userRepository = userRepository;
        this.userFacts = userFacts;
        this.permissions = permissions;
        this.modelClient = modelClient;
        this.attemptLog = attemptLog;
        this.businessDate = businessDate;
        this.currentJournals = currentJournals;
    }

    /**
     * 测试/直接调用包装：登记新 ticket 后生成。
     *
     * <p>生产投递必须使用 {@link #generate(JournalView, Ticket)}，由投递入口
     * 分配 ticket，后台开始不得再次 begin。
     *
     * @param committedJournal 已提交的日志原文
     * @return 本次生成的结果；无原文时不生成，返回「缺席」
     */
    @Transactional
    public ReportView generate(JournalView committedJournal) {
        Ticket ticket = attemptLog.begin(committedJournal.creatorId(), committedJournal.date());
        return generate(committedJournal, ticket);
    }

    /**
     * 用投递 ticket 生成；所有 attempt 更新都只对仍为最新的 ticket 生效。
     *
     * @param committedJournal 已提交的日志原文
     * @param ticket           本次投递的进程内身份
     * @return 本次生成的结果；无原文时不生成，返回「缺席」
     */
    @Transactional
    public ReportView generate(JournalView committedJournal, Ticket ticket) {
        long holderId = committedJournal.creatorId();
        LocalDate reportDate = committedJournal.date();
        String journalContent = committedJournal.content();

        if (journalContent == null || journalContent.isBlank()) {
            // 没有原文就不调用模型：不让它凭空写一份画像出来。
            attemptLog.record(ticket, GenerationAttempt.noContent());
            log.info("报告未生成：用户 {} 在 {} 没有已保存的原文", holderId, reportDate);
            return new ReportView(false, null, holderId, reportDate, null, null);
        }

        String digest = digest(journalContent);
        try {
            ReportContent content = analyze(holderId, reportDate, journalContent, digest,
                    committedJournal.id(), journalContent);
            AIReport stored = reportRepository.findByHolderIdAndReportDate(holderId, reportDate)
                    .orElse(null);
            // 成功要等事务提交之后才记账：写库成功不等于报告真的落了库，
            // 提交阶段失败时把它记成成功，读取就会把「没生成」说成「已生成」。
            recordAfterCommit(ticket);
            return new ReportView(true,
                    stored == null ? null : stored.getId(),
                    holderId,
                    reportDate,
                    content,
                    null);
        } catch (BusinessException ex) {
            // 模型不可用、输出不合格或结果过时：存储里不留部分结果。
            attemptLog.record(ticket, GenerationAttempt.failed(ex.getMessage()));
            throw ex;
        } catch (DataAccessException | TransactionException ex) {
            // 写入或事务本身失败：同样要留下「失败」的一次尝试，
            // 否则读取会把上一次的成功当成这一次的结果。
            log.error("报告写入失败：用户 {} 在 {}", holderId, reportDate, ex);
            attemptLog.record(ticket, GenerationAttempt.failed("报告写入失败"));
            throw ApiErrors.internalError("报告写入失败");
        } catch (RuntimeException ex) {
            // 未预期的运行期失败也要收口，避免最新状态停在 IN_PROGRESS 而永远不可重试。
            log.error("报告生成失败：用户 {} 在 {}", holderId, reportDate, ex);
            attemptLog.record(ticket, GenerationAttempt.failed("报告生成失败"));
            throw ApiErrors.internalError("报告生成失败");
        }
    }

    /**
     * 成功记账：当前有事务就挂到事务完成之后，没有就立即记。
     *
     * <p>只有当前仍为该 ticket 时才会写入；被更新 ticket 取代的旧任务
     * 不能覆盖新任务的进行中/成功/失败状态。
     *
     * @param ticket 本次投递的进程内身份
     */
    private void recordAfterCommit(Ticket ticket) {
        if (!TransactionSynchronizationManager.isSynchronizationActive()) {
            attemptLog.record(ticket, GenerationAttempt.succeeded());
            return;
        }
        TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
            @Override
            public void afterCompletion(int status) {
                if (status == TransactionSynchronization.STATUS_COMMITTED) {
                    attemptLog.record(ticket, GenerationAttempt.succeeded());
                } else {
                    attemptLog.record(ticket, GenerationAttempt.failed("报告写入事务未提交"));
                }
            }
        });
    }

    private ReportContent analyze(long holderId, LocalDate reportDate, String journalContent,
                                  String digest, long journalId, String currentContent) {
        User holder = userRepository.findById(holderId)
                .orElseThrow(() -> ApiErrors.notFound("被分析用户不存在"));

        AIReport existing = reportRepository.findByHolderIdAndReportDate(holderId, reportDate)
                .orElse(null);
        ReportContent existingContent = existing == null ? null : AiSchemas.fromJson(existing.getReportContent());

        ReportContent content;
        if (existingContent == null) {
            // 首次生成：一次请求返回完整三字段 JSON，不开放工具。
            String raw = modelClient.complete(SYSTEM_PROMPT,
                    buildUserPrompt(holder, reportDate, journalContent));
            content = AiSchemas.parseAndValidate(raw);
        } else {
            // 已有内容：只开放一个修订工具；模型只提交要改的字段，服务端合并后全校验。
            String arguments = modelClient.revise(REVISION_SYSTEM_PROMPT,
                    buildRevisionUserPrompt(holder, reportDate, journalContent, existingContent));
            content = AiSchemas.mergeRevision(existingContent, arguments);
        }

        int affected = reportRepository.writeIfSourceCurrent(
                holderId, reportDate, AiSchemas.toJson(content), digest, journalId, currentContent);
        if (affected == 0) {
            String reason = "过时的生成结果，未覆盖当前报告";
            log.info("报告未写入：用户 {} 在 {} 的原文已被更新的一版取代", holderId, reportDate);
            throw ApiErrors.stateConflict(reason);
        }
        return content;
    }

    /**
     * 读取报告。
     *
     * <p>三种情形分得很开：<b>缺席</b>是成功的读取结果（不是 404），
     * <b>拦截</b>是 {@code FORBIDDEN}，<b>生成失败</b>随最近一次尝试一并给出。
     * 旧报告不会被标成本次生成的结果 —— 它带着自己的报告日期返回。
     * {@code canRetry} 只对「本人 + 今天 + 最近一次真实失败 + 当前仍有原文」
     * 为真，客户端不能提交或改写该值。
     *
     * @param actor    操作者
     * @param holderId 被分析用户；为空时取操作者本人
     * @param date     报告日期；为空时取业务时区（默认 +08:00）业务当天
     * @return 读取结果
     */
    // 回收尝试需要独立写事务；读取不持有外层连接，避免小连接池并发饥饿。
    public AIReportDtos.ReportReadResult read(UserFact actor, Long holderId, LocalDate date) {
        long targetId = holderId == null ? actor.id() : holderId;
        LocalDate today = businessDate.today();
        LocalDate reportDate = date == null ? today : date;

        // airp 的查看准则由权限矩阵给出：管理员完全放行，创始人放行自己或下级，
        // 其余只放行自己 —— 老总看下级也拦，这一格在矩阵里就是「自己」。
        UserFact holder = userFacts.find(targetId)
                .orElseThrow(() -> ApiErrors.notFound("目标用户不存在"));
        permissions.require(actor, PermissionOperation.view, PermissionResource.airp,
                PermissionEvaluator.ResourceFacts.ownedBy(holder));

        Optional<GenerationAttempt> lastAttempt = attemptLog.last(targetId, reportDate);
        Optional<AIReport> found = reportRepository.findByHolderIdAndReportDate(targetId, reportDate);
        ReportContent content = found.map(report -> AiSchemas.fromJson(report.getReportContent())).orElse(null);
        // 重试资格只由服务端派生：本人 + 业务时区（默认 +08:00）今天 + 最近一次真实失败 + 当前仍有已保存原文。
        boolean canRetry = targetId == actor.id()
                && reportDate.equals(today)
                && lastAttempt.filter(attempt -> AIReportDtos.GenerationOutcome.FAILED.value()
                        .equals(attempt.outcome())).isPresent()
                && currentJournals.current(targetId, reportDate).isPresent();
        return new AIReportDtos.ReportReadResult(
                targetId,
                found.map(AIReport::getReportDate).orElse(reportDate),
                (found.isPresent() ? ReportStatus.AVAILABLE : ReportStatus.ABSENT).value(),
                content,
                found.map(AIReport::getUpdatedAt).orElse(null),
                lastAttempt.orElse(null),
                canRetry);
    }

    /**
     * 原文内容摘要。
     *
     * <p>用内容摘要而不是版本号：日志表没有版本列，而「这份报告由哪一版
     * 原文生成」这个问题，内容摘要同样回答得了，且比较不依赖时钟。
     *
     * @param content 日志原文
     */
    private static String digest(String content) {
        try {
            MessageDigest sha256 = MessageDigest.getInstance("SHA-256");
            byte[] hashed = sha256.digest(content.getBytes(StandardCharsets.UTF_8));
            StringBuilder hex = new StringBuilder(hashed.length * 2);
            for (byte b : hashed) {
                hex.append(Character.forDigit((b >> 4) & 0xF, 16)).append(Character.forDigit(b & 0xF, 16));
            }
            return hex.toString();
        } catch (NoSuchAlgorithmException ex) {
            throw ApiErrors.internalError("原文摘要计算失败");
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

    private static String buildRevisionUserPrompt(User holder, LocalDate reportDate,
                                                  String journalContent, ReportContent existingContent) {
        String age = holder.getAge() == null ? "未填写" : holder.getAge() + " 岁";
        String position = holder.getPosition() == null ? "未填写" : holder.getPosition().label();
        String mbti = holder.getMbti() == null || holder.getMbti().isBlank() ? "未填写" : holder.getMbti();

        return """
                【被分析人】姓名：%s；年龄：%s；职位：%s；MBTI：%s
                【报告日期】%s
                【已有报告】以下是当前已保存的报告内容，未提交的字段将保留：
                %s
                【最新已保存的日志原文】
                %s
                【要求】只调用一次 revise_report 工具，提交需要修改的字段；不要提交未变化的字段。
                提交的字段值必须是完整的新文本，不是差异补丁；建议贴着他写的事情，不要写成通用鸡汤。
                """.formatted(holder.getRealName(), age, position, mbti, reportDate,
                AiSchemas.toJson(existingContent), journalContent);
    }
}
