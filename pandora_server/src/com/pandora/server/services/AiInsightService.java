package com.pandora.server.services;

import com.pandora.server.repositories.AiReportRepository;
import com.pandora.server.repositories.JournalEntryRepository;
import com.pandora.server.repositories.JournalRepository;
import com.pandora.server.repositories.JournalTaskRepository;
import com.pandora.server.repositories.TaskRepository;
import com.pandora.server.repositories.TaskUserRepository;
import com.pandora.server.repositories.UserRepository;
import com.pandora.server.schema.AccessTarget;
import com.pandora.server.schema.AiDtos;
import com.pandora.server.schema.AiReport;
import com.pandora.server.schema.Journal;
import com.pandora.server.schema.JournalEntry;
import com.pandora.server.schema.JournalTask;
import com.pandora.server.schema.PermissionEntity.PermissionOp;
import com.pandora.server.schema.PermissionEntity.PermissionResource;
import com.pandora.server.schema.RecordStatus;
import com.pandora.server.schema.Task;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.schema.User;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;
import tools.jackson.databind.node.ObjectNode;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.function.Function;
import java.util.stream.Collectors;

/**
 * AI 链路 —— 日志拆解为日志条，再由日志条与个人资料生成分析报告。
 *
 * <p>规格规定的顺序<b>不可颠倒</b>：
 * <ol>
 *   <li>日志发生变动（新建或编辑）</li>
 *   <li>大模型返回 JSON：新建时是「插入」形态，编辑时是含增删改三种参数的
 *       「批量修改」形态</li>
 *   <li>依该 JSON 完成日志条的编辑</li>
 *   <li><b>日志条编辑完成后</b>，才进入分析流程</li>
 * </ol>
 * 故 {@link #decomposeAndAnalyze} 是一个串行方法，而不是两个可并发的任务。
 *
 * <p>全程<b>不降级、不旁路</b>：外部服务不可用即抛异常。本类里没有、也不会有
 * 规则匹配、模板拼装或本地兜底的分支 —— 那类代码一旦存在，就一定会在某次
 * 上游抖动时被触发，而用户看到的是一个「看起来能用、实际不是模型产出」的结果。
 */
@Service
public class AiInsightService {

    private static final Logger log = LoggerFactory.getLogger(AiInsightService.class);

    private final AiClient aiClient;
    private final JournalRepository journalRepository;
    private final JournalEntryRepository journalEntryRepository;
    private final JournalTaskRepository journalTaskRepository;
    private final AiReportRepository aiReportRepository;
    private final TaskRepository taskRepository;
    private final TaskUserRepository taskUserRepository;
    private final UserRepository userRepository;
    private final PermissionService permissionService;
    private final ObjectMapper objectMapper;

    public AiInsightService(AiClient aiClient,
                            JournalRepository journalRepository,
                            JournalEntryRepository journalEntryRepository,
                            JournalTaskRepository journalTaskRepository,
                            AiReportRepository aiReportRepository,
                            TaskRepository taskRepository,
                            TaskUserRepository taskUserRepository,
                            UserRepository userRepository,
                            PermissionService permissionService,
                            ObjectMapper objectMapper) {
        this.aiClient = aiClient;
        this.journalRepository = journalRepository;
        this.journalEntryRepository = journalEntryRepository;
        this.journalTaskRepository = journalTaskRepository;
        this.aiReportRepository = aiReportRepository;
        this.taskRepository = taskRepository;
        this.taskUserRepository = taskUserRepository;
        this.userRepository = userRepository;
        this.permissionService = permissionService;
        this.objectMapper = objectMapper;
    }

    // ── 链路入口 ──────────────────────────────────────────────────

    /**
     * 日志变动之后的完整链路：先拆解并落日志条，再分析。
     *
     * @param journal 已保存的日志
     * @param isNew   true 表示新建（模型给「插入」形态），false 表示编辑
     *                （模型给「批量修改」形态）
     */
    @Transactional
    public void decomposeAndAnalyze(User owner, Journal journal, boolean isNew) {
        editEntries(owner, journal, isNew);
        analyze(owner);
    }

    // ── 第一步：拆解并编辑日志条 ──────────────────────────────────

