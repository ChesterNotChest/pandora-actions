package com.pandora.server.services.NotificationModule;

import com.aliyun.credentials.Client;
import com.aliyun.credentials.provider.EcsRamRoleCredentialProvider;
import com.aliyun.push20160801.models.PushTask;
import com.aliyun.push20160801.models.PushV2Request;
import com.aliyun.push20160801.models.PushV2Response;
import com.aliyun.tea.TeaException;
import com.aliyun.teaopenapi.models.Config;
import com.fasterxml.jackson.core.JsonProcessingException;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.pandora.server.schema.NotificationEventType;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;

import java.util.LinkedHashMap;
import java.util.Map;

/**
 * EMAS PushV2 适配器：结构化 `PushTask` + 顶层 `IdempotentToken`，不使用 V1 平铺参数。
 *
 * <p>字段映射：
 * <ul>
 *   <li>`Target.Type=ACCOUNT`、`Target.Value=<userId>`、`Target.Platform=ANDROID`</li>
 *   <li>`Notification.Title/Body` 复用应用内通知文案</li>
 *   <li>`Notification.Android.ChannelId=work_updates`</li>
 *   <li>`Notification.Android.VendorChannelActivity=com.pandora.actions.push.PushPopupActivity`</li>
 *   <li>`Notification.Android.ExtParameters={"payload":"&lt;ownerUserId&gt;:&lt;notificationId&gt;"}`</li>
 *   <li>`Notification.Android.Options.Vivo.TemplateId/TemplateParams`：按事件类型选择的厂商模板</li>
 * </ul>
 *
 * <p>凭证：`EcsRamRoleCredentialProvider` → `credentials.Client` → `Config.setCredential`。
 * 客户端构造不访问网络，元数据/角色不可用时在调用阶段失败并按 best-effort 记录，
 * 不回退静态 AccessKey。
 */
public class EmasNotificationPushAdapter implements NotificationPushPort {

    private static final Logger LOG = LoggerFactory.getLogger(EmasNotificationPushAdapter.class);
    private static final ObjectMapper JSON = new ObjectMapper();
    private static final String DEFAULT_ACTOR_NAME = "Pandora";

    private final com.aliyun.push20160801.Client client;
    private final long appKey;
    private final boolean testMessage;
    private final String approvalTemplateId;
    private final String noticeTemplateId;

    /** 直接注入已装配的 PushV2 客户端（测试与联调用）。 */
    public EmasNotificationPushAdapter(com.aliyun.push20160801.Client client, long appKey) {
        this(client, appKey, false);
    }

    public EmasNotificationPushAdapter(com.aliyun.push20160801.Client client, long appKey, boolean testMessage) {
        this(client, appKey, testMessage, "", "");
    }

    public EmasNotificationPushAdapter(com.aliyun.push20160801.Client client, long appKey, boolean testMessage,
                                       String approvalTemplateId, String noticeTemplateId) {
        this.client = client;
        this.appKey = appKey;
        this.testMessage = testMessage;
        this.approvalTemplateId = cleanTemplateId(approvalTemplateId);
        this.noticeTemplateId = cleanTemplateId(noticeTemplateId);
    }

    /** 用 ECS RAM 角色凭证装配 PushV2 客户端；构造过程不发起网络请求。 */
    public static EmasNotificationPushAdapter create(EmasPushProperties properties) {
        properties.requireStatic();
        Client credentials = credentialsClient(properties);
        Config config = new Config()
                .setCredential(credentials)
                .setEndpoint(properties.getEndpoint().trim())
                .setRegionId(properties.getRegionId().trim())
                .setConnectTimeout(properties.getConnectTimeoutMs())
                .setReadTimeout(properties.getRequestTimeoutMs());
        try {
            return new EmasNotificationPushAdapter(
                    new com.aliyun.push20160801.Client(config), properties.appKeyValue(), properties.isTestMessage(),
                    properties.getApprovalTemplateId(), properties.getNoticeTemplateId());
        } catch (Exception failure) {
            throw new IllegalStateException("EMAS PushV2 客户端装配失败", failure);
        }
    }

