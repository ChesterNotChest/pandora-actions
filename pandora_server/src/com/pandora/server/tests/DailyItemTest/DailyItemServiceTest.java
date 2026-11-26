package com.pandora.server.tests.DailyItemTest;

import com.pandora.server.tests.*;
import com.pandora.server.tests.shared.MutableClock;

import com.pandora.server.repositories.DailyItemRepository.DailyItemRepository;
import com.pandora.server.requests.DailyItemCreateRequest;
import com.pandora.server.requests.DailyItemEditRequest;
import com.pandora.server.requests.DailyItemView;
import com.pandora.server.schema.DailyItem;
import com.pandora.server.services.shared.ApiException;
import com.pandora.server.services.shared.BusinessTime;
import com.pandora.server.services.DailyItemService;
import com.pandora.server.services.shared.ErrorCode;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.function.Executable;
import org.mockito.ArgumentCaptor;
import org.springframework.test.util.ReflectionTestUtils;

import java.time.Instant;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.util.List;
import java.util.Optional;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyLong;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;

/** 每日事项领域边界：owner id 收窄、403/404、trim、部分更新与逻辑删除。 */
class DailyItemServiceTest {

    private static final long ACTOR = 7L;
    private static final long OTHER = 8L;
    private static final Instant FIXED = Instant.parse("2026-11-04T06:30:45.123Z");
    private static final Instant START = Instant.parse("2026-11-04T06:00:00.000Z");
    private static final Instant NEW_START = Instant.parse("2026-11-05T06:30:45.123Z");
    private static final Instant PAST = FIXED.minusSeconds(60);

    private final MutableClock clock = MutableClock.utc(FIXED.toString());
    private final DailyItemRepository repository = mock(DailyItemRepository.class);
    private final DailyItemService service = new DailyItemService(
            repository, new BusinessTime(clock, ZoneOffset.UTC));

    @Test
    @DisplayName("跨天结束时刻保存并拒绝逆序")
    void createStoresEndAndRejectsReversedRange() {
        when(repository.save(any())).thenAnswer(invocation -> {
            DailyItem item = invocation.getArgument(0);
            ReflectionTestUtils.setField(item, "id", 42L);
            return item;
        });
        OffsetDateTime start = OffsetDateTime.ofInstant(START, ZoneOffset.UTC);
        OffsetDateTime end = OffsetDateTime.ofInstant(NEW_START, ZoneOffset.UTC);
        DailyItemView view = service.create(ACTOR, new DailyItemCreateRequest("跨天", start, end));
        assertEquals(NEW_START, view.endTime());
        assertValidation("end_time", () -> service.create(ACTOR, new DailyItemCreateRequest("逆序", end, start)));
    }

    @Test
    @DisplayName("创建以 actor 为 owner，trim 内容并使用服务端时钟")
    void createTrimsContentAndUsesActorAsOwner() {
        when(repository.save(any())).thenAnswer(invocation -> {
            DailyItem item = invocation.getArgument(0);
            ReflectionTestUtils.setField(item, "id", 11L);
            return item;
        });

        DailyItemView view = service.create(ACTOR, new DailyItemCreateRequest(
                "  hello  ", OffsetDateTime.ofInstant(START, ZoneOffset.ofHours(8))));

        assertEquals(11L, view.id());
        assertEquals("hello", view.content());
        assertEquals(START, view.startTime());

        ArgumentCaptor<DailyItem> captor = ArgumentCaptor.forClass(DailyItem.class);
        verify(repository).save(captor.capture());
        DailyItem saved = captor.getValue();
        assertEquals(ACTOR, saved.getOwnerId());
        assertEquals("hello", saved.getContent());
        assertEquals(START, saved.getStartTime());
        assertEquals(FIXED, saved.getCreatedAt());
        assertEquals(FIXED, saved.getUpdatedAt());
        assertFalse(saved.isDisabled());
    }

    @Test
    @DisplayName("范围校验并只按 actor id 查询")
    void listRejectsInvalidRangeAndScopesToActor() {
        assertValidation("start_time_from", () -> service.list(ACTOR, null, START));
        assertValidation("start_time_to", () -> service.list(ACTOR, START, null));
        assertValidation("start_time_to", () -> service.list(ACTOR, NEW_START, START));

        DailyItem item = item(1L, ACTOR, "mine", START, PAST);
        when(repository.findActiveByOwnerAndRange(ACTOR, START, NEW_START)).thenReturn(List.of(item));

        List<DailyItemView> result = service.list(ACTOR, START, NEW_START);

        assertEquals(List.of("mine"), result.stream().map(DailyItemView::content).toList());
        verify(repository).findActiveByOwnerAndRange(ACTOR, START, NEW_START);
    }

    @Test
    @DisplayName("创建允许开始与结束为同一时刻")
    void createAllowsEqualStartAndEnd() {
        when(repository.save(any())).thenAnswer(invocation -> {
            DailyItem item = invocation.getArgument(0);
            ReflectionTestUtils.setField(item, "id", 43L);
            return item;
        });
        OffsetDateTime instant = OffsetDateTime.ofInstant(START, ZoneOffset.UTC);

        DailyItemView view = service.create(ACTOR,
                new DailyItemCreateRequest("点事项", instant, instant));

        assertEquals(START, view.startTime());
        assertEquals(START, view.endTime());
    }

