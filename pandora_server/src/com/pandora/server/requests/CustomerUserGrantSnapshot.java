package com.pandora.server.requests;

/**
 * 客户授权关系的标量当前事实。
 *
 * <p>写入路径用它做锁后授权复核：构造投影不经过 JPA 实体一级缓存，配合
 * {@code PESSIMISTIC_WRITE} 又能读到等待锁期间已提交的撤销/重授事实。只承载
 * 判定所需的六项 bool，不携带客户资料或用户资料。
 */
public record CustomerUserGrantSnapshot(
        long relationId,
        long customerId,
        long userId,
        boolean canViewContact,
        boolean canViewAddress,
        boolean canViewNotes,
        boolean canViewMembership,
        boolean canViewActivityParticipationCount,
        boolean canViewNoWinCount) {
}
