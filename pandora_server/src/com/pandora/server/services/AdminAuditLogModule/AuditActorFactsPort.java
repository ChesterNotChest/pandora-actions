package com.pandora.server.services.AdminAuditLogModule;

import java.util.Optional;

/**
 * 系统日志写入时读取操作者姓名/职位快照的窄接缝。
 *
 * <p>身份本身来自共享认证边界；本接缝只回答“该 user id 在写入这一刻的姓名与
 * 职位是什么”。生产实现读取用户表，测试可用内存事实替代。找不到用户时由调用方
 * 决定如何处理，不在此处伪造姓名。
 */
public interface AuditActorFactsPort {

    /** 操作者快照；职务取用户当前职位的中文名。 */
    record Snapshot(long userId, String name, String position) {
    }

    Optional<Snapshot> find(long userId);
}