    @Test
    @DisplayName("创建拒绝 null 请求与非毫秒精度的起止时刻")
    void createRejectsNullRequestAndSubMillisecondPrecision() {
        assertValidation("request", () -> service.create(ACTOR, null));
        OffsetDateTime start = OffsetDateTime.ofInstant(START, ZoneOffset.UTC);
        OffsetDateTime precise = OffsetDateTime.ofInstant(START.plusNanos(1), ZoneOffset.UTC);

        assertValidation("start_time", () -> service.create(ACTOR,
                new DailyItemCreateRequest("精度", precise, start)));
        assertValidation("end_time", () -> service.create(ACTOR,
                new DailyItemCreateRequest("精度", start, precise)));
    }

    @Test
    @DisplayName("列表拒绝开始与结束相等的空区间")
    void listRejectsEqualBounds() {
        assertValidation("start_time_to", () -> service.list(ACTOR, START, START));
        verifyNoInteractions(repository);
    }

    @Test
    @DisplayName("他人有效事项修改/删除返回 FORBIDDEN，且不读取更新行")
    void nonOwnerCannotEditOrDelete() {
        when(repository.lockActiveOwnership(1L))
                .thenReturn(Optional.of(new DailyItemRepository.Ownership(OTHER)));

        assertForbidden(() -> service.edit(ACTOR, 1L, new DailyItemEditRequest("x", null)));
        assertForbidden(() -> service.delete(ACTOR, 1L));

        verify(repository, never()).lockActiveByIdAndOwner(anyLong(), anyLong());
        verify(repository, never()).flush();
    }

    @Test
    @DisplayName("不存在或已逻辑删除的事项返回 NOT_FOUND")
    void deletingMissingOrAlreadyDeletedItemReturnsNotFound() {
        when(repository.lockActiveOwnership(1L)).thenReturn(Optional.empty());

        assertNotFound(() -> service.delete(ACTOR, 1L));

        verify(repository, never()).lockActiveByIdAndOwner(anyLong(), anyLong());
        verify(repository, never()).flush();
    }

    @Test
    @DisplayName("只改内容时保留原开始时间与创建时间")
    void patchOnlyContentKeepsStartTime() {
        DailyItem item = item(1L, ACTOR, "old", START, PAST);
        when(repository.lockActiveOwnership(1L))
                .thenReturn(Optional.of(new DailyItemRepository.Ownership(ACTOR)));
        when(repository.lockActiveByIdAndOwner(1L, ACTOR)).thenReturn(Optional.of(item));

        DailyItemView view = service.edit(ACTOR, 1L, new DailyItemEditRequest("  new  ", null));

        assertEquals("new", view.content());
        assertEquals(START, view.startTime());
        assertEquals(PAST, item.getCreatedAt());
        assertEquals(FIXED, item.getUpdatedAt());
        assertEquals(ACTOR, item.getOwnerId());
        verify(repository).flush();
    }

    @Test
    @DisplayName("只改开始时刻到原结束时刻：相等边界允许，内容/归属/创建时间保持")
    void patchStartTimeToOriginalEndKeepsContentAndStaysInRange() {
        DailyItem item = item(1L, ACTOR, "old", START, PAST);
        item.setEndTime(NEW_START);
        when(repository.lockActiveOwnership(1L))
                .thenReturn(Optional.of(new DailyItemRepository.Ownership(ACTOR)));
        when(repository.lockActiveByIdAndOwner(1L, ACTOR)).thenReturn(Optional.of(item));

        DailyItemView view = service.edit(ACTOR, 1L, new DailyItemEditRequest(
                null, OffsetDateTime.ofInstant(NEW_START, ZoneOffset.UTC), null));

        assertEquals("old", view.content());
        assertEquals(NEW_START, view.startTime());
        assertEquals(NEW_START, view.endTime());
        assertEquals(PAST, item.getCreatedAt());
        assertEquals(FIXED, item.getUpdatedAt());
        assertEquals(ACTOR, item.getOwnerId());
        assertFalse(item.isDisabled());
        verify(repository).flush();
    }

    @Test
    @DisplayName("只改时间时保留原内容与创建时间")
    void patchOnlyStartTimeKeepsContent() {
        DailyItem item = item(1L, ACTOR, "old", START, PAST);
        when(repository.lockActiveOwnership(1L))
                .thenReturn(Optional.of(new DailyItemRepository.Ownership(ACTOR)));
        when(repository.lockActiveByIdAndOwner(1L, ACTOR)).thenReturn(Optional.of(item));

        DailyItemView view = service.edit(ACTOR, 1L, new DailyItemEditRequest(
                null, OffsetDateTime.ofInstant(NEW_START, ZoneOffset.ofHours(8)),
                OffsetDateTime.ofInstant(NEW_START, ZoneOffset.ofHours(8))));

        assertEquals("old", view.content());
        assertEquals(NEW_START, view.startTime());
        assertEquals(PAST, item.getCreatedAt());
        assertEquals(FIXED, item.getUpdatedAt());
        assertEquals(ACTOR, item.getOwnerId());
        assertFalse(item.isDisabled());
        verify(repository).flush();
    }

