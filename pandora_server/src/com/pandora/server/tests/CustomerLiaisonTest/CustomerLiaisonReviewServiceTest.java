package com.pandora.server.tests.CustomerLiaisonTest;

import com.pandora.server.repositories.CustomerLiaisonRepository.CustomerLiaisonRepository;
import com.pandora.server.requests.CustomerDtos;
import com.pandora.server.requests.TaskReviewRequest.ReviewDecision;
import com.pandora.server.schema.Liaison;
import com.pandora.server.schema.LiaisonStatus;
import com.pandora.server.schema.Role;
import com.pandora.server.services.AdminAuditLogModule.AdminAuditRecorder;
import com.pandora.server.services.CustomerLiaisonService;
import com.pandora.server.services.CustomerModule.CustomerOperations;
import com.pandora.server.services.NotificationModule.NotificationOperations;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import com.pandora.server.services.shared.BusinessException;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.test.util.ReflectionTestUtils;

import java.time.Instant;
import java.util.Optional;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyLong;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

/**
 * 客户对接创建/审核的单元合同：免审查 fast-forward、员工待审、跨客户不审核、
 * 显式审核行锁复核与 after-commit 调度接线。
 */
public class CustomerLiaisonReviewServiceTest {

    private final CustomerOperations access = mock(CustomerOperations.class);
    private final CustomerLiaisonRepository liaisons = mock(CustomerLiaisonRepository.class);
    private final AdminAuditRecorder audit = mock(AdminAuditRecorder.class);
    private final NotificationOperations notifications = mock(NotificationOperations.class);
    private final CustomerLiaisonService service =
            new CustomerLiaisonService(access, liaisons, audit, notifications);
    private final Instant now = Instant.parse("2026-12-13T01:00:00Z");
    private final UserFact actor = new UserFact(7L, Role.FOUNDER);

    @BeforeEach
    void setUp() {
        when(liaisons.findAuthorName(anyLong())).thenReturn("王敏");
        when(liaisons.save(any(Liaison.class))).thenAnswer(invocation -> {
            Liaison saved = invocation.getArgument(0);
            if (saved.getId() == null) ReflectionTestUtils.setField(saved, "id", 11L);
            return saved;
        });
        when(notifications.now()).thenReturn(now);
    }

    @Test
    @DisplayName("statusVisibilityCountAndPageUseSamePredicate")
    void statusVisibilityCountAndPageUseSamePredicate() {
        when(access.viewAll(actor)).thenReturn(false);
        when(liaisons.countVisible(9L, 7L, false)).thenReturn(1L);
        Liaison approved = Liaison.approvedByFounder(9, 7, now, "正文", now);
        ReflectionTestUtils.setField(approved, "id", 51L);
        when(liaisons.findPageVisibleWithAuthorName(
                org.mockito.ArgumentMatchers.eq(9L), org.mockito.ArgumentMatchers.eq(7L),
                org.mockito.ArgumentMatchers.eq(false), any())).thenReturn(
                java.util.List.<Object[]>of(new Object[]{approved, "王敏"}));

        var page = service.page(actor, 9, 0, 20);
        assertEquals(1, page.total());
        assertEquals(1, page.items().size());
        verify(liaisons).countVisible(9L, 7L, false);
        verify(liaisons).findPageVisibleWithAuthorName(
                org.mockito.ArgumentMatchers.eq(9L), org.mockito.ArgumentMatchers.eq(7L),
                org.mockito.ArgumentMatchers.eq(false), any());
    }

    @Test
    @DisplayName("createByFounderSelfReviewApprovedImmediately")
    void createByFounderSelfReviewApprovedImmediately() {
        when(access.canManage(actor)).thenReturn(true);
        CustomerDtos.LiaisonItem item = service.create(actor, 9,
                new CustomerDtos.CustomerLiaisonCreateRequest(now.minusSeconds(60), "  正文  "));

        assertEquals(LiaisonStatus.APPROVED, item.status());
        assertEquals(7L, item.reviewerUserId());
        assertEquals(now, item.reviewedAt());
        assertNull(item.reviewComment());
        assertEquals("正文", item.content());
        verify(notifications, never()).customerLiaisonRequested(any(), anyLong());
        verify(audit).record(anyLong(), any(), anyLong(), any(), any());
    }

    @Test
    @DisplayName("createByNonFounderEntersPendingAndPublishesRequest")
    void createByNonFounderEntersPendingAndPublishesRequest() {
        when(access.canManage(actor)).thenReturn(false);
        CustomerDtos.LiaisonItem item = service.create(actor, 9,
                new CustomerDtos.CustomerLiaisonCreateRequest(now.minusSeconds(60), "员工正文"));

        assertEquals(LiaisonStatus.PENDING, item.status());
        assertNull(item.reviewerUserId());
        assertNull(item.reviewedAt());
        verify(notifications).customerLiaisonRequested(any(Liaison.class), org.mockito.ArgumentMatchers.eq(7L));
    }

