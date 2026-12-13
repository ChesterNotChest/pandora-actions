package com.pandora.server.tests.CustomerLiaisonTest;

import com.pandora.server.schema.NotificationEventType;
import com.pandora.server.services.NotificationDeliveryCorrectionService;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.lang.reflect.Field;
import java.util.Set;

import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

/** 客户对接请求不进入任务开放请求修正范围。 */
public class CustomerLiaisonCorrectionScopeTest {

    @Test
    @DisplayName("customerLiaisonNotInTaskRequestRefreshScope")
    @SuppressWarnings("unchecked")
    void customerLiaisonNotInTaskRequestRefreshScope() throws Exception {
        Field field = NotificationDeliveryCorrectionService.class
                .getDeclaredField("REQUEST_TYPES");
        field.setAccessible(true);
        Set<NotificationEventType> types = (Set<NotificationEventType>) field.get(null);

        assertTrue(types.contains(NotificationEventType.TASK_REVIEW_REQUESTED));
        assertTrue(types.contains(NotificationEventType.TASK_CLOSE_REQUESTED));
        assertTrue(types.contains(NotificationEventType.TASK_HANDOVER_REQUESTED));
        assertFalse(types.contains(NotificationEventType.CUSTOMER_LIAISON_REQUESTED));
        assertFalse(types.contains(NotificationEventType.CUSTOMER_LIAISON_APPROVED));
        assertFalse(types.contains(NotificationEventType.CUSTOMER_LIAISON_REJECTED));
    }
}
