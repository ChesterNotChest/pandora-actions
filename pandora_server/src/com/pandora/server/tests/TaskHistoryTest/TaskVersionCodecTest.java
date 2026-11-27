package com.pandora.server.tests.TaskHistoryTest;

import com.pandora.server.tests.TaskTest.TestTaskWriteLocks;
import com.pandora.server.tests.*;
import com.pandora.server.services.AdminAuditLogModule.AuditActorFactsPort;
import com.pandora.server.requests.TaskHistoryDtos.TaskHistoryPerson;
import com.pandora.server.requests.TaskHistoryDtos.TaskHistorySnapshot;
import com.pandora.server.requests.TaskHistoryDtos.TaskHistoryTag;
import com.pandora.server.repositories.TaskRepository.TaskRepository;
import com.pandora.server.repositories.TaskHistoryRepository.TaskVersionRepository;
import com.pandora.server.services.BusinessTime;
import com.pandora.server.services.TaskHistoryModule.TaskVersionRecorder;
import jakarta.persistence.EntityManager;
import org.junit.jupiter.api.Test;
import org.springframework.jdbc.core.JdbcTemplate;

import java.time.Clock;
import java.time.Instant;
import java.time.ZoneId;
import java.time.ZoneOffset;
import java.util.List;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.mock;
import com.pandora.server.requests.TaskHistoryDtos;

/** 任务版本快照编解码与令牌的确定性/边界输入。 */
public class TaskVersionCodecTest {

    private final TaskVersionRecorder recorder = new TaskVersionRecorder(
            mock(com.pandora.server.repositories.shared.PersistenceContextRepository.class),
            new BusinessTime(Clock.fixed(Instant.parse("2026-11-06T01:00:00Z"), ZoneOffset.UTC),
                    ZoneId.of("+08:00")),
            mock(AuditActorFactsPort.class), mock(TaskRepository.class),
            mock(TaskVersionRepository.class),
            TestTaskWriteLocks.with(mock(TaskRepository.class)));

    private TaskHistorySnapshot snapshot(String name) {
        return new TaskHistorySnapshot(name, "详情", "2026-11-06T00:00:00Z",
                "2026-11-06T01:00:00Z", false, "IN_PROGRESS", null, 5L, "创建者",
                "2026-11-01T00:00:00Z", 10, 5L, true,
                List.of(new TaskHistoryPerson(7L, "关联人")),
                List.of(new TaskHistoryTag(9L, "标签", "#123456")));
    }

    @Test void encodeDecodeRoundTripsNormalSnapshot() {
        TaskHistorySnapshot original = snapshot("任务");
        String text = recorder.encode(original);
        assertEquals(original, recorder.decode(text));
        assertTrue(text.contains("\"name\":\"任务\""));
        assertTrue(text.contains("\"creatorId\":5"));
    }

    @Test void encodeDecodeHandlesNullAndEmptyBoundary() {
        TaskHistorySnapshot sparse = new TaskHistorySnapshot("", null, null, null,
                true, "CLOSED", null, 0L, null, null, null, null, false, List.of(), List.of());
        TaskHistorySnapshot decoded = recorder.decode(recorder.encode(sparse));
        assertEquals(sparse, decoded);
        assertEquals("", decoded.name());
        assertNull(decoded.detail());
        assertTrue(decoded.assignees().isEmpty());
    }

    @Test void decodeRejectsMalformedOrWrongShapeInput() {
        assertThrows(RuntimeException.class, () -> recorder.decode("{"));
        assertThrows(RuntimeException.class, () -> recorder.decode("[]"));
        assertThrows(RuntimeException.class, () -> recorder.decode("{\"name\":1}"));
    }

    @Test void tokenIsStableHexAndChangesWithSnapshot() {
        String first = recorder.token(snapshot("任务"));
        String second = recorder.token(snapshot("任务"));
        assertEquals(first, second);
        assertTrue(first.matches("[a-f0-9]{64}"));
        assertNotEquals(first, recorder.token(snapshot("另一个任务")));
    }

    @Test void versionedTokenChangesWithLatestVersionBoundary() {
        TaskHistorySnapshot value = snapshot("任务");
        String unversioned = recorder.token(value);
        assertNotEquals(unversioned, recorder.token(value, 1L));
        assertNotEquals(recorder.token(value, 1L), recorder.token(value, 2L));
        assertEquals(recorder.token(value, 10L), recorder.token(value, 10L));
    }
}
