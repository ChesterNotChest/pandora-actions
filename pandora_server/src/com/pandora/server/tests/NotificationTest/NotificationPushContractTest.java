package com.pandora.server.tests.NotificationTest;

import com.aliyun.push20160801.models.PushV2Request;
import com.aliyun.push20160801.models.PushV2Response;
import com.aliyun.push20160801.models.PushV2ResponseBody;
import com.aliyun.tea.TeaException;
import com.pandora.server.services.NotificationModule.EmasNotificationPushAdapter;
import com.pandora.server.services.NotificationModule.EmasPushProperties;
import com.pandora.server.services.NotificationModule.NotificationPushMessage;
import ch.qos.logback.classic.Level;
import ch.qos.logback.classic.Logger;
import ch.qos.logback.classic.spi.ILoggingEvent;
import ch.qos.logback.core.read.ListAppender;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.slf4j.LoggerFactory;

import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

/**
 * 服务端 PushV2 字段映射与凭证来源合同。
 *
 * <p>`PushV2` 走结构化 `PushTask`（不是 V1 平铺参数），凭证只由
 * `EcsRamRoleCredentialProvider` 提供；同一事件同收件人重试复用同一 `IdempotentToken`。
 */
public class NotificationPushContractTest {

    private static PushV2Response ok() {
        PushV2Response response = new PushV2Response();
        response.setStatusCode(200);
        return response;
    }

    @Test
    @DisplayName("PushV2请求字段与EMAS合同一致")
    void PushV2请求字段与EMAS合同一致() throws Exception {
        com.aliyun.push20160801.Client client = mock(com.aliyun.push20160801.Client.class);
        when(client.pushV2(org.mockito.ArgumentMatchers.any())).thenReturn(ok());
        EmasNotificationPushAdapter adapter = new EmasNotificationPushAdapter(client, 123456L);

        adapter.push(NotificationPushMessage.of(101L, 7L, "任务标题", "任务正文"));

        ArgumentCaptor<PushV2Request> captor = ArgumentCaptor.forClass(PushV2Request.class);
        verify(client).pushV2(captor.capture());
        PushV2Request request = captor.getValue();

        assertEquals(123456L, request.getAppKey());
        assertEquals(NotificationPushMessage.token(101L, 7L), request.getIdempotentToken());
        assertNotNull(request.getPushTask());
        assertEquals("ACCOUNT", request.getPushTask().getTarget().getType());
        assertEquals("7", request.getPushTask().getTarget().getValue());
        assertEquals("ANDROID", request.getPushTask().getTarget().getPlatform());
        assertEquals("任务标题", request.getPushTask().getNotification().getTitle());
        assertEquals("任务正文", request.getPushTask().getNotification().getBody());
        assertEquals("work_updates", request.getPushTask().getNotification().getAndroid().getChannelId());
        assertEquals(Boolean.FALSE, request.getPushTask().getNotification().getAndroid().getTestMessage());
        assertEquals("com.pandora.actions.push.PushPopupActivity",
                request.getPushTask().getNotification().getAndroid().getVendorChannelActivity());
        assertEquals("{\"payload\":\"7:101\",\"notificationId\":\"101\",\"ownerUserId\":\"7\"}",
                request.getPushTask().getNotification().getAndroid().getExtParameters());

        PushV2Response rejected = new PushV2Response();
        rejected.setStatusCode(429);
        rejected.setBody(new PushV2ResponseBody().setRequestId("request-123"));
        when(client.pushV2(org.mockito.ArgumentMatchers.any())).thenReturn(rejected);
        Logger logger = (Logger) LoggerFactory.getLogger(EmasNotificationPushAdapter.class);
        ListAppender<ILoggingEvent> appender = new ListAppender<>();
        appender.start();
        logger.addAppender(appender);
        try {
            IllegalStateException failure = assertThrows(IllegalStateException.class,
                    () -> adapter.push(NotificationPushMessage.of(102L, 7L, "标题", "正文")));
            assertTrue(failure.getMessage().contains("request-123"));
            assertTrue(failure.getMessage().contains("HTTP_429"));
            assertTrue(appender.list.stream().anyMatch(event ->
                    event.getLevel() == Level.WARN
                            && event.getFormattedMessage().contains("notificationId=102")
                            && event.getFormattedMessage().contains("recipientUserId=7")
                            && event.getFormattedMessage().contains("requestId=request-123")
                            && event.getFormattedMessage().contains("errorCode=HTTP_429")));
        } finally {
            logger.detachAppender(appender);
            appender.stop();
        }
    }

