package com.pandora.server.tests;

import com.pandora.server.repositories.AiReportRepository;
import com.pandora.server.repositories.JournalEntryRepository;
import com.pandora.server.repositories.JournalRepository;
import com.pandora.server.repositories.JournalTaskRepository;
import com.pandora.server.repositories.TaskRepository;
import com.pandora.server.repositories.TaskUserRepository;
import com.pandora.server.repositories.UserRepository;
import com.pandora.server.schema.AiReport;
import com.pandora.server.schema.Journal;
import com.pandora.server.schema.JournalEntry;
import com.pandora.server.schema.JournalTask;
import com.pandora.server.schema.Position;
import com.pandora.server.schema.RecordStatus;
import com.pandora.server.schema.Task;
import com.pandora.server.schema.TaskPriority;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.schema.User;
import com.pandora.server.services.AiClient;
import com.pandora.server.services.AiInsightService;
import com.pandora.server.services.ApiException;
import com.pandora.server.services.PermissionService;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.mockito.stubbing.OngoingStubbing;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;
import tools.jackson.databind.json.JsonMapper;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.List;
import java.util.Optional;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyList;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.atLeast;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

/**
 * 拆解链路的校验与<b>带反馈重试</b>。
 *
 * <p>这里守的是两条：模型偶尔多带一个键不该毁掉整条保存；而「键取自固定集合」
 * 这条不变量<b>不因重试而放宽</b> —— 真被发明的键两轮都拦下。
 *
 * <p>不起 Spring 上下文、不连数据库：依赖全部作替身。
 */
class AiInsightServiceTest {

    private static final String REPORT_JSON = """
            {"portrait":"画像","recentAdvice":"近期建议","careerAdvice":"职业建议"}""";

    private AiClient aiClient;
    private JournalEntryRepository journalEntryRepository;
    private JournalTaskRepository journalTaskRepository;
    private TaskRepository taskRepository;
    private final ObjectMapper objectMapper = JsonMapper.builder().build();

    private AiInsightService service;

    private User owner;
    private Journal journal;
    private JournalEntry entry7;

    @BeforeEach
    void setUp() {
        aiClient = mock(AiClient.class);
        JournalRepository journalRepository = mock(JournalRepository.class);
        journalEntryRepository = mock(JournalEntryRepository.class);
        journalTaskRepository = mock(JournalTaskRepository.class);
        AiReportRepository aiReportRepository = mock(AiReportRepository.class);
        taskRepository = mock(TaskRepository.class);
        TaskUserRepository taskUserRepository = mock(TaskUserRepository.class);
        // 本类用例只碰拆解那一半，读报告那条路（含 airp 判定）另有冒烟脚本验，
        // 两个替身在这里只为把依赖凑齐。
        UserRepository userRepository = mock(UserRepository.class);
        PermissionService permissionService = mock(PermissionService.class);

        service = new AiInsightService(aiClient, journalRepository, journalEntryRepository,
                journalTaskRepository, aiReportRepository, taskRepository, taskUserRepository,
                userRepository, permissionService, objectMapper);

        owner = new User();
        owner.setId(1L);
        owner.setName("测试用户");
        owner.setPosition(Position.STAFF);

        journal = new Journal();
        journal.setId(100L);
        journal.setUserId(1L);
        journal.setLogDate(LocalDate.of(2026, 9, 22));
        journal.setContentToday("今天做了一些事。");
        journal.setContentPlan("明天继续。");
        journal.setRecordStatus(RecordStatus.ACTIVE);

        entry7 = entry(7L, 4L, "原有的一条");

        // 候选任务：4 与 5。与本日志相关的查询一律落到这两项上。
        when(taskRepository.findByRecordStatusOrderByIdDesc(RecordStatus.ACTIVE))
                .thenReturn(List.of(task(4L, "任务甲"), task(5L, "任务乙")));
        when(taskRepository.findAll()).thenReturn(List.of(task(4L, "任务甲"), task(5L, "任务乙")));
        when(taskRepository.findByCreatorIdAndRecordStatus(any(), any())).thenReturn(List.of());
        when(taskUserRepository.findByTaskIdAndRecordStatus(any(), eq(RecordStatus.ACTIVE)))
                .thenReturn(List.of());
        when(taskUserRepository.findByUserIdAndRecordStatus(any(), eq(RecordStatus.ACTIVE)))
                .thenReturn(List.of());

        when(journalEntryRepository.findByJournalIdAndRecordStatus(100L, RecordStatus.ACTIVE))
                .thenReturn(List.of(entry7));
        when(journalEntryRepository.findByJournalIdInAndRecordStatus(any(), eq(RecordStatus.ACTIVE)))
                .thenReturn(List.of(entry7));
        when(journalEntryRepository.save(any(JournalEntry.class)))
                .thenAnswer(inv -> inv.getArgument(0));
        // 本条日志没有引用任务 —— 候选任务只由「已挂着的日志条」与
        // 「可见且进行中的任务」两处给出，与这些用例的桩一致。
        when(journalTaskRepository.findByJournalIdAndRecordStatus(100L, RecordStatus.ACTIVE))
                .thenReturn(List.of());

        when(journalRepository.findByUserIdAndRecordStatusOrderByLogDateDesc(any(), any()))
                .thenReturn(List.of(journal));

        AiReport report = new AiReport();
        report.setId(1L);
        report.setUserId(1L);
        report.setReportDate(LocalDate.now());
        report.setContent("{}");
        report.setRecordStatus(RecordStatus.ACTIVE);
        when(aiReportRepository.findByUserIdAndReportDate(any(), any())).thenReturn(Optional.of(report));
        when(aiReportRepository.save(any(AiReport.class))).thenAnswer(inv -> inv.getArgument(0));
    }