    private void editEntries(User owner, Journal journal, boolean isNew) {
        List<JournalEntry> existing = journalEntryRepository
                .findByJournalIdAndRecordStatus(journal.getId(), RecordStatus.ACTIVE);

        // 上下文：本条日志引用（@）出的任务、已挂在它下面的日志条所关联的任务，
        // 以及当前用户可见且未关闭的任务清单。
        // 用户不需要额外描述这些任务是什么 —— 日志里 @ 出来的东西就是上下文。
        List<Task> candidates = candidateTasks(owner, journal, existing);

        String system = isNew ? insertSystemPrompt() : modifySystemPrompt();
        String user = isNew
                ? insertUserPrompt(owner, journal, candidates)
                : modifyUserPrompt(owner, journal, candidates, existing);

        Set<Long> allowed = candidates.stream().map(Task::getId).collect(Collectors.toSet());
        Map<Long, JournalEntry> byId = existing.stream()
                .collect(Collectors.toMap(JournalEntry::getId, e -> e, (a, b) -> a));

        // 先「解析成计划」，再「执行计划」，两步之间隔着一次校验。
        // 这个分法不是为了好看：重试必须建立在「不合格的那一轮什么都没写」
        // 之上，否则第二轮的写入会叠在第一轮的残留上（同一个事务里，
        // 被捕获的异常不会回滚已经写下的东西）—— 详见 completeValidated。
        // 落库时刻仍取在模型返回之后，与改造前一致。
        if (isNew) {
            List<NewEntry> plan = completeValidated(system, user,
                    json -> parseInsert(json, allowed));
            applyInsert(journal, plan, LocalDateTime.now());
        } else {
            ModifyPlan plan = completeValidated(system, user,
                    json -> parseModify(json, allowed, byId));
            applyModify(journal, plan, LocalDateTime.now());
        }
    }

    /**
     * 拆解的候选任务 —— 上下文与「可挂靠范围」是同一份，故只有一个方法。
     *
     * <p>三处来源，取并集：
     * <ol>
     *   <li><b>本条日志引用（@）出的任务</b> —— 用户勾的那些。规格明文要求
     *       上下文含这一项，且它是<b>用户的动作</b>而非模型的结果，故只能读
     *       关联表；这正是它此前缺席的原因：引用当时根本没落库</li>
     *   <li>本条日志已挂着的日志条所关联的任务 —— 编辑时模型要能改到它们</li>
     *   <li>当前用户可见且未关闭的任务 —— 拆解只能落在真实存在的任务上</li>
     * </ol>
     *
     * <p>第 1 处不再按第 3 处那两个条件筛：用户已经明确指向了这些任务，
     * 其中一项已关闭或不是自己创建/经手的，不构成把它排除出上下文的理由。
     * 引用是用户点出来的，不是模型推出来的。
     */
    private List<Task> candidateTasks(User owner, Journal journal, List<JournalEntry> existing) {
        Set<Long> ids = new LinkedHashSet<>();

        // 本条日志引用（@）出的任务 —— 用户勾选的，与日志条无关
        journalTaskRepository.findByJournalIdAndRecordStatus(journal.getId(), RecordStatus.ACTIVE)
                .stream().map(JournalTask::getTaskId).forEach(ids::add);

        // 本条日志已挂着的任务
        existing.forEach(e -> ids.add(e.getTaskId()));

        // 当前用户可见且未关闭的任务 —— 拆解只能落在真实存在的任务上
        taskRepository.findByRecordStatusOrderByIdDesc(RecordStatus.ACTIVE).stream()
                .filter(t -> t.getStatus() == TaskStatus.IN_PROGRESS)
                .filter(t -> Objects.equals(t.getCreatorId(), owner.getId())
                        || relatedTo(t.getId(), owner.getId()))
                .forEach(t -> ids.add(t.getId()));

        Map<Long, Task> byId = new LinkedHashMap<>();
        taskRepository.findAll().stream()
                .filter(t -> ids.contains(t.getId()))
                .forEach(t -> byId.put(t.getId(), t));
        return new ArrayList<>(byId.values());
    }

    private boolean relatedTo(Long taskId, Long userId) {
        return taskUserRepository.findByTaskIdAndRecordStatus(taskId, RecordStatus.ACTIVE)
                .stream().anyMatch(tu -> Objects.equals(tu.getUserId(), userId));
    }

    /**
     * 「插入」形态：{@code {"entries":[{"taskId":n,"content":"..."}]}}。
     *
     * <p><b>纯函数</b>：只读入参，不碰数据库、不产生副作用。
     */
    private List<NewEntry> parseInsert(JsonNode result, Set<Long> allowed) {
        requireKeys(result, AiSchemas.INSERT_TOP_LEVEL_KEYS, "拆解（插入）");
        JsonNode entries = result.path(AiSchemas.KEY_ENTRIES);
        if (!entries.isArray()) {
            throw ApiException.upstreamFailed("拆解结果缺少 entries 数组");
        }

        List<NewEntry> plan = new ArrayList<>();
        for (JsonNode item : entries) {
            requireKeys(item, AiSchemas.INSERT_ENTRY_KEYS, "拆解（插入）的条目");
            Long taskId = longOrNull(item, AiSchemas.KEY_TASK_ID);
            if (taskId == null || !allowed.contains(taskId)) {
                throw ApiException.upstreamFailed(
                        "拆解结果关联了不在上下文里的任务: " + taskId
                                + " —— 日志条必须挂在真实且可见的任务下");
            }
            plan.add(new NewEntry(taskId, textOrEmpty(item, AiSchemas.KEY_CONTENT)));
        }
        return plan;
    }