    @Test
    @DisplayName("厂商测试通知保留账号目标并记录受理编号")
    void vendorTestNotificationKeepsAccountAndLogsAcceptance() throws Exception {
        com.aliyun.push20160801.Client client = mock(com.aliyun.push20160801.Client.class);
        PushV2Response response = ok();
        response.setBody(new PushV2ResponseBody().setRequestId("req-11").setMessageId("msg-22"));
        when(client.pushV2(org.mockito.ArgumentMatchers.any())).thenReturn(response);
        Logger logger = (Logger) LoggerFactory.getLogger(EmasNotificationPushAdapter.class);
        ListAppender<ILoggingEvent> appender = new ListAppender<>();
        appender.start();
        logger.addAppender(appender);
        try {
            new EmasNotificationPushAdapter(client, 123456L, true)
                    .push(NotificationPushMessage.of(104L, 7L, "通知标题", "通知正文"));
            ArgumentCaptor<PushV2Request> captor = ArgumentCaptor.forClass(PushV2Request.class);
            verify(client).pushV2(captor.capture());
            var task = captor.getValue().getPushTask();
            assertEquals("ACCOUNT", task.getTarget().getType());
            assertEquals("7", task.getTarget().getValue());
            assertEquals("ANDROID", task.getTarget().getPlatform());
            var android = task.getNotification().getAndroid();
            assertEquals(Boolean.TRUE, android.getTestMessage());
            assertEquals("work_updates", android.getChannelId());
            assertEquals(NotificationPushMessage.VENDOR_CHANNEL_ACTIVITY, android.getVendorChannelActivity());
            assertTrue(appender.list.stream().anyMatch(event ->
                    event.getLevel() == Level.INFO && event.getFormattedMessage().contains(
                            "notificationId=104 requestId=req-11 messageId=msg-22 testMessage=true")));
            assertFalse(appender.list.stream().map(ILoggingEvent::getFormattedMessage)
                    .anyMatch(line -> line.contains("通知标题") || line.contains("通知正文")));
        } finally {
            logger.detachAppender(appender);
            appender.stop();
        }
    }

    @Test
    @DisplayName("EMAS异常日志包含请求编号和错误码")
    void emasExceptionLogContainsRequestIdAndErrorCode() throws Exception {
        com.aliyun.push20160801.Client client = mock(com.aliyun.push20160801.Client.class);
        TeaException failure = mock(TeaException.class);
        when(failure.getData()).thenReturn(Map.of("RequestId", "request-456"));
        when(failure.getCode()).thenReturn("Forbidden");
        when(client.pushV2(org.mockito.ArgumentMatchers.any())).thenThrow(failure);
        EmasNotificationPushAdapter adapter = new EmasNotificationPushAdapter(client, 123456L);

        Logger logger = (Logger) LoggerFactory.getLogger(EmasNotificationPushAdapter.class);
        ListAppender<ILoggingEvent> appender = new ListAppender<>();
        appender.start();
        logger.addAppender(appender);
        try {
            IllegalStateException thrown = assertThrows(IllegalStateException.class,
                    () -> adapter.push(NotificationPushMessage.of(103L, 8L, "标题", "正文")));
            assertTrue(thrown.getMessage().contains("request-456"));
            assertTrue(thrown.getMessage().contains("Forbidden"));
            assertTrue(appender.list.stream().anyMatch(event ->
                    event.getLevel() == Level.WARN
                            && event.getFormattedMessage().contains("notificationId=103")
                            && event.getFormattedMessage().contains("recipientUserId=8")
                            && event.getFormattedMessage().contains("requestId=request-456")
                            && event.getFormattedMessage().contains("errorCode=Forbidden")));
        } finally {
            logger.detachAppender(appender);
            appender.stop();
        }
    }

    @Test
    @DisplayName("同一事件重试复用同一token")
    void 同一事件重试复用同一token() {
        NotificationPushMessage first = NotificationPushMessage.of(101L, 7L, "t", "b");
        NotificationPushMessage retry = NotificationPushMessage.of(101L, 7L, "t", "b");
        NotificationPushMessage other = NotificationPushMessage.of(101L, 8L, "t", "b");

        assertEquals(first.idempotentToken(), retry.idempotentToken());
        assertFalse(first.idempotentToken().equals(other.idempotentToken()));
        assertEquals(36, first.idempotentToken().length());
    }

    @Test
    @DisplayName("PushV2客户端使用ECSRamRoleCredentialProvider")
    void PushV2客户端使用ECSRamRoleCredentialProvider() throws Exception {
        String source = Files.readString(Path.of(
                "src/com/pandora/server/services/NotificationModule/EmasNotificationPushAdapter.java"));

        assertTrue(source.contains("EcsRamRoleCredentialProvider"),
                "凭证必须来自 ECS 实例 RAM 角色");
        assertTrue(source.contains("setCredential("),
                "客户端必须通过 Config.setCredential 注入凭证");
        assertFalse(source.contains("setAccessKeyId("),
                "不得回退到静态 AccessKey");
        assertFalse(source.contains("setAccessKeySecret("),
                "不得回退到静态 AccessKey");
    }

    @Test
    @DisplayName("配置绑定不含AccessKey字段")
    void 配置绑定不含AccessKey字段() {
        List<String> forbidden = List.of("accesskey", "secret", "securitytoken");
        for (var field : EmasPushProperties.class.getDeclaredFields()) {
            String name = field.getName().toLowerCase();
            for (String banned : forbidden) {
                assertFalse(name.contains(banned),
                        "配置绑定不得包含长期凭证字段: " + field.getName());
            }
        }
        for (var method : EmasPushProperties.class.getDeclaredMethods()) {
            String name = method.getName().toLowerCase();
            for (String banned : forbidden) {
                assertFalse(name.contains(banned),
                        "配置绑定不得暴露长期凭证入口: " + method.getName());
            }
        }
    }
}