    // ── 用例 ──────────────────────────────────────────────────────

    @Test
    @DisplayName("add 项多带 entryId：重试一次后保存成功，且重试消息里带上了失败原因")
    void retriesOnceWithFeedbackWhenAddItemCarriesEntryId() {
        // 第一轮：模型把 update 的 entryId 用到了 add 项上
        stubSingleTurn("""
                {"add":[{"taskId":4,"content":"做完了甲","entryId":7}],
                 "update":[],"delete":[]}""", REPORT_JSON);
        // 第二轮：改正了
        stubRetryAttempt("""
                {"add":[{"taskId":4,"content":"做完了甲"}],"update":[],"delete":[]}""");

        service.decomposeAndAnalyze(owner, journal, false);

        List<JournalEntry> inserted = savedNewEntries();
        assertThat(inserted).hasSize(1);
        assertThat(inserted.get(0).getTaskId()).isEqualTo(4L);
        assertThat(inserted.get(0).getContent()).isEqualTo("做完了甲");

        // 重试那次把上一轮的原文与失败原因都带上了 —— 不是「静默地再问一遍」
        List<AiClient.Turn> turns = retryTurns();
        assertThat(turns).hasSize(3);
        assertThat(turns.get(0).role()).isEqualTo("user");
        assertThat(turns.get(1).role()).isEqualTo("assistant");
        assertThat(turns.get(1).content()).contains("entryId");
        assertThat(turns.get(2).role()).isEqualTo("user");
        assertThat(turns.get(2).content()).contains("entryId").contains("taskId");
    }

    @Test
    @DisplayName("真被发明的键（priority）两轮都拦下：抛出可定位的错误，含两轮各自的原因")
    void rejectsGenuinelyInventedKeysOnBothAttempts() {
        String invented = """
                {"add":[{"taskId":4,"content":"做完了甲","priority":"高"}],
                 "update":[],"delete":[]}""";
        stubSingleTurn(invented, REPORT_JSON);
        stubRetryAttempt(invented);

        assertThatThrownBy(() -> service.decomposeAndAnalyze(owner, journal, false))
                .isInstanceOf(ApiException.class)
                .hasMessageContaining("priority")
                .hasMessageContaining("两轮都不合格")
                // 两轮的原因都要看得见，否则分不清「偶发抖动」与「系统性跑偏」
                .hasMessageContaining("第一次")
                .hasMessageContaining("第二次");

        // 不合格 ⇒ 零副作用
        assertThat(savedNewEntries()).isEmpty();
    }

