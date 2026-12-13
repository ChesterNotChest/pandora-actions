package com.pandora.server.services.NotificationModule;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;

/**
 * 未启用推送时的空适配器：接受已被调度器隔离的调用，但不获取凭证、不发请求。
 *
 * <p>`pandora.push.emas.enabled=false`（缺省，含生产首次部署）时装配本实现；
 * 回滚只需关闭同一开关。
 */
public final class NoopNotificationPushAdapter implements NotificationPushPort {

    private static final Logger LOG = LoggerFactory.getLogger(NoopNotificationPushAdapter.class);

    @Override
    public void push(NotificationPushMessage message) {
        LOG.debug("EMAS push disabled; dropping notification {} for recipient {}",
                message.notificationId(), message.recipientUserId());
    }
}
