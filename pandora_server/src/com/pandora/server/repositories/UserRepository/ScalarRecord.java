package com.pandora.server.repositories.UserRepository;
import com.pandora.server.services.UserModule.UserFactsAdapter;


import com.pandora.server.schema.Position;

/**
 * 用户身份标量投影：只取标识与职位，绕过持久化上下文里可能仍存活的
 * 旧 {@code User} entity 快照。
 *
 * <p>由 {@code UserRepository.findFreshIdentity} 的 JPQL 构造表达式产出，
 * 供 {@code UserFactsAdapter.findFresh} 在取得用户行锁后复核创建人/操作者。
 */
public record ScalarRecord(Long id, Position position) {
}
