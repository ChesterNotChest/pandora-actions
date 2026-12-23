package com.pandora.server.services.NotificationModule;

import com.pandora.server.schema.NotificationEventType;
import java.nio.charset.StandardCharsets;
import java.util.UUID;

/**
 * 一次系统通知推送请求：一个通知事件发给一名实际收件人。
 *
 * <p>`payload` 固定为 `<ownerUserId>:<notificationId>`，客户端只把它当作“进入既有详情的
 * 一次性指令”，不携带事件正文或收件规则。`idempotentToken` 对同一事件+收件人稳定，
 * 便于服务端在重试时复用同一去重键。
 *
 * <p>`eventType` 与已持久化的发起人/目标名称快照用于选择厂商模板，不从标题或正文反推。
 */
public record NotificationPushMessage(
        long notificationId,
        long recipientUserId,
        String title,
        String body,
        String payload,
        String idempotentToken,
        NotificationEventType eventType,
        String actorNameSnapshot,
        String targetNameSnapshot) {

    /** 与客户端渠道 id 一致；服务端 PushV2 的 `Notification.Android.ChannelId`。 */
    public static final String CHANNEL_ID = "work_updates";

    /** 厂商点击中转 Activity；与 AndroidManifest 中的辅助弹窗一致。 */
    public static final String VENDOR_CHANNEL_ACTIVITY =
            "com.pandora.actions.push.PushPopupActivity";

    public static NotificationPushMessage of(long notificationId, long recipientUserId,
                                             String title, String body) {
        return of(notificationId, recipientUserId, title, body, null, null, null);
    }

    public static NotificationPushMessage of(long notificationId, long recipientUserId,
                                             String title, String body,
                                             NotificationEventType eventType,
                                             String actorNameSnapshot,
                                             String targetNameSnapshot) {
        return new NotificationPushMessage(notificationId, recipientUserId, title, body,
                recipientUserId + ":" + notificationId, token(notificationId, recipientUserId),
                eventType, actorNameSnapshot, targetNameSnapshot);
    }

    /** 稳定 token：同一事件同一收件人重试时复用，36 位 UUID 形式。 */
    public static String token(long notificationId, long recipientUserId) {
        String seed = "pandora-notification:" + notificationId + ":" + recipientUserId;
        return UUID.nameUUIDFromBytes(seed.getBytes(StandardCharsets.UTF_8)).toString();
    }
}