    @Test
    @DisplayName("只改结束时刻时保留原内容与开始时间")
    void patchOnlyEndTimeKeepsContentAndStart() {
        DailyItem item = item(1L, ACTOR, "old", START, PAST);
        when(repository.lockActiveOwnership(1L))
                .thenReturn(Optional.of(new DailyItemRepository.Ownership(ACTOR)));
        when(repository.lockActiveByIdAndOwner(1L, ACTOR)).thenReturn(Optional.of(item));

        OffsetDateTime end = OffsetDateTime.ofInstant(NEW_START, ZoneOffset.UTC);
        DailyItemView view = service.edit(ACTOR, 1L, new DailyItemEditRequest(null, null, end));

        assertEquals("old", view.content());
        assertEquals(START, view.startTime());
        assertEquals(NEW_START, view.endTime());
        assertEquals(PAST, item.getCreatedAt());
        assertEquals(FIXED, item.getUpdatedAt());
        assertFalse(item.isDisabled());
        verify(repository).flush();
    }

    @Test
    @DisplayName("空 PATCH 在 Service 防御性拒绝")
    void emptyPatchIsRejected() {
        assertValidation("request", () -> service.edit(
                ACTOR, 1L, new DailyItemEditRequest(null, null)));
        verifyNoInteractions(repository);
    }

    @Test
    @DisplayName("逻辑删除保留创建时间并刷新更新时间")
    void deleteMarksDisabledAndRefreshesUpdatedAt() {
        DailyItem item = item(1L, ACTOR, "old", START, PAST);
        when(repository.lockActiveOwnership(1L))
                .thenReturn(Optional.of(new DailyItemRepository.Ownership(ACTOR)));
        when(repository.lockActiveByIdAndOwner(1L, ACTOR)).thenReturn(Optional.of(item));

        service.delete(ACTOR, 1L);

        assertTrue(item.isDisabled());
        assertEquals(PAST, item.getCreatedAt());
        assertEquals(FIXED, item.getUpdatedAt());
        verify(repository).flush();
    }

    @Test
    @DisplayName("删除边界：0 与最大标识按不存在返回 NOT_FOUND，不读取可更新行")
    void deleteRejectsBoundaryIdsAsNotFound() {
        when(repository.lockActiveOwnership(0L)).thenReturn(Optional.empty());
        when(repository.lockActiveOwnership(Long.MAX_VALUE)).thenReturn(Optional.empty());

        assertNotFound(() -> service.delete(ACTOR, 0L));
        assertNotFound(() -> service.delete(ACTOR, Long.MAX_VALUE));

        verify(repository, never()).lockActiveByIdAndOwner(anyLong(), anyLong());
        verify(repository, never()).flush();
    }

    @Test
    @DisplayName("创建内容长度 1、2、100、199、200 个 UTF-16 单元有效，空白和 201 无效")
    void createContentLengthBoundary() {
        OffsetDateTime start = OffsetDateTime.ofInstant(START, ZoneOffset.UTC);
        assertValidation("content", () -> service.create(ACTOR, new DailyItemCreateRequest("   ", start)));
        assertValidation("content", () -> service.create(
                ACTOR, new DailyItemCreateRequest("a".repeat(201), start)));

        when(repository.save(any())).thenAnswer(invocation -> {
            DailyItem saved = invocation.getArgument(0);
            ReflectionTestUtils.setField(saved, "id", 12L);
            return saved;
        });
        verifyNoInteractions(repository);
        for (int length : new int[]{1, 2, 100, 199, 200}) {
            String content = "a".repeat(length);
            DailyItemView view = service.create(ACTOR, new DailyItemCreateRequest(content, start));
            assertEquals(content, view.content());
        }
        verify(repository, times(5)).save(any(DailyItem.class));
    }

    private static DailyItem item(long id, long owner, String content, Instant start, Instant createdAt) {
        DailyItem item = DailyItem.create(owner, content, start, createdAt);
        ReflectionTestUtils.setField(item, "id", id);
        return item;
    }

    private static void assertValidation(String field, Executable executable) {
        ApiException failure = assertThrows(ApiException.class, executable);
        assertEquals(ErrorCode.VALIDATION_FAILED, failure.getCode());
        assertTrue(failure.getFields().containsKey(field), "缺少字段 " + field);
    }

    private static void assertForbidden(Executable executable) {
        ApiException failure = assertThrows(ApiException.class, executable);
        assertEquals(ErrorCode.FORBIDDEN, failure.getCode());
    }

    private static void assertNotFound(Executable executable) {
        ApiException failure = assertThrows(ApiException.class, executable);
        assertEquals(ErrorCode.NOT_FOUND, failure.getCode());
    }
}