    /**
     * 「批量修改」形态：{@code {"add":[],"update":[],"delete":[]}}。
     *
     * <p><b>纯函数</b>：只读入参，不碰数据库、不产生副作用。
     *
     * <p>它把整份响应<b>走完</b>才返回 —— 这正是关键：校验不合格时，
     * 上面一条写入都还没有发生，所以重试是安全的。
     */
    private ModifyPlan parseModify(JsonNode result, Set<Long> allowed,
                                   Map<Long, JournalEntry> byId) {
        requireKeys(result, AiSchemas.MODIFY_TOP_LEVEL_KEYS, "拆解（批量修改）");

        List<JournalEntry> delete = new ArrayList<>();
        JsonNode deleteNode = result.path(AiSchemas.KEY_DELETE);
        if (deleteNode.isArray()) {
            for (JsonNode item : deleteNode) {
                requireKeys(item, AiSchemas.MODIFY_DELETE_ENTRY_KEYS, "拆解（删除）的条目");
                Long entryId = longOrNull(item, AiSchemas.KEY_ENTRY_ID);
                JournalEntry entry = entryId == null ? null : byId.get(entryId);
                if (entry == null) {
                    throw ApiException.upstreamFailed("拆解结果要删除一条不存在的日志条: " + entryId);
                }
                delete.add(entry);
            }
        }

        List<EditEntry> update = new ArrayList<>();
        JsonNode updateNode = result.path(AiSchemas.KEY_UPDATE);
        if (updateNode.isArray()) {
            for (JsonNode item : updateNode) {
                requireKeys(item, AiSchemas.MODIFY_UPDATE_ENTRY_KEYS, "拆解（修改）的条目");
                Long entryId = longOrNull(item, AiSchemas.KEY_ENTRY_ID);
                JournalEntry entry = entryId == null ? null : byId.get(entryId);
                if (entry == null) {
                    throw ApiException.upstreamFailed("拆解结果要修改一条不存在的日志条: " + entryId);
                }
                Long taskId = longOrNull(item, AiSchemas.KEY_TASK_ID);
                if (taskId != null && !allowed.contains(taskId)) {
                    throw ApiException.upstreamFailed(
                            "拆解结果把日志条改挂到不在上下文里的任务: " + taskId);
                }
                // 没给 content 是「不改这一项」，与「给了一个空串」不是一回事
                String content = item.has(AiSchemas.KEY_CONTENT)
                        ? textOrEmpty(item, AiSchemas.KEY_CONTENT) : null;
                update.add(new EditEntry(entry, taskId, content));
            }
        }

        List<NewEntry> add = new ArrayList<>();
        JsonNode addNode = result.path(AiSchemas.KEY_ADD);
        if (addNode.isArray()) {
            for (JsonNode item : addNode) {
                requireKeys(item, AiSchemas.MODIFY_ADD_ENTRY_KEYS, "拆解（新增）的条目");
                Long taskId = longOrNull(item, AiSchemas.KEY_TASK_ID);
                if (taskId == null || !allowed.contains(taskId)) {
                    throw ApiException.upstreamFailed(
                            "拆解结果新增的日志条关联了不在上下文里的任务: " + taskId);
                }
                add.add(new NewEntry(taskId, textOrEmpty(item, AiSchemas.KEY_CONTENT)));
            }
        }

        return new ModifyPlan(delete, update, add);
    }

    /**
     * 执行「插入」计划。
     *
     * <p>走到这里说明整份响应已经过 {@link #parseInsert}，故此处不再重复校验
     * —— 校验只在解析处存在一份，避免两处判定各自漂移。
     */
    private void applyInsert(Journal journal, List<NewEntry> plan, LocalDateTime now) {
        for (NewEntry e : plan) {
            insertEntry(journal.getId(), e.taskId(), e.content(), now);
        }
    }