    private static Client credentialsClient(EmasPushProperties properties) {
        EcsRamRoleCredentialProvider provider = EcsRamRoleCredentialProvider.builder()
                .roleName(properties.getRoleName().trim())
                .connectionTimeout(properties.getConnectTimeoutMs())
                .readTimeout(properties.getRequestTimeoutMs())
                .build();
        return new Client(provider);
    }

    @Override
    public void push(NotificationPushMessage message) {
        PushTask.PushTaskNotificationAndroid android = new PushTask.PushTaskNotificationAndroid()
                .setTestMessage(testMessage)
                .setChannelId(NotificationPushMessage.CHANNEL_ID)
                .setVendorChannelActivity(NotificationPushMessage.VENDOR_CHANNEL_ACTIVITY)
                .setExtParameters(extParameters(message));
        PushTask.PushTaskNotificationAndroidOptions options = androidOptions(message);
        if (options != null) {
            android.setOptions(options);
        }
        PushTask task = new PushTask()
                .setTarget(new PushTask.PushTaskTarget()
                        .setType("ACCOUNT")
                        .setValue(String.valueOf(message.recipientUserId()))
                        .setPlatform("ANDROID"))
                .setNotification(new PushTask.PushTaskNotification()
                        .setTitle(message.title())
                        .setBody(message.body())
                        .setAndroid(android));
        PushV2Request request = new PushV2Request()
                .setAppKey(appKey)
                .setIdempotentToken(message.idempotentToken())
                .setPushTask(task);
        PushV2Response response;
        try {
            response = client.pushV2(request);
        } catch (Exception failure) {
            String requestId = requestId(failure);
            String errorCode = errorCode(failure);
            LOG.warn("EMAS PushV2 调用失败，notificationId={} recipientUserId={} requestId={} errorCode={}",
                    message.notificationId(), message.recipientUserId(), requestId, errorCode);
            throw new IllegalStateException(
                    "EMAS PushV2 调用失败，requestId=" + requestId + ", errorCode=" + errorCode, failure);
        }
        if (response == null || response.getStatusCode() == null || response.getStatusCode() != 200) {
            String requestId = responseRequestId(response);
            String errorCode = response == null || response.getStatusCode() == null
                    ? "EMPTY_RESPONSE" : "HTTP_" + response.getStatusCode();
            LOG.warn("EMAS PushV2 非成功响应，notificationId={} recipientUserId={} requestId={} errorCode={}",
                    message.notificationId(), message.recipientUserId(), requestId, errorCode);
            throw new IllegalStateException(
                    "EMAS PushV2 返回非成功状态，requestId=" + requestId + ", errorCode=" + errorCode);
        }
        LOG.info("EMAS PushV2 已受理 notificationId={} requestId={} messageId={} testMessage={}",
                message.notificationId(), responseRequestId(response),
                response.getBody() == null ? null : response.getBody().getMessageId(), testMessage);
    }

    private static String responseRequestId(PushV2Response response) {
        if (response == null) return null;
        if (response.getBody() != null && response.getBody().getRequestId() != null) {
            return response.getBody().getRequestId();
        }
        if (response.getHeaders() == null) return null;
        return response.getHeaders().entrySet().stream()
                .filter(entry -> "x-acs-request-id".equalsIgnoreCase(entry.getKey()))
                .map(Map.Entry::getValue)
                .findFirst().orElse(null);
    }

    private static String requestId(Throwable failure) {
        for (Throwable current = failure; current != null; current = current.getCause()) {
            if (current instanceof TeaException tea && tea.getData() != null) {
                Object value = tea.getData().entrySet().stream()
                        .filter(entry -> "requestid".equalsIgnoreCase(entry.getKey()))
                        .map(Map.Entry::getValue)
                        .findFirst().orElse(null);
                if (value != null) return String.valueOf(value);
            }
        }
        return null;
    }

