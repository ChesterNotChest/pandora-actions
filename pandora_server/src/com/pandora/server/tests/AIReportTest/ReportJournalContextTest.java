package com.pandora.server.tests.AIReportTest;


import com.pandora.server.requests.TaskDetailResponse;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.services.shared.ApiException;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.services.AIReportModule.ReportJournalContext;
import com.pandora.server.services.AIReportModule.ReportJournalContext.Context;
import com.pandora.server.services.TaskService;
import com.pandora.server.services.TaskModule.TaskOperations;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.dao.DataAccessResourceFailureException;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;

import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Instant;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertSame;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.junit.jupiter.api.Assertions.fail;
import static org.mockito.ArgumentMatchers.anyLong;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;

/**
 * 报告日志上下文：真实前端 codec golden、当前任务白名单、严格 v2 边界与计数。
 *
 * <p>fixture 由 {@code pandora_actions/tool/export_report_context_fixtures_test.dart}
 * 调用真实 {@code JournalContentCodec} 生成，本测试不自造 v2 尾注。
 */
public class ReportJournalContextTest {

    private static final long HOLDER = 42L;

    private static final JsonMapper JSON = JsonMapper.builder().build();

    private static final Path FIXTURE = resolveFixture();

    private static final Set<String> ALLOWED_TASK_FIELDS =
            Set.of("name", "status", "startTime", "endTime");

    @Test
    @DisplayName("真实前端 golden：逐字正文、当前任务白名单，且不把计数交给模型")
    void decodesFrontendGoldenFixturesWithCurrentTaskAllowlist() throws Exception {
        for (String name : List.of("chinese_emoji_crlf", "empty_body_with_refs", "no_refs")) {
            JsonNode fixture = fixture(name);
            TaskOperations tasks = mock(TaskOperations.class);
            List<Long> ids = taskIds(fixture);
            for (long id : ids) {
                when(tasks.detail(HOLDER, id)).thenReturn(currentTask(id));
            }

            Context context = build(tasks, fixture.get("content").asString());

            assertEquals(fixture.get("body").asString(), context.body(), name);
            assertEquals("v2", context.format(), name);
            assertEquals(ids.size(), context.referencedTasks().size(), name);
            assertEquals(0, context.unavailable(), name);
            assertEquals(0, context.invalidOrDuplicate(), name);
            assertEquals(0, context.truncated(), name);
            assertFalse(context.body().contains("pandora-journal:v2"), name);

            for (int index = 0; index < ids.size(); index++) {
                Map<String, Object> actual = context.referencedTasks().get(index);
                assertEquals(ALLOWED_TASK_FIELDS, actual.keySet(), name);
                assertEquals(expectedTask(ids.get(index)), actual, name);
                assertFalse(actual.toString().contains("客户端快照"), name);
                assertFalse(actual.toString().contains("DETAIL-MUST-NOT-LEAK"), name);
                assertFalse(actual.containsKey("id"), name);
                assertFalse(actual.containsKey("detail"), name);
                assertFalse(actual.containsKey("creatorId"), name);
                assertFalse(actual.containsKey("assigneeIds"), name);
                assertFalse(actual.containsKey("completedTime"), name);
            }

            Map<String, Object> modelData = context.modelData();
            assertEquals(Set.of("body", "referencedTasks"), modelData.keySet(), name);
            assertEquals(context.body(), modelData.get("body"), name);
            assertEquals(context.referencedTasks(), modelData.get("referencedTasks"), name);
            assertFalse(modelData.containsKey("format"), name);
            assertFalse(modelData.containsKey("unavailable"), name);
            assertFalse(modelData.containsKey("invalidOrDuplicate"), name);
            assertFalse(modelData.containsKey("truncated"), name);
            assertFalse(modelData.containsKey("served"), name);

            for (long id : ids) {
                verify(tasks).detail(HOLDER, id);
            }
            if (ids.isEmpty()) {
                verifyNoInteractions(tasks);
            }
        }
    }