    /**
     * 执行「批量修改」计划。
     *
     * <p>走到这里说明整份响应已经过 {@link #parseModify}，故此处不再重复校验
     * —— 校验只在解析处存在一份，避免两处判定各自漂移。
     * 次序与解析前的实现一致：先删、再改、后增。
     */
    private void applyModify(Journal journal, ModifyPlan plan, LocalDateTime now) {
        for (JournalEntry entry : plan.delete()) {
            // 逻辑删除：置 DISABLED，记录仍在
            entry.setRecordStatus(RecordStatus.DISABLED);
            entry.setUpdatedAt(now);
            journalEntryRepository.save(entry);
        }
        for (EditEntry edit : plan.update()) {
            JournalEntry entry = edit.target();
            if (edit.taskId() != null) {
                entry.setTaskId(edit.taskId());
            }
            if (edit.content() != null) {
                entry.setContent(edit.content());
            }
            entry.setUpdatedAt(now);
            journalEntryRepository.save(entry);
        }
        for (NewEntry e : plan.add()) {
            insertEntry(journal.getId(), e.taskId(), e.content(), now);
        }
    }

    private void insertEntry(Long journalId, Long taskId, String content, LocalDateTime now) {
        JournalEntry entry = new JournalEntry();
        entry.setJournalId(journalId);
        // 任务关联不可为空 —— 校验在上游做完了，这里是落库前的最后一道
        entry.setTaskId(Objects.requireNonNull(taskId, "日志条必须关联任务"));
        entry.setContent(content);
        entry.setRecordStatus(RecordStatus.ACTIVE);
        entry.setCreatedAt(now);
        entry.setUpdatedAt(now);
        journalEntryRepository.save(entry);
    }

    /** 要新增的一条日志条 —— 已校验过 taskId 落在候选任务内。 */
    private record NewEntry(Long taskId, String content) {
    }

    /**
     * 要修改的一项已有日志条。
     *
     * <p>{@code taskId} / {@code content} 为 {@code null} 表示模型没给这一项，
     * 即<b>不改</b>它 —— 与「改成一个空串」是两回事。
     */
    private record EditEntry(JournalEntry target, Long taskId, String content) {
    }

    /** 「批量修改」解析出的计划。执行次序为 delete → update → add。 */
    private record ModifyPlan(List<JournalEntry> delete, List<EditEntry> update, List<NewEntry> add) {
    }

    // ── 请求 + 校验 + 反馈重试 ────────────────────────────────────

    /**
     * 向模型要一份 JSON，用 {@code parse} 校验并解析它；不合格则<b>再问一次</b>。
     *
     * <p><b>为什么是重试而不是放宽校验。</b>{@link #requireKeys} 那条注释说得很准：
     * 「模型的输出是概率性的，今天多一个键，明天就可能是另一个，下游无从依赖」。
     * 对概率性输出的正确应对是<b>重新采样</b> —— 放宽判据并不能让模型变得更可靠，
     * 只是让下游把不可靠当作常态。而重试之后判据一个字没动，「键取自固定集合」
     * 这条不变量原样成立。这条同时解释了为什么不能改成「一律放行」。
     *
     * <p><b>只重试一次。</b>再失败就抛出，且错误里同时带上两轮各自的原因 ——
     * 模型系统性跑偏与偶发抖动因此可以区分，前者不会被重试掩盖成后者。
     *
     * <p><b>重试之所以安全，靠的是 {@code parse} 无副作用</b>（见
     * {@link #parseInsert} / {@link #parseModify}）。这一点不能省：
     * 本方法在同一个事务里跑，被捕获的异常<b>不会</b>回滚已经写下的东西，
     * 若第一轮已经写过一半，第二轮的写入就会叠在残留上。
     * 「解析成计划 → 执行计划」这个分法就是为了让「不合格 ⇒ 零副作用」成立。
     *
     * <p>这不是降级、也不是旁路：最终结果仍然完全由模型产出，只是换了一轮。
     *
     * @throws ApiException 两轮都不合格时抛出，消息里含两轮的原因
     */
    private <T> T completeValidated(String system, String user, Function<JsonNode, T> parse) {
        JsonNode first = aiClient.completeJson(system, user);
        try {
            return parse.apply(first);
        } catch (ApiException firstFailure) {
            log.warn("模型返回未通过校验，按反馈重试一次。第一次的原因: {}", firstFailure.getMessage());

            List<AiClient.Turn> turns = List.of(
                    AiClient.Turn.user(user),
                    // 把上一轮的原样发回去，模型才知道自己写的是什么形状
                    AiClient.Turn.assistant(objectMapper.writeValueAsString(first)),
                    AiClient.Turn.user(retryPrompt(firstFailure.getMessage())));

            // 请求本身<b>在 try 之外</b>：第二轮要是压根没发成（上游不可达、超时、
            // 内容为空），原因与「模型返回不合格」是两回事，必须原样抛出。
            // 包进 try 会把一次网络超时粉饰成「两轮都不合格」，正是要避免的误导。
            JsonNode second = aiClient.completeJson(system, turns);
            try {
                return parse.apply(second);
            } catch (ApiException secondFailure) {
                log.error("模型返回两轮都不合格。第一次: {}；第二次: {}",
                        firstFailure.getMessage(), secondFailure.getMessage());
                throw ApiException.upstreamFailed(
                        "模型返回两轮都不合格，本次拆解未完成。第一次: " + firstFailure.getMessage()
                                + "。第二次: " + secondFailure.getMessage());
            }
        }
    }