    @Test
    @DisplayName("founderAcceptAndReject")
    void founderAcceptAndReject() {
        Liaison pending = Liaison.pending(9, 7, now.minusSeconds(120), "待审");
        ReflectionTestUtils.setField(pending, "id", 21L);
        when(liaisons.findByIdAndCustomerIdForUpdate(21L, 9L)).thenReturn(Optional.of(pending));

        CustomerDtos.LiaisonItem item = service.review(actor, 9, 21,
                new CustomerDtos.CustomerLiaisonReviewRequest(ReviewDecision.ACCEPT, " 通过 "));

        assertEquals(LiaisonStatus.APPROVED, item.status());
        assertEquals(7L, item.reviewerUserId());
        assertEquals(now, item.reviewedAt());
        assertEquals("通过", item.reviewComment());
        verify(notifications).customerLiaisonReviewed(pending, 7L, true, "通过");
        verify(audit).record(anyLong(), any(), anyLong(), any(), any());
    }

    @Test
    @DisplayName("nonFounderReviewIsRejectedAndAudited")
    void nonFounderReviewIsRejectedAndAudited() {
        org.mockito.Mockito.doThrow(BusinessException.forbidden())
                .when(access).requireManagement(actor);
        assertThrows(BusinessException.class, () -> service.review(actor, 9, 21,
                new CustomerDtos.CustomerLiaisonReviewRequest(ReviewDecision.ACCEPT, null)));
        verify(audit).failure(any(), any());
    }

    @Test
    @DisplayName("reviewCommentBlankBecomesNullAndTooLongRejected")
    void reviewCommentBlankBecomesNullAndTooLongRejected() {
        Liaison blank = Liaison.pending(9, 7, now.minusSeconds(120), "待审");
        ReflectionTestUtils.setField(blank, "id", 23L);
        when(liaisons.findByIdAndCustomerIdForUpdate(23L, 9L)).thenReturn(Optional.of(blank));
        CustomerDtos.LiaisonItem item = service.review(actor, 9, 23,
                new CustomerDtos.CustomerLiaisonReviewRequest(ReviewDecision.REJECT, "   "));
        assertEquals(LiaisonStatus.REJECTED, item.status());
        assertNull(item.reviewComment());

        Liaison tooLong = Liaison.pending(9, 7, now.minusSeconds(120), "待审2");
        ReflectionTestUtils.setField(tooLong, "id", 24L);
        when(liaisons.findByIdAndCustomerIdForUpdate(24L, 9L)).thenReturn(Optional.of(tooLong));
        assertThrows(RuntimeException.class, () -> service.review(actor, 9, 24,
                new CustomerDtos.CustomerLiaisonReviewRequest(ReviewDecision.ACCEPT,
                        "x".repeat(2001))));
    }

    @Test
    @DisplayName("reviewCrossCustomerLiaisonIdIsNotFound")
    void reviewCrossCustomerLiaisonIdIsNotFound() {
        when(liaisons.findByIdAndCustomerIdForUpdate(99L, 9)).thenReturn(Optional.empty());

        assertThrows(BusinessException.class, () -> service.review(actor, 9, 99,
                new CustomerDtos.CustomerLiaisonReviewRequest(ReviewDecision.ACCEPT, null)));
        verify(notifications, never()).customerLiaisonReviewed(any(), anyLong(), any(Boolean.class), any());
        verify(audit, never()).record(anyLong(), any(), anyLong(), any(), any());
    }

    @Test
    @DisplayName("founderSelfReviewCannotBeReviewedAgain")
    void founderSelfReviewCannotBeReviewedAgain() {
        Liaison approved = Liaison.approvedByFounder(9, 7, now.minusSeconds(120), "自建", now.minusSeconds(60));
        ReflectionTestUtils.setField(approved, "id", 22L);
        when(liaisons.findByIdAndCustomerIdForUpdate(22L, 9L)).thenReturn(Optional.of(approved));

        assertThrows(RuntimeException.class, () -> service.review(actor, 9, 22,
                new CustomerDtos.CustomerLiaisonReviewRequest(ReviewDecision.ACCEPT, null)));
        verify(notifications, never()).customerLiaisonReviewed(any(), anyLong(), any(Boolean.class), any());
    }

    @Test
    @DisplayName("singleReadCrossCustomerIsNotFound")
    void singleReadCrossCustomerIsNotFound() {
        when(liaisons.findByIdAndCustomerId(22L, 9L)).thenReturn(Optional.empty());
        assertThrows(BusinessException.class, () -> service.get(actor, 9, 22));
    }

    @Test
    @DisplayName("founderReadsAllStatuses")
    void founderReadsAllStatuses() {
        when(access.viewAll(actor)).thenReturn(true);
        Liaison approved = Liaison.approvedByFounder(9, 7, now, "正文", now);
        ReflectionTestUtils.setField(approved, "id", 31L);
        when(liaisons.findByIdAndCustomerId(31L, 9L)).thenReturn(Optional.of(approved));
        assertEquals(LiaisonStatus.APPROVED, service.get(actor, 9, 31).status());
    }
}