    @Test
    @DisplayName("403/404 只计 unavailable；重复/非法与超 20 唯一 id 分开计数且不泄露")
    void rejectsUnavailableAndMalformedReferencesWithoutLeaking() throws Exception {
        JsonNode mixed = fixture("mixed_invalid_duplicate_truncated");
        TaskOperations tasks = mock(TaskOperations.class);
        for (long id = 1; id <= 20; id++) {
            if (id == 2) {
                when(tasks.detail(HOLDER, id)).thenThrow(ApiException.forbidden());
            } else {
                when(tasks.detail(HOLDER, id)).thenReturn(currentTask(id));
            }
        }

        Context context = build(tasks, mixed.get("content").asString());

        assertEquals(mixed.get("body").asString(), context.body());
        assertEquals("v2", context.format());
        assertEquals(19, context.referencedTasks().size());
        assertEquals(1, context.unavailable());
        assertEquals(2, context.invalidOrDuplicate());
        assertEquals(2, context.truncated());
        assertEquals(Set.of("body", "referencedTasks"), context.modelData().keySet());
        assertFalse(context.referencedTasks().stream()
                .anyMatch(task -> "当前任务-2".equals(task.get("name"))));
        assertFalse(context.referencedTasks().stream()
                .anyMatch(task -> task.toString().contains("DETAIL-MUST-NOT-LEAK")));

        for (long id = 1; id <= 20; id++) {
            verify(tasks, times(1)).detail(HOLDER, id);
        }
        verify(tasks, never()).detail(HOLDER, 0L);
        verify(tasks, times(20)).detail(eq(HOLDER), anyLong());
        verify(tasks, never()).detail(HOLDER, 21L);
        verify(tasks, never()).detail(HOLDER, 22L);

        String golden = fixture("chinese_emoji_crlf").get("content").asString();
        String body = fixture("chinese_emoji_crlf").get("body").asString();
        String emptyGolden = fixture("empty_body_with_refs").get("content").asString();
        List<String> labels = List.of(
                "bad hash",
                "bad base64",
                "bad refs JSON",
                "refs JSON is not an array",
                "bad declared length",
                "trailing newline",
                "trailing space",
                "empty body must start at marker");
        List<String> malformed = List.of(
                golden.replaceFirst("hash=[0-9a-f]{64}", "hash=" + "0".repeat(64)),
                replaceFooterRefs(golden, "A"),
                replaceFooterRefs(golden, "bm90LWpzb24"),
                replaceFooterRefs(golden, "e30"),
                golden.replaceFirst("body=\\d+", "body=" + (body.length() + 1)),
                golden + "\n",
                golden + " ",
                "\n\n" + emptyGolden);

        for (int index = 0; index < malformed.size(); index++) {
            TaskOperations noCalls = mock(TaskOperations.class);
            String raw = malformed.get(index);
            Context fallback = build(noCalls, raw);

            assertEquals(raw, fallback.body(), labels.get(index));
            assertEquals("raw", fallback.format(), labels.get(index));
            assertTrue(fallback.referencedTasks().isEmpty(), labels.get(index));
            assertEquals(0, fallback.unavailable(), labels.get(index));
            assertEquals(0, fallback.invalidOrDuplicate(), labels.get(index));
            assertEquals(0, fallback.truncated(), labels.get(index));
            verifyNoInteractions(noCalls);
        }
    }

    @Test
    @DisplayName("实际 ApiException 与 BusinessException 的 FORBIDDEN/NOT_FOUND 才跳过")
    void skipsOnlyForbiddenAndNotFoundBusinessCodes() throws Exception {
        String content = fixture("chinese_emoji_crlf").get("content").asString();

        TaskOperations apiTasks = mock(TaskOperations.class);
        when(apiTasks.detail(HOLDER, 7L)).thenThrow(ApiException.forbidden());
        when(apiTasks.detail(HOLDER, 8L)).thenThrow(ApiException.taskNotFound());
        Context apiContext = build(apiTasks, content);
        assertEquals(0, apiContext.referencedTasks().size());
        assertEquals(2, apiContext.unavailable());
        assertEquals(0, apiContext.invalidOrDuplicate());
        assertEquals(0, apiContext.truncated());
        assertEquals("v2", apiContext.format());
        verify(apiTasks).detail(HOLDER, 7L);
        verify(apiTasks).detail(HOLDER, 8L);

        TaskOperations businessTasks = mock(TaskOperations.class);
        when(businessTasks.detail(HOLDER, 7L)).thenThrow(BusinessException.forbidden());
        when(businessTasks.detail(HOLDER, 8L)).thenThrow(BusinessException.notFound());
        Context businessContext = build(businessTasks, content);
        assertEquals(0, businessContext.referencedTasks().size());
        assertEquals(2, businessContext.unavailable());
        assertEquals("v2", businessContext.format());
        verify(businessTasks).detail(HOLDER, 7L);
        verify(businessTasks).detail(HOLDER, 8L);
    }