    /** 重试时追加的那条用户消息。只重申约定与上一次的具体原因，不带别的引导。 */
    private String retryPrompt(String reason) {
        return """
                你上一次的返回未通过校验，原因如下：
                %s

                请重新输出一个完整的 JSON 对象，严格遵守上面给出的键集合与全部规则。
                只输出 JSON，不要输出任何解释文字、不要用 markdown 代码块。""".formatted(reason);
    }

    // ── 第二步：分析 ──────────────────────────────────────────────

    /**
     * 生成（或更新）当天的分析报告。
     *
     * <p>粒度是「用户 + 日期」：当天没有则新建，已有则编辑那一份，不产生第二份。
     */
    @Transactional
    public AiReport analyze(User owner) {
        LocalDate today = LocalDate.now();

        String system = reportSystemPrompt();
        String user = reportUserPrompt(owner, today);

        // 报告与拆解同属一次日志保存：它不合格同样会让整条保存失败，
        // 故走同一条「校验 + 反馈重试」的路。这里没有落库动作夹在校验之后，
        // 所以 parse 直接判完键集合就返回原 JSON。
        JsonNode result = completeValidated(system, user, json -> {
            requireKeys(json, AiSchemas.REPORT_KEYS, "分析报告");
            return json;
        });

        AiReport report = aiReportRepository
                .findByUserIdAndReportDate(owner.getId(), today)
                .orElseGet(() -> {
                    AiReport fresh = new AiReport();
                    fresh.setUserId(owner.getId());
                    fresh.setReportDate(today);
                    fresh.setRecordStatus(RecordStatus.ACTIVE);
                    fresh.setCreatedAt(LocalDateTime.now());
                    return fresh;
                });

        ObjectNode content = objectMapper.createObjectNode();
        content.put(AiSchemas.KEY_PORTRAIT, textOrEmpty(result, AiSchemas.KEY_PORTRAIT));
        content.put(AiSchemas.KEY_RECENT_ADVICE, textOrEmpty(result, AiSchemas.KEY_RECENT_ADVICE));
        content.put(AiSchemas.KEY_CAREER_ADVICE, textOrEmpty(result, AiSchemas.KEY_CAREER_ADVICE));

        report.setContent(objectMapper.writeValueAsString(content));
        report.setUpdatedAt(LocalDateTime.now());
        return aiReportRepository.save(report);
    }

    // ── 读 ────────────────────────────────────────────────────────

    /**
     * AI 分析页面的呈现：客观数据 + 报告。
     *
     * <p>客观数据由既有记录算出，不需要用户另行录入。报告可能为空 ——
     * 这时不编一份出来，只说明「还没有分析」。
     *
     * <p><b>可见范围走 {@code airp} 那一列，不在这里写「只能看自己的」。</b>
     * 矩阵里 AI 报告看一列管理是完全放行、创始是自己或下级、老总与队长与员工
     * 是自己 —— 故「一名用户查看另一名用户的分析结果」是有路径的，放行与否
     * 由矩阵给出。这正是 {@code ai-insight} 那条「SHALL NOT 默认只有本人可见」
     * 的落点：默认（不传 {@code userId}）看的是自己，但那不是一条规则，
     * 只是「目标用户缺省为本人」。
     *
     * @param userId 目标用户。为 {@code null} 或本人时即以当前用户为目标
     */
    @Transactional(readOnly = true)
    public AiDtos.InsightView insightOf(User actor, Long userId) {
        User target = ownerOf(actor, userId);
        AiDtos.ObjectiveData objective = objectiveDataOf(target);

        AiReport report = aiReportRepository
                .findFirstByUserIdAndRecordStatusOrderByReportDateDesc(target.getId(), RecordStatus.ACTIVE)
                .orElse(null);

        if (report == null) {
            return new AiDtos.InsightView(objective, null,
                    "还没有分析结果。写一条日志即会自动开展分析。");
        }
        return new AiDtos.InsightView(objective, toView(report), null);
    }

