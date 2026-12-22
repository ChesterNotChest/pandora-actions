package com.pandora.server.tests.shared.messaging;

import com.pandora.server.services.shared.messaging.MessageDelivery;
import com.pandora.server.services.shared.messaging.MessageDelivery.SendResult;
import com.pandora.server.services.shared.messaging.MessageDelivery.Status;
import com.pandora.server.services.shared.messaging.MessageDeliveryProperties;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.util.List;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * Textbelt 公共短信能力的真实本机 HTTP 协议测试。
 */
public class TextbeltSmsDeliveryTest {

    @Test
    @DisplayName("sendsFormUrlEncodedWithPhoneMessageAndKey")
    void sendsFormUrlEncodedWithPhoneMessageAndKey() throws Exception {
        try (LocalTextbeltServer server = new LocalTextbeltServer()) {
            MessageDelivery delivery = delivery(server, "secret-key", 1000);
            String text = "合同到期提醒：张三 请联系";

            SendResult result = delivery.sendSms("13800138000", text);

            assertEquals(Status.ACCEPTED, result.status());
            assertFalse(result.detail().contains("secret-key"));
            List<LocalTextbeltServer.Request> requests = server.requests();
            assertEquals(1, requests.size());
            LocalTextbeltServer.Request request = requests.get(0);
            assertEquals("POST", request.method());
            assertEquals("/text", request.path());
            assertTrue(request.contentType().startsWith("application/x-www-form-urlencoded"));
            assertTrue(request.contentType().toUpperCase().contains("UTF-8"));
            assertEquals("+8613800138000", request.form().get("phone"));
            assertEquals(text, request.form().get("message"));
            assertEquals("secret-key", request.form().get("key"));
        }
    }

    @Test
    @DisplayName("normalizesChineseMobileAndPreservesInternationalNumber")
    void normalizesChineseMobileAndPreservesInternationalNumber() throws Exception {
        try (LocalTextbeltServer server = new LocalTextbeltServer()) {
            MessageDelivery delivery = delivery(server, "secret-key", 1000);

            delivery.sendSms("13800138000", "a");
            delivery.sendSms("8613800138000", "b");
            delivery.sendSms("+8613800138000", "c");
            delivery.sendSms("138-0013-8000", "d");
            delivery.sendSms("+14155550123", "e");

            List<LocalTextbeltServer.Request> requests = server.requests();
            assertEquals(5, requests.size());
            assertEquals("+8613800138000", requests.get(0).form().get("phone"));
            assertEquals("+8613800138000", requests.get(1).form().get("phone"));
            assertEquals("+8613800138000", requests.get(2).form().get("phone"));
            assertEquals("+8613800138000", requests.get(3).form().get("phone"));
            assertEquals("+14155550123", requests.get(4).form().get("phone"));

            int before = server.requestCount();
            for (String invalid : new String[]{"12345", "+0123456789", "1380013800a", null}) {
                SendResult result = delivery.sendSms(invalid, "正文");
                assertEquals(Status.FAILED, result.status());
            }
            assertEquals(before, server.requestCount());
        }
    }

    @Test
    @DisplayName("successFalseHttpErrorsMalformedJsonAndTimeoutReturnFailedWithoutRetry")
    void successFalseHttpErrorsMalformedJsonAndTimeoutReturnFailedWithoutRetry() throws Exception {
        try (LocalTextbeltServer server = new LocalTextbeltServer()) {
            MessageDelivery delivery = delivery(server, "secret-key", 500);

            server.setResponse(200,
                    "{\"success\":false,\"error\":\"Out of quota\",\"quotaRemaining\":0}");
            SendResult rejected = delivery.sendSms("13800138000", "提醒");
            assertEquals(Status.FAILED, rejected.status());
            assertTrue(rejected.detail().contains("Out of quota"));
            assertTrue(rejected.detail().contains("quotaRemaining=0"));
            assertFalse(rejected.detail().contains("secret-key"));
            assertEquals(1, server.requestCount());

            server.resetRequests();
            server.setResponse(500, "{\"success\":false,\"message\":\"provider unavailable\"}");
            SendResult httpError = delivery.sendSms("13800138000", "提醒");
            assertEquals(Status.FAILED, httpError.status());
            assertTrue(httpError.detail().contains("provider unavailable"));
            assertEquals(1, server.requestCount());

            server.resetRequests();
            server.setResponse(200, "{\"success\":");
            SendResult malformed = delivery.sendSms("13800138000", "提醒");
            assertEquals(Status.FAILED, malformed.status());
            assertEquals(1, server.requestCount());

            server.resetRequests();
            server.setDelayMs(1500);
            server.setResponse(200, "{\"success\":true}");
            long started = System.nanoTime();
            SendResult timedOut = delivery.sendSms("13800138000", "提醒");
            long elapsedMs = (System.nanoTime() - started) / 1_000_000;
            assertEquals(Status.FAILED, timedOut.status());
            assertEquals("request timed out", timedOut.detail());
            assertTrue(elapsedMs < 1200, "timeout must be bounded, elapsed=" + elapsedMs);
            assertEquals(1, server.requestCount());
        }
    }

    @Test
    @DisplayName("headersFirstThenDelayedBodyStillTimesOutBounded")
    void headersFirstThenDelayedBodyStillTimesOutBounded() throws Exception {
        try (LocalTextbeltServer server = new LocalTextbeltServer()) {
            MessageDelivery delivery = delivery(server, "secret-key", 500);
            server.setResponse(200, "{\"success\":true}");
            server.setBodyDelayMs(1500);

            long started = System.nanoTime();
            SendResult result = delivery.sendSms("13800138000", "提醒");
            long elapsedMs = (System.nanoTime() - started) / 1_000_000;

            assertEquals(Status.FAILED, result.status());
            assertEquals("request timed out", result.detail());
            assertTrue(elapsedMs < 1200, "body timeout must be bounded, elapsed=" + elapsedMs);
            assertEquals(1, server.requestCount());
        }
    }

    @Test
    @DisplayName("invalidPhoneOrContentReturnsFailedWithoutRequest")
    void invalidPhoneOrContentReturnsFailedWithoutRequest() throws Exception {
        try (LocalTextbeltServer server = new LocalTextbeltServer()) {
            MessageDelivery delivery = delivery(server, "secret-key", 1000);

            assertEquals(Status.FAILED, delivery.sendSms("bad", "正文").status());
            assertEquals(Status.FAILED, delivery.sendSms("13800138000", " ").status());
            assertEquals(Status.FAILED, delivery.sendSms(null, "正文").status());
            assertEquals(0, server.requestCount());
        }
    }

    private static MessageDelivery delivery(LocalTextbeltServer server, String apiKey,
                                            long requestTimeoutMs) {
        MessageDeliveryProperties properties = new MessageDeliveryProperties();
        properties.getTextbelt().setApiKey(apiKey);
        properties.getTextbelt().setConnectTimeoutMs(1000);
        properties.getTextbelt().setRequestTimeoutMs(requestTimeoutMs);
        return new MessageDelivery(properties, null, server.endpoint());
    }
}