    @Test
    @DisplayName("非 403/404 业务码与设施异常原样向上抛出，不继续查询后续任务")
    void propagatesOtherFailuresWithoutContinuing() throws Exception {
        String content = fixture("chinese_emoji_crlf").get("content").asString();
        List<RuntimeException> failures = List.of(
                ApiException.validation("taskId", "非法"),
                new BusinessException("INTERNAL_ERROR", 500, "设施失败"),
                new DataAccessResourceFailureException("数据库不可用"),
                new IllegalStateException("意外失败"));

        for (RuntimeException failure : failures) {
            TaskOperations tasks = mock(TaskOperations.class);
            when(tasks.detail(HOLDER, 7L)).thenThrow(failure);

            RuntimeException thrown = assertThrows(RuntimeException.class,
                    () -> build(tasks, content), failure.getClass().getSimpleName());
            assertSame(failure, thrown);
            verify(tasks).detail(HOLDER, 7L);
            verify(tasks, never()).detail(HOLDER, 8L);
        }
    }

    @Test
    @DisplayName("v1 与普通旧原文完整保留为 raw，零查询")
    void preservesLegacyContentAsRaw() {
        List<String> legacy = List.of(
                "## 当天工作\n旧工作\n\n## 后续计划\n旧计划"
                        + "\n\n<!-- pandora-journal:v1 worked=2 plan=2 refs= -->",
                "普通旧原文\n\n这里没有 v2 尾注\n");
        for (String raw : legacy) {
            TaskOperations tasks = mock(TaskOperations.class);
            Context context = build(tasks, raw);
            assertEquals(raw, context.body());
            assertEquals("raw", context.format());
            assertTrue(context.referencedTasks().isEmpty());
            assertEquals(0, context.unavailable());
            assertEquals(0, context.invalidOrDuplicate());
            assertEquals(0, context.truncated());
            verifyNoInteractions(tasks);
        }
    }

    private static Context build(TaskOperations tasks, String content) {
        return new ReportJournalContext(tasks).build(HOLDER, content);
    }

    /** 只改 v2 尾注的 refs，避免误改正文里伪造的 v1 片段。 */
    private static String replaceFooterRefs(String content, String refs) {
        int refsAt = content.lastIndexOf("refs=");
        int hashAt = content.indexOf(" hash=", refsAt);
        if (refsAt < 0 || hashAt < 0) {
            throw new IllegalArgumentException("fixture 没有 v2 refs 尾注");
        }
        return content.substring(0, refsAt + "refs=".length())
                + refs
                + content.substring(hashAt);
    }

    private static TaskDetailResponse currentTask(long id) {
        return new TaskDetailResponse(
                id,
                "当前任务-" + id,
                "DETAIL-MUST-NOT-LEAK-" + id,
                TaskStatus.IN_PROGRESS,
                9000L + id,
                100,
                9000L + id,
                Instant.parse("2030-01-01T00:00:00Z"),
                Instant.parse("2030-01-05T00:00:00Z"),
                Instant.parse("2030-01-05T01:00:00Z"),
                Instant.parse("2029-12-31T00:00:00Z"),
                List.of(8801L, 8802L));
    }

    private static Map<String, Object> expectedTask(long id) {
        Map<String, Object> task = new LinkedHashMap<>();
        task.put("name", "当前任务-" + id);
        task.put("status", "IN_PROGRESS");
        task.put("startTime", "2030-01-01T00:00:00Z");
        task.put("endTime", "2030-01-05T00:00:00Z");
        return task;
    }

    private static List<Long> taskIds(JsonNode fixture) {
        List<Long> ids = new ArrayList<>();
        for (JsonNode taskId : fixture.get("taskIds").values()) {
            ids.add(Long.parseLong(taskId.asString()));
        }
        return ids;
    }

    private static JsonNode fixture(String name) throws Exception {
        JsonNode fixtures = JSON.readTree(Files.readString(FIXTURE, StandardCharsets.UTF_8))
                .get("fixtures");
        for (JsonNode fixture : fixtures.values()) {
            if (name.equals(fixture.get("name").asString())) {
                return fixture;
            }
        }
        fail("缺少 git 跟踪的前端 codec golden fixture: " + name);
        throw new AssertionError("unreachable");
    }

    private static Path resolveFixture() {
        List<Path> candidates = List.of(
                Path.of("src/com/pandora/server/tests/fixtures/journal-context-v2.json"),
                Path.of("pandora_server/src/com/pandora/server/tests/fixtures/journal-context-v2.json"));
        for (Path candidate : candidates) {
            if (Files.isRegularFile(candidate)) {
                return candidate.toAbsolutePath().normalize();
            }
        }
        throw new IllegalStateException("找不到 journal-context-v2.json，cwd="
                + Path.of("").toAbsolutePath().normalize());
    }
}