    /**
     * 解析目标用户并走一次判定。与日志那边取「某人的某天」同法：
     * 把目标用户作为资源的<b>归属人</b>交给 {@link PermissionService}，
     * 而不是在此处另写一套「谁能看谁的报告」的规则。
     */
    private User ownerOf(User actor, Long userId) {
        Long targetId = userId == null ? actor.getId() : userId;
        User target = Objects.equals(targetId, actor.getId()) ? actor : requireUser(targetId);
        permissionService.require(actor, PermissionResource.AIRP, PermissionOp.VIEW,
                AccessTarget.ownedBy(target.getId()), "查看该用户的分析结果");
        return target;
    }

    private User requireUser(Long userId) {
        // 只用仓储按 id 取人，不引入 UserService —— JournalService 已经依赖
        // 本服务，经 UserService 绕一圈会形成环。
        return userRepository.findById(userId)
                .orElseThrow(() -> ApiException.notFound("用户不存在"));
    }

    @Transactional(readOnly = true)
    public AiDtos.ObjectiveData objectiveDataOf(User owner) {
        List<Task> mine = tasksOf(owner);
        long total = mine.size();
        long closed = mine.stream().filter(t -> t.getStatus() == TaskStatus.CLOSED).count();
        long inProgress = total - closed;

        // 规格提到「待办完成率」，而任务没有独立于「已关闭」的完成态，
        // 故按已关闭占比计算 —— 这正是 task-management 里那句
        // 「没有独立于『已关闭』的完成态」在统计上的后果。
        double closedRatio = total == 0 ? 0d : (double) closed / total;

        List<Journal> journals = journalRepository
                .findByUserIdAndRecordStatusOrderByLogDateDesc(owner.getId(), RecordStatus.ACTIVE);
        List<Long> journalIds = journals.stream().map(Journal::getId).toList();
        List<JournalEntry> entries = journalIds.isEmpty()
                ? List.of()
                : journalEntryRepository.findByJournalIdInAndRecordStatus(journalIds, RecordStatus.ACTIVE);

        return new AiDtos.ObjectiveData(
                total, inProgress, closed, closedRatio,
                journals.size(), entries.size(),
                seriesOf(mine, 14));
    }

    /** 近 n 天每天新增的任务数。 */
    private List<AiDtos.DayCount> seriesOf(List<Task> tasks, int days) {
        LocalDate today = LocalDate.now();
        Map<LocalDate, Long> perDay = tasks.stream()
                .filter(t -> t.getCreatedAt() != null)
                .collect(Collectors.groupingBy(t -> t.getCreatedAt().toLocalDate(),
                        Collectors.counting()));
        List<AiDtos.DayCount> out = new ArrayList<>(days);
        for (int i = days - 1; i >= 0; i--) {
            LocalDate d = today.minusDays(i);
            out.add(new AiDtos.DayCount(d.toString(), perDay.getOrDefault(d, 0L)));
        }
        return out;
    }

    private List<Task> tasksOf(User owner) {
        Set<Long> ids = new LinkedHashSet<>();
        taskRepository.findByCreatorIdAndRecordStatus(owner.getId(), RecordStatus.ACTIVE)
                .forEach(t -> ids.add(t.getId()));
        taskUserRepository.findByUserIdAndRecordStatus(owner.getId(), RecordStatus.ACTIVE)
                .forEach(tu -> ids.add(tu.getTaskId()));
        return taskRepository.findAll().stream()
                .filter(t -> t.getRecordStatus().isActive() && ids.contains(t.getId()))
                .toList();
    }

    private AiDtos.ReportView toView(AiReport report) {
        JsonNode content;
        try {
            content = objectMapper.readTree(report.getContent());
        } catch (RuntimeException e) {
            // 库里的内容不是合法 JSON 属于数据损坏，不是「上游不可用」。
            // 不编造内容，如实报错。
            throw new IllegalStateException("已存储的分析报告不是合法 JSON", e);
        }
        return new AiDtos.ReportView(
                report.getId(),
                report.getReportDate(),
                content.path(AiSchemas.KEY_PORTRAIT).asString(""),
                content.path(AiSchemas.KEY_RECENT_ADVICE).asString(""),
                content.path(AiSchemas.KEY_CAREER_ADVICE).asString(""));
    }

    // ── 校验与提示词 ──────────────────────────────────────────────