    @Test
    @DisplayName("第一轮写到一半才被发现不合格：重试不会把两轮的写入叠加")
    void failedFirstAttemptLeavesNothingBehind() {
        // 第一项是合格的 add，第二项才多带 entryId —— 这正是「写到一半才发现」
        stubSingleTurn("""
                {"add":[{"taskId":4,"content":"第一轮写的"},
                        {"taskId":5,"content":"第一轮的第二条","entryId":7}],
                 "update":[],"delete":[]}""", REPORT_JSON);
        stubRetryAttempt("""
                {"add":[{"taskId":5,"content":"重试后写的"}],"update":[],"delete":[]}""");

        service.decomposeAndAnalyze(owner, journal, false);

        List<JournalEntry> inserted = savedNewEntries();
        assertThat(inserted).hasSize(1);
        assertThat(inserted.get(0).getContent()).isEqualTo("重试后写的");
        // 第一轮那两条一条都不许留下
        assertThat(inserted).noneMatch(e -> e.getContent().startsWith("第一轮"));
    }

    @Test
    @DisplayName("键都在集合内就不该重试：一次请求直接通过")
    void doesNotRetryWhenResponseIsClean() {
        stubSingleTurn("""
                {"add":[{"taskId":4,"content":"做完了甲"}],"update":[],"delete":[]}""", REPORT_JSON);

        service.decomposeAndAnalyze(owner, journal, false);

        assertThat(savedNewEntries()).hasSize(1);
        verify(aiClient, never()).completeJson(anyString(), anyList());
    }

    @Test
    @DisplayName("删除一项不存在的日志条同样触发重试，而不是直接失败")
    void retriesWhenDeleteRefersToUnknownEntry() {
        stubSingleTurn("""
                {"add":[],"update":[],"delete":[{"entryId":999}]}""", REPORT_JSON);
        stubRetryAttempt("""
                {"add":[],"update":[{"entryId":7,"content":"改过的"}],"delete":[]}""");

        service.decomposeAndAnalyze(owner, journal, false);

        assertThat(savedNewEntries()).isEmpty();
        assertThat(entry7.getContent()).isEqualTo("改过的");
    }

    @Test
    @DisplayName("重试那一轮请求本身就没发成：如实报上游不可达，不粉饰成「两轮都不合格」")
    void transportFailureOnRetryIsReportedAsSuch() {
        stubSingleTurn("""
                {"add":[{"taskId":4,"content":"做完了甲","entryId":7}],
                 "update":[],"delete":[]}""", REPORT_JSON);
        when(aiClient.completeJson(anyString(), anyList()))
                .thenThrow(ApiException.upstreamFailed("外部大模型服务不可达: request timed out"));

        assertThatThrownBy(() -> service.decomposeAndAnalyze(owner, journal, false))
                .isInstanceOf(ApiException.class)
                .hasMessageContaining("不可达")
                .hasMessageNotContaining("两轮都不合格");

        assertThat(savedNewEntries()).isEmpty();
    }

    @Test
    @DisplayName("本条日志引用的任务进上下文：即便它已关闭、且不是自己创建或经手的")
    void referencedTaskEntersContextEvenWhenClosedAndForeign() {
        // 任务 9 是「已关闭 + 他人创建 + 与本人无关」：另两处来源都取不到它
        // （已挂着的日志条里只有任务 4；「可见且进行中」那一处把它按状态滤掉了）。
        // 唯一能把它带进上下文的就是「本条日志引用的任务」这一处 —— 少了它，
        // 模型把日志条挂到 9 下面会被判成「关联了不在上下文里的任务」。
        when(journalTaskRepository.findByJournalIdAndRecordStatus(100L, RecordStatus.ACTIVE))
                .thenReturn(List.of(link(100L, 9L)));
        when(taskRepository.findAll()).thenReturn(
                List.of(task(4L, "任务甲"), task(5L, "任务乙"), foreignClosedTask(9L, "任务丙")));
        stubSingleTurn("""
                {"add":[{"taskId":9,"content":"按引用的那项写的"}],"update":[],"delete":[]}""",
                REPORT_JSON);

        service.decomposeAndAnalyze(owner, journal, false);

        assertThat(savedNewEntries()).extracting(JournalEntry::getTaskId).containsExactly(9L);
    }