    private static String errorCode(Throwable failure) {
        for (Throwable current = failure; current != null; current = current.getCause()) {
            if (current instanceof TeaException tea) {
                if (tea.getCode() != null && !tea.getCode().isBlank()) return tea.getCode();
                if (tea.getStatusCode() != null) return "HTTP_" + tea.getStatusCode();
            }
        }
        return failure.getClass().getSimpleName();
    }

    /**
     * 按事件类型选择 vivo 模板；模板 ID 为空或事件类型缺失时返回 null，保留原请求。
     * 审批模板仅用于任务审核/验收/交接/客户对接审批请求，其余事件使用告知模板。
     */
    private PushTask.PushTaskNotificationAndroidOptions androidOptions(NotificationPushMessage message) {
        NotificationEventType eventType = message.eventType();
        if (eventType == null) {
            return null;
        }
        boolean approval = switch (eventType) {
            case TASK_REVIEW_REQUESTED, TASK_CLOSE_REQUESTED, TASK_HANDOVER_REQUESTED,
                 CUSTOMER_LIAISON_REQUESTED -> true;
            default -> false;
        };
        if (approval) {
            if (approvalTemplateId.isEmpty()) {
                return null;
            }
            Map<String, String> parameters = new LinkedHashMap<>();
            parameters.put("keywords1", approvalItemType(eventType));
            parameters.put("keywords2", actorName(message.actorNameSnapshot()));
            parameters.put("keywords3", message.targetNameSnapshot() == null ? "" : message.targetNameSnapshot());
            return templateOptions(approvalTemplateId, parameters);
        }
        if (noticeTemplateId.isEmpty()) {
            return null;
        }
        Map<String, String> parameters = new LinkedHashMap<>();
        parameters.put("keywords1", actorName(message.actorNameSnapshot()));
        return templateOptions(noticeTemplateId, parameters);
    }

    private static String approvalItemType(NotificationEventType eventType) {
        return switch (eventType) {
            case TASK_REVIEW_REQUESTED -> "任务";
            case TASK_CLOSE_REQUESTED -> "验收";
            case TASK_HANDOVER_REQUESTED -> "交接";
            case CUSTOMER_LIAISON_REQUESTED -> "客户对接";
            default -> throw new IllegalArgumentException("非审批事件: " + eventType);
        };
    }

    private static String actorName(String snapshot) {
        return snapshot == null || snapshot.isBlank() ? DEFAULT_ACTOR_NAME : snapshot;
    }

    private static String cleanTemplateId(String templateId) {
        return templateId == null ? "" : templateId.trim();
    }

    private static PushTask.PushTaskNotificationAndroidOptions templateOptions(
            String templateId, Map<String, String> parameters) {
        final String templateParams;
        try {
            templateParams = JSON.writeValueAsString(parameters);
        } catch (JsonProcessingException failure) {
            throw new IllegalStateException("EMAS TemplateParams 序列化失败", failure);
        }
        return new PushTask.PushTaskNotificationAndroidOptions()
                .setVivo(new PushTask.PushTaskNotificationAndroidOptionsVivo()
                        .setTemplateId(templateId)
                        .setTemplateParams(templateParams));
    }

    /**
     * `ExtParameters` 由 Jackson 序列化：`payload` 是唯一权威，另带同源
     * notificationId/ownerUserId 便于排查，客户端不依赖后两者。
     */
    static String extParameters(NotificationPushMessage message) {
        Map<String, String> parameters = new LinkedHashMap<>();
        parameters.put("payload", message.payload());
        parameters.put("notificationId", String.valueOf(message.notificationId()));
        parameters.put("ownerUserId", String.valueOf(message.recipientUserId()));
        try {
            return JSON.writeValueAsString(parameters);
        } catch (JsonProcessingException failure) {
            throw new IllegalStateException("EMAS ExtParameters 序列化失败", failure);
        }
    }
}