    /**
     * 校验返回的键<b>落在固定集合内</b>。
     *
     * <p>规格要求键取自固定集合、不由模型自由发明。多出来的键一律判为不合格
     * —— 放行它们等于把「固定」二字作废：模型的输出是概率性的，今天多一个键，
     * 明天就可能是另一个，下游无从依赖。
     */
    private void requireKeys(JsonNode node, Set<String> allowed, String where) {
        if (node == null || !node.isObject()) {
            throw ApiException.upstreamFailed(where + "的返回不是一个 JSON 对象");
        }
        Set<String> extra = new LinkedHashSet<>();
        node.propertyNames().forEach(name -> {
            if (!allowed.contains(name)) {
                extra.add(name);
            }
        });
        if (!extra.isEmpty()) {
            throw ApiException.upstreamFailed(
                    where + "的返回出现固定集合之外的键: " + extra
                            + "（允许的键: " + allowed + "）");
        }
    }

    private Long longOrNull(JsonNode node, String field) {
        JsonNode v = node.path(field);
        if (v.isMissingNode() || v.isNull()) {
            return null;
        }
        if (v.isNumber()) {
            return v.asLong();
        }
        try {
            return Long.parseLong(v.asString().trim());
        } catch (NumberFormatException e) {
            return null;
        }
    }

    private String textOrEmpty(JsonNode node, String field) {
        JsonNode v = node.path(field);
        return v.isMissingNode() || v.isNull() ? "" : v.asString("");
    }

    private String insertSystemPrompt() {
        return """
                你是一个工作日志拆解助手。用户会给你一段中文工作日志，以及一组候选任务。
                你的职责是把这段日志拆成若干条「日志条」，每条说明对某一项候选任务做了什么。

                严格输出一个 JSON 对象，不要输出任何解释文字、不要用 markdown 代码块。
                只允许出现这一个键：
                  entries —— 数组，每项是一个对象，只允许出现两个键：
                    taskId  —— 整数，必须是候选任务列表中出现过的 id
                    content —— 字符串，用中文描述这条日志条对应的具体工作内容

                规则：
                - 每一条日志条都必须关联一项候选任务，不允许出现没有任务的日志条。
                - 只能使用候选任务列表里给出的 taskId，不允许编造 id。
                - 如果日志中的某项内容找不到对应的候选任务，就不要为它生成日志条。
                - 可以产出零条到多条日志条。
                """;
    }

    private String modifySystemPrompt() {
        return """
                你是一个工作日志拆解助手。用户编辑了一段已有的工作日志，你要据此调整
                已经拆解出的日志条。用户会给你：新的日志原文、候选任务、以及现有的日志条。

                严格输出一个 JSON 对象，不要输出任何解释文字、不要用 markdown 代码块。
                只允许出现这三个键：
                  add    —— 数组，要新增的日志条；每项只允许两个键：taskId、content
                  update —— 数组，要修改的日志条；每项只允许三个键：entryId、taskId、content
                  delete —— 数组，要删除的日志条；每项只允许一个键：entryId

                规则：
                - entryId 必须是现有日志条列表中出现过的 id。
                - taskId 必须是候选任务列表中出现过的 id。
                - 三个键都要给出，没有变化的那一项给空数组。
                - 每一条日志条都必须关联一项候选任务，不存在没有任务的日志条。
                """;
    }

    private String reportSystemPrompt() {
        return """
                你是一个职业发展分析助手。用户会给你某位员工的基本信息、其近期工作日志
                的原文与拆解出的日志条、以及其任务的时间与状态数据。

                请据此产出该员工的画像与建议。

                严格输出一个 JSON 对象，不要输出任何解释文字、不要用 markdown 代码块。
                只允许出现这三个键：
                  portrait     —— 字符串，用户画像：工作内容、投入方向、能力特点
                  recentAdvice —— 字符串，针对近期工作的具体建议
                  careerAdvice —— 字符串，结合其职位、职称与所走序列，给出职业规划建议

                内容要具体，紧扣给出的数据，不要写放之四海而皆准的套话。
                """;
    }

    private String insertUserPrompt(User owner, Journal journal, List<Task> candidates) {
        StringBuilder sb = new StringBuilder();
        sb.append("【日志原文】\n");
        sb.append("当天的工作：\n").append(nullToEmpty(journal.getContentToday())).append('\n');
        sb.append("未来的计划：\n").append(nullToEmpty(journal.getContentPlan())).append('\n');
        sb.append('\n');
        sb.append(describeCandidates(candidates));
        sb.append("\n请按上述规则拆解，输出 JSON。");
        return sb.toString();
    }

