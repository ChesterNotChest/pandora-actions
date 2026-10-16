package com.pandora.server.services;

import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

import java.security.SecureRandom;
import java.time.Clock;
import java.time.Duration;
import java.time.LocalDateTime;
import java.util.Base64;
import java.util.Optional;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.ConcurrentMap;

/**
 * 会话凭据的服务端登记表：签发、解析、撤销。
 *
 * <h2>为什么不是无状态签名令牌</h2>
 *
 * <p>规格要求「退出 SHALL 由服务端撤销当前会话凭据…SHALL NOT 以客户端清除
 * 本地状态作为唯一效果」。自包含的签名令牌在服务端不留痕，<b>退出时无从
 * 撤销</b> —— 签出去就收不回来。故这里用不透明随机串 + 服务端登记：
 * 令牌本身不携带任何可解读的信息，能不能用完全取决于登记表。
 *
 * <h2>撤销是单向的</h2>
 *
 * <p>撤销把记录标成失效而<b>不删除</b>：再次调用退出只会重复标记同一状态，
 * 不会把凭据「退活」。凭据一旦失效，直到绝对到期都不会恢复。
 *
 * <h2>存储位置</h2>
 *
 * <p>登记表在进程内 —— 见 design.md D2：部署形态是单一容器，重启掉线可
 * 接受，也不新增一张数据表。将来要支撑多实例时，把本类换成同形状的仓储
 * 实现即可，调用方不变。
 */
@Component
public class SessionRegistry {

    /** 凭据签发通道。管理端通道的请求要额外过职位准入。 */
    public enum Channel {
        /** 员工端。 */
        FIELD,
        /** 管理端。 */
        ADMIN
    }

    /**
     * 一条会话。
     *
     * @param token     不透明凭据串
     * @param userId    持有者
     * @param channel   签发通道
     * @param issuedAt  签发时刻
     * @param expiresAt 绝对到期时刻
     * @param revoked   是否已被撤销（单向，撤销后不再复原）
     */
    public record Session(
            String token,
            Long userId,
            Channel channel,
            LocalDateTime issuedAt,
            LocalDateTime expiresAt,
            boolean revoked
    ) {

        /** 当前是否可用：未撤销且未到期。 */
        public boolean usable(LocalDateTime now) {
            return !revoked && now.isBefore(expiresAt);
        }
    }

    private static final int TOKEN_BYTES = 32;

    private final ConcurrentMap<String, Session> sessions = new ConcurrentHashMap<>();
    private final SecureRandom random = new SecureRandom();
    private final Clock clock;

    /**
     * 绝对有效期。
     *
     * <p>由部署配置给，不由调用方或客户端指定。
     */
    private final Duration absoluteTtl;

    @Autowired
    public SessionRegistry(@Value("${pandora.session.absolute-ttl-hours:168}") long absoluteTtlHours) {
        this(Clock.systemDefaultZone(), absoluteTtlHours);
    }

    /**
     * 指定时间源的构造器。
     *
     * <p>公开是<b>有意</b>的：测试要验证「过期凭据被拒」，不能真等上七天；
     * 将来若把登记表换成持久化实现，也需要传入带时区约定的时钟。
     *
     * @param clock            时间源
     * @param absoluteTtlHours 绝对有效期小时数
     */
    public SessionRegistry(Clock clock, long absoluteTtlHours) {
        if (absoluteTtlHours <= 0) {
            throw new IllegalStateException("会话绝对有效期必须为正数，当前配置：" + absoluteTtlHours);
        }
        this.clock = clock;
        this.absoluteTtl = Duration.ofHours(absoluteTtlHours);
    }

    /**
     * 签发一条新会话。
     *
     * @param userId  持有者
     * @param channel 通道
     * @return 已登记的新会话
     */
    public Session issue(Long userId, Channel channel) {
        purgeExpired();
        LocalDateTime now = LocalDateTime.now(clock);
        Session session = new Session(newToken(), userId, channel, now, now.plus(absoluteTtl), false);
        sessions.put(session.token(), session);
        return session;
    }

    /**
     * 解析一枚凭据。
     *
     * <p>已撤销、已过期、格式不对、压根不存在 —— 一律返回空，
     * 调用方按未认证处理。<b>不区分</b>是哪一种，因为对客户端而言
     * 它们本就该是同一种结果。
     *
     * @param token 凭据串
     */
    public Optional<Session> resolve(String token) {
        if (token == null || token.isBlank()) {
            return Optional.empty();
        }
        Session session = sessions.get(token);
        if (session == null) {
            return Optional.empty();
        }
        if (!session.usable(LocalDateTime.now(clock))) {
            return Optional.empty();
        }
        return Optional.of(session);
    }

    /**
     * 撤销一枚凭据。
     *
     * <p>幂等且单向：对已撤销的凭据再次调用，结果是「仍然撤销」。
     * 不存在或已过期的凭据视为已不可用，同样算撤销成功。
     *
     * @param token 凭据串
     * @return 撤销后该凭据是否不可用（恒为 {@code true}）
     */
    public boolean revoke(String token) {
        if (token == null || token.isBlank()) {
            return true;
        }
        sessions.computeIfPresent(token, (key, session) -> new Session(
                session.token(), session.userId(), session.channel(),
                session.issuedAt(), session.expiresAt(), true));
        return true;
    }

    /**
     * 撤销某用户的全部会话。
     *
     * <p>口令被重置后旧凭据不该继续通行 —— 重置是管理员对账号的接管动作，
     * 老口令的会话没有理由留着。
     *
     * @param userId 用户 id
     */
    public void revokeAllOf(Long userId) {
        if (userId == null) {
            return;
        }
        sessions.replaceAll((key, session) -> session.userId().equals(userId)
                ? new Session(session.token(), session.userId(), session.channel(),
                        session.issuedAt(), session.expiresAt(), true)
                : session);
    }

    /** 当前登记在册的会话数，供观测与测试。 */
    public int size() {
        return sessions.size();
    }

    private String newToken() {
        byte[] bytes = new byte[TOKEN_BYTES];
        random.nextBytes(bytes);
        return Base64.getUrlEncoder().withoutPadding().encodeToString(bytes);
    }

    /** 清掉已过期的登记项，避免登记表随运行时间无限增长。 */
    private void purgeExpired() {
        LocalDateTime now = LocalDateTime.now(clock);
        sessions.entrySet().removeIf(entry -> !now.isBefore(entry.getValue().expiresAt()));
    }
}