    @Test
    @DisplayName("没有引用关系的日志：任务 9 不进上下文，挂到它下面照样被拦下")
    void unreferencedForeignClosedTaskStaysOutOfContext() {
        // 上一条的对照组 —— 同一次调用、同一份 findAll，只把引用那一处去掉。
        // 有了这一条，「任务 9 出现在上下文里」才确实归因于引用，而不是别处漏进来的。
        when(journalTaskRepository.findByJournalIdAndRecordStatus(100L, RecordStatus.ACTIVE))
                .thenReturn(List.of());
        when(taskRepository.findAll()).thenReturn(
                List.of(task(4L, "任务甲"), task(5L, "任务乙"), foreignClosedTask(9L, "任务丙")));
        stubSingleTurn("""
                {"add":[{"taskId":9,"content":"按引用的那项写的"}],"update":[],"delete":[]}""",
                REPORT_JSON);
        stubRetryAttempt("""
                {"add":[{"taskId":9,"content":"按引用的那项写的"}],"update":[],"delete":[]}""");

        assertThatThrownBy(() -> service.decomposeAndAnalyze(owner, journal, false))
                .isInstanceOf(ApiException.class)
                .hasMessageContaining("不在上下文里的任务");

        assertThat(savedNewEntries()).isEmpty();
    }

    // ── 桩与断言用的辅助 ──────────────────────────────────────────

    /** 单轮调用的返回，按次序给出：先是拆解那一轮，然后是报告那一轮。 */
    private void stubSingleTurn(String firstAttemptJson, String reportJson) {
        OngoingStubbing<JsonNode> stub = when(aiClient.completeJson(anyString(), anyString()));
        stub.thenReturn(node(firstAttemptJson)).thenReturn(node(reportJson));
    }

    /** 重试那一轮的返回。 */
    private void stubRetryAttempt(String json) {
        when(aiClient.completeJson(anyString(), anyList())).thenReturn(node(json));
    }

    private JsonNode node(String json) {
        return objectMapper.readTree(json);
    }

    /** 只认「新落下的日志条」—— 原有那条 entry7 不在此列（它有 id）。 */
    private List<JournalEntry> savedNewEntries() {
        ArgumentCaptor<JournalEntry> captor = ArgumentCaptor.forClass(JournalEntry.class);
        verify(journalEntryRepository, atLeast(0)).save(captor.capture());
        List<JournalEntry> out = new ArrayList<>();
        for (JournalEntry e : captor.getAllValues()) {
            if (e.getId() == null) {
                out.add(e);
            }
        }
        return out;
    }

    private List<AiClient.Turn> retryTurns() {
        @SuppressWarnings("unchecked")
        ArgumentCaptor<List<AiClient.Turn>> captor = ArgumentCaptor.forClass(List.class);
        verify(aiClient).completeJson(anyString(), captor.capture());
        return captor.getValue();
    }

    private Task task(Long id, String name) {
        Task t = new Task();
        t.setId(id);
        t.setName(name);
        t.setPriority(TaskPriority.HIGH);
        t.setStatus(TaskStatus.IN_PROGRESS);
        t.setRecordStatus(RecordStatus.ACTIVE);
        t.setCreatorId(1L);
        t.setCreatedAt(LocalDateTime.now());
        return t;
    }

    /** 已关闭、他人创建、与本人无关的任务 —— 另两处来源都取不到它。 */
    private Task foreignClosedTask(Long id, String name) {
        Task t = task(id, name);
        t.setStatus(TaskStatus.CLOSED);
        t.setCreatorId(999L);
        return t;
    }

    /** 一条「日志引用了某任务」的关联。 */
    private JournalTask link(Long journalId, Long taskId) {
        JournalTask link = new JournalTask(journalId, taskId);
        link.setRecordStatus(RecordStatus.ACTIVE);
        link.setCreatedAt(LocalDateTime.now());
        link.setUpdatedAt(LocalDateTime.now());
        return link;
    }

    private JournalEntry entry(Long id, Long taskId, String content) {
        JournalEntry e = new JournalEntry();
        e.setId(id);
        e.setJournalId(100L);
        e.setTaskId(taskId);
        e.setContent(content);
        e.setRecordStatus(RecordStatus.ACTIVE);
        e.setCreatedAt(LocalDateTime.now());
        e.setUpdatedAt(LocalDateTime.now());
        return e;
    }
}