    private String modifyUserPrompt(User owner, Journal journal, List<Task> candidates,
                                    List<JournalEntry> existing) {
        StringBuilder sb = new StringBuilder();
        sb.append("【新的日志原文】\n");
        sb.append("当天的工作：\n").append(nullToEmpty(journal.getContentToday())).append('\n');
        sb.append("未来的计划：\n").append(nullToEmpty(journal.getContentPlan())).append('\n');
        sb.append('\n');
        sb.append(describeCandidates(candidates));
        sb.append("\n【现有的日志条】\n");
        if (existing.isEmpty()) {
            sb.append("（无）\n");
        } else {
            for (JournalEntry e : existing) {
                sb.append("- entryId=").append(e.getId())
                        .append(" taskId=").append(e.getTaskId())
                        .append(" 内容：").append(nullToEmpty(e.getContent())).append('\n');
            }
        }
        sb.append("\n请按上述规则给出批量修改，输出 JSON。");
        return sb.toString();
    }

    private String reportUserPrompt(User owner, LocalDate today) {
        StringBuilder sb = new StringBuilder();
        sb.append("【个人信息】\n");
        sb.append("姓名：").append(nullToEmpty(owner.getName())).append('\n');
        sb.append("年龄：").append(owner.getAge() == null ? "未填写" : owner.getAge()).append('\n');
        sb.append("职位：").append(owner.getPosition().label()).append('\n');
        // 职称是 AI 建议的数据来源之一 —— 规格明确列了这条用途
        sb.append("职称：").append(owner.getJobTitle() == null ? "未设置" : owner.getJobTitle().label())
                .append('\n');
        sb.append("MBTI：").append(nullToEmpty(owner.getMbti())).append('\n');
        sb.append("分析日期：").append(today).append('\n');

        List<Journal> journals = journalRepository
                .findByUserIdAndRecordStatusOrderByLogDateDesc(owner.getId(), RecordStatus.ACTIVE);
        // 取最近的若干条日志作为画像的原料 —— 全量会撑爆上下文，而近期数据
        // 才反映「近期建议」这件事
        List<Journal> recent = journals.stream().limit(20).toList();

        sb.append("\n【近期日志】\n");
        if (recent.isEmpty()) {
            sb.append("（该用户还没有写过日志）\n");
        } else {
            List<Long> ids = recent.stream().map(Journal::getId).toList();
            Map<Long, List<JournalEntry>> entriesByJournal = journalEntryRepository
                    .findByJournalIdInAndRecordStatus(ids, RecordStatus.ACTIVE)
                    .stream().collect(Collectors.groupingBy(JournalEntry::getJournalId));
            Map<Long, String> taskNames = taskRepository.findAll().stream()
                    .collect(Collectors.toMap(Task::getId, Task::getName, (a, b) -> a));

            for (Journal j : recent) {
                sb.append("— ").append(j.getLogDate()).append(" —\n");
                sb.append("当天工作：").append(nullToEmpty(j.getContentToday())).append('\n');
                sb.append("未来计划：").append(nullToEmpty(j.getContentPlan())).append('\n');
                for (JournalEntry e : entriesByJournal.getOrDefault(j.getId(), List.of())) {
                    sb.append("  · [")
                            .append(taskNames.getOrDefault(e.getTaskId(), "未知任务"))
                            .append("] ").append(nullToEmpty(e.getContent())).append('\n');
                }
            }
        }

        AiDtos.ObjectiveData objective = objectiveDataOf(owner);
        sb.append("\n【任务数据】\n");
        sb.append("任务总数：").append(objective.taskTotal())
                .append("，进行中：").append(objective.taskInProgress())
                .append("，已关闭：").append(objective.taskClosed()).append('\n');
        sb.append("近两周每日新建任务数：\n");
        for (AiDtos.DayCount dc : objective.taskSeries()) {
            sb.append("  ").append(dc.date()).append(' ').append(dc.count()).append('\n');
        }

        sb.append("\n请按上述规则产出画像与建议，输出 JSON。");
        return sb.toString();
    }

    private String describeCandidates(List<Task> candidates) {
        StringBuilder sb = new StringBuilder("【候选任务】\n");
        if (candidates.isEmpty()) {
            sb.append("（当前没有可作为拆解目标的任务）\n");
            return sb.toString();
        }
        for (Task t : candidates) {
            sb.append("- taskId=").append(t.getId())
                    .append(" 名称：").append(t.getName())
                    .append(" 优先级：").append(t.getPriority().label())
                    .append(" 状态：").append(t.getStatus().label());
            if (t.getDetail() != null && !t.getDetail().isBlank()) {
                sb.append(" 详情：").append(t.getDetail());
            }
            sb.append('\n');
        }
        return sb.toString();
    }

    private String nullToEmpty(String s) {
        return s == null ? "" : s;
    }
}
