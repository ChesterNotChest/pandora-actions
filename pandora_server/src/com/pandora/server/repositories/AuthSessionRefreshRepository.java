package com.pandora.server.repositories;

import com.pandora.server.schema.AuthSession;
import jakarta.persistence.LockModeType;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.Repository;
import org.springframework.data.repository.query.Param;

import java.util.Optional;

/**
 * 员工端长期刷新凭据的数据访问。
 *
 * <p>刷新凭据与访问凭据共用 {@code auth_session} 行，但只能按
 * {@code refresh_digest} 查找。它不参与普通访问凭据解析，也不提供用户维度
 * 的列表读取。
 */
public interface AuthSessionRefreshRepository extends Repository<AuthSession, String> {

    /**
     * 找到刷新凭据对应的最早访问记录，并锁定该行。
     *
     * <p>{@code issued_at} 可能同毫秒并列，因此再用 {@code token_digest} 作
     * 稳定的次序键；否则不同事务可能锁住不同行，削弱刷新与退出的串行化。
     * 返回行不一定是家族锚点，真正阻止撤销后复活的是紧随其后的
     * {@link #existsByRefreshDigestAndRevokedTrue(String)} 检查：同族任意一行
     * 已撤销，整个刷新凭据即不得再使用。
     */
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    Optional<AuthSession> findFirstByRefreshDigestOrderByIssuedAtAscTokenDigestAsc(
            String refreshDigest);

    /**
     * 该刷新凭据家族是否已有任一记录被撤销。
     *
     * <p>访问解析用它兜底：即使退出时的批量撤销漏掉并发刷新刚插入的行，
     * 只要家族锚点已撤销，该访问凭据也不得继续使用。
     */
    boolean existsByRefreshDigestAndRevokedTrue(String refreshDigest);

    /**
     * 撤销同一刷新凭据下的全部访问记录。
     *
     * <p>退出时即使只持有其中一枚访问凭据，也必须让整个长期会话失效；
     * 重复撤销不会恢复任何记录。
     *
     * @return 实际从「可用」变为「撤销」的行数
     */
    @Modifying
    @Query("update AuthSession s set s.revoked = true "
            + "where s.refreshDigest = :refreshDigest and s.revoked = false")
    int revokeFamily(@Param("refreshDigest") String refreshDigest);
}
