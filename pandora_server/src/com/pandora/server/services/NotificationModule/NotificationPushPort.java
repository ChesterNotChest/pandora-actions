package com.pandora.server.services.NotificationModule;

/**
 * 系统通知推送出口（best-effort）。
 *
 * <p>实现只负责把一条 {@link NotificationPushMessage} 交给 provider；调用方
 * （{@link NotificationPushScheduler}）保证它只在业务事务提交后执行，并隔离每个收件人的异常。
 * 该端口<b>不</b>写数据库、不改通知事件/收件关系/已读状态，也不产生重试队列。
 */
public interface NotificationPushPort {

    /**
     * 推送一条系统通知。
     *
     * @throws RuntimeException provider 不可用、超时或返回错误；调用方只记录，不回滚业务。
     */
    void push(NotificationPushMessage message);
}
