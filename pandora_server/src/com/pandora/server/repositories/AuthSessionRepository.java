package com.pandora.server.repositories;

import com.pandora.server.schema.AuthSession;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.Repository;
import org.springframework.data.repository.query.Param;

import java.util.Optional;

/**
 * 会话记录的数据访问。
 *
 * <p>只暴露签发、按摘要查找与撤销三类动作。没有列表读取，也没有「按用户
 * 读出全部令牌」的方法 —— 会话属于认证模块，业务模块不读它。
 */
public interface AuthSessionRepository extends Repository<AuthSession, String> {

    Optional<AuthSession> findById(String tokenDigest);

    AuthSession save(AuthSession session);

    /**
     * 撤销一枚凭据。已撤销的记录保持撤销，不会因重复调用恢复。
     *
     * @return 实际从「可用」变为「撤销」的行数
     */
    @Modifying
    @Query("update AuthSession s set s.revoked = true "
            + "where s.tokenDigest = :tokenDigest and s.revoked = false")
    int revoke(@Param("tokenDigest") String tokenDigest);

    /**
     * 撤销某用户的全部可用会话。改密、重置与停用都走这一条。
     *
     * @return 被撤销的会话数
     */
    @Modifying
    @Query("update AuthSession s set s.revoked = true "
            + "where s.userId = :userId and s.revoked = false")
    int revokeAllOf(@Param("userId") Long userId);
}
