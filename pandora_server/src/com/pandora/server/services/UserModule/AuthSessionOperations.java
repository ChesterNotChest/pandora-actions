package com.pandora.server.services.UserModule;
import com.pandora.server.repositories.UserRepository.AuthSessionRepository;
import com.pandora.server.repositories.UserRepository.UserRepository;



import com.pandora.server.schema.AuthChannel;
import com.pandora.server.schema.AuthSession;
import com.pandora.server.services.AuthSessionService;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.security.SecureRandom;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.Base64;
import java.util.HexFormat;
import java.util.Optional;
import java.util.regex.Pattern;

/**
 * 会话凭据的签发、解析、刷新与撤销的业务实现。
 *
 * <p>原 {@code AuthSessionService} 实现整块搬入；公开门面
 * {@link com.pandora.server.services.AuthSessionService} 保留原入口、事务属性与
 * {@code IssuedSession} 等公开嵌套类型。生产 {@link SessionRevocation} 实现由本类
 * 提供（门面不再实现该接口，避免两个候选 Bean）。事务逐方法落在门面。
 */
@Component
public class AuthSessionOperations implements SessionRevocation {

    private static final int TOKEN_BYTES = 32;
    private static final Pattern TOKEN_PATTERN = Pattern.compile("[A-Za-z0-9_-]{43}");
    private static final String BEARER_PREFIX = "Bearer ";

    private final AuthSessionRepository sessions;
    private final Clock clock;
    private final Duration accessTtl;
    private final SecureRandom random = new SecureRandom();

    /**
     * 生产/单测构造器：访问与刷新凭据都由唯一 auth_session 仓储提供。
     */
    @Autowired
    public AuthSessionOperations(
            AuthSessionRepository sessions,
            Clock clock,
            @Value("${pandora.auth.session-seconds:28800}") long sessionSeconds) {
        if (sessionSeconds <= 0) {
            throw new IllegalArgumentException("会话有效期必须为正数");
        }
        this.sessions = sessions;
        this.clock = clock;
        this.accessTtl = Duration.ofSeconds(sessionSeconds);
    }

    /**
     * 签发一条新会话。
     *
     * <p>员工端额外生成一枚长期刷新凭据；管理端不生成。两者都只保存摘要，
     * 原文只在此刻交付一次。
     *
     * @param userId  持有者
     * @param channel 签发通道
     * @return 明文访问令牌、员工端刷新令牌与已持久化的会话记录
     */
    public AuthSessionService.IssuedSession issue(long userId, AuthChannel channel) {
        String token = newToken();
        String tokenDigest = digest(token);
        String refreshToken = channel == AuthChannel.FIELD ? newToken() : null;
        String refreshDigest = refreshToken == null ? null : digest(refreshToken);

        Instant now = Instant.now(clock);
        AuthSession session = new AuthSession(
                tokenDigest,
                userId,
                channel,
                now,
                now.plus(accessTtl),
                refreshDigest);
        sessions.save(session);
        return new AuthSessionService.IssuedSession(token, refreshToken, session);
    }

    /**
     * 按 {@code Authorization} 头解析当前有效的访问凭据。
     *
     * <p>缺失、格式不对、不存在、已撤销与已过期一律返回空；调用方按未认证
     * 处理，不区分是哪一种。本方法只校验访问凭据，不刷新、不顺延。
     *
     * @param authorization 原始请求头
     */
    public Optional<AuthSession> resolve(String authorization) {
        return rawToken(authorization)
                .map(AuthSessionOperations::digest)
                .flatMap(sessions::findById)
                .filter(session -> session.usableAt(Instant.now(clock)))
                .filter(this::familyNotRevoked);
    }

    /**
     * 长期会话的任一记录被撤销后，同族访问凭据都不得继续使用。
     *
     * <p>退出按刷新凭据批量撤销，并用家族锚点兜底并发刷新：刷新可能插入
     * 一条晚于批量更新的访问记录，但只要锚点已撤销，这里仍会拒绝它。
     */
    private boolean familyNotRevoked(AuthSession session) {
        if (session.getRefreshDigest() == null) {
            return true;
        }
        return !familyRevoked(session.getRefreshDigest());
    }

    /**
     * 同一刷新凭据下是否已有任意记录被撤销。
     *
     * <p>这是防“撤销后复活”的最终判据：即使退出/停用的批量更新漏掉并发
     * 刷新刚插入的行，只要家族中任何一行已撤销，刷新与后续访问都不能继续。
     */
    private boolean familyRevoked(String refreshDigest) {
        return sessions.existsByRefreshDigestAndRevokedTrue(refreshDigest);
    }

    /**
     * 用员工端长期刷新凭据换取新的访问凭据。
     *
     * <p>刷新凭据必须存在、属于员工端且未撤销。旧访问记录不会被改成可用，
     * 也不会被顺延；刷新签发一条新的访问记录，登录状态本身延续。刷新凭据
     * 始终只以摘要查找，明文不落库。
     *
     * <p>本事务使用 {@code READ_COMMITTED}（由门面代理事务保证）：家族撤销
     * 检查必须看到其他事务刚刚提交的撤销，不能沿用 REPEATABLE READ 的旧快照；
     * 否则并发退出后仍可能从快照里读到“未撤销”并签发新凭据。签发后的复查与
     * 访问解析的家族撤销检查共同兜底。
     *
     * @param authorization 携带刷新凭据的原始 {@code Authorization} 头
     * @return 新的访问凭据；刷新凭据无效时为空
     */
    public Optional<AuthSessionService.IssuedSession> refresh(String authorization) {
        Optional<String> raw = rawToken(authorization);
        if (raw.isEmpty()) {
            return Optional.empty();
        }
        String refreshToken = raw.get();
        String refreshDigest = digest(refreshToken);
        if (familyRevoked(refreshDigest)) {
            return Optional.empty();
        }
        Optional<AuthSession> anchor =
                sessions.findFirstByRefreshDigestOrderByIssuedAtAscTokenDigestAsc(refreshDigest);
        return anchor
                .filter(previous -> previous.getChannel() == AuthChannel.FIELD)
                .filter(previous -> !previous.isRevoked())
                .filter(previous -> !familyRevoked(refreshDigest))
                .map(previous -> {
                    AuthSessionService.IssuedSession issued =
                            issueRefreshed(previous, refreshToken, refreshDigest);
                    // 检查与签发之间若退出/停用已提交，撤回本次刚签发的
                    // 访问记录，绝不把撤销后的长期会话交给客户端。
                    if (familyRevoked(refreshDigest)) {
                        sessions.revoke(issued.session().getTokenDigest());
                        return null;
                    }
                    return issued;
                });
    }

    private AuthSessionService.IssuedSession issueRefreshed(
            AuthSession previous,
            String refreshToken,
            String refreshDigest) {
        Instant now = Instant.now(clock);
        String nextToken = newToken();
        String nextDigest = digest(nextToken);
        AuthSession next = new AuthSession(
                nextDigest,
                previous.getUserId(),
                AuthChannel.FIELD,
                now,
                now.plus(accessTtl),
                refreshDigest);
        sessions.save(next);
        return new AuthSessionService.IssuedSession(nextToken, refreshToken, next);
    }

    /**
     * 撤销当前凭据。幂等且单向。
     *
     * <p>如果当前访问凭据属于员工端长期会话，本次撤销覆盖同一刷新凭据下的
     * 全部访问记录，避免只退出一枚短期访问凭据而让长期会话继续刷新。
     *
     * @param authorization 原始请求头
     * @return 是否确实有可用记录被本次调用撤销
     */
    public boolean revoke(String authorization) {
        Optional<String> digest = rawToken(authorization).map(AuthSessionOperations::digest);
        if (digest.isEmpty()) {
            return false;
        }
        Optional<AuthSession> current = sessions.findById(digest.get());
        if (current.isPresent() && current.get().getRefreshDigest() != null) {
            String refreshDigest = current.get().getRefreshDigest();
            if (sessions.revokeFamily(refreshDigest) > 0) {
                return true;
            }
        }
        return sessions.revoke(digest.get()) > 0;
    }

    /**
     * 撤销某用户的全部可用会话。改密、重置与停用都经这一条；员工端的
     * 长期刷新凭据也随所在行一起撤销。
     */
    @Override
    public void revokeAllOf(long userId) {
        sessions.revokeAllOf(userId);
    }

    /**
     * 令牌摘要。只对摘要落库与比对，明文不留存。
     */
    public static String digest(String token) {
        try {
            byte[] bytes = MessageDigest.getInstance("SHA-256")
                    .digest(token.getBytes(StandardCharsets.UTF_8));
            return HexFormat.of().formatHex(bytes);
        } catch (NoSuchAlgorithmException impossible) {
            throw new IllegalStateException("SHA-256 不可用", impossible);
        }
    }

    private String newToken() {
        byte[] bytes = new byte[TOKEN_BYTES];
        random.nextBytes(bytes);
        return Base64.getUrlEncoder().withoutPadding().encodeToString(bytes);
    }

    public static Optional<String> rawToken(String authorization) {
        if (authorization == null) {
            return Optional.empty();
        }
        String value = authorization.trim();
        if (value.length() <= BEARER_PREFIX.length()
                || !value.regionMatches(true, 0, BEARER_PREFIX, 0, BEARER_PREFIX.length())) {
            return Optional.empty();
        }
        String token = value.substring(BEARER_PREFIX.length()).trim();
        return TOKEN_PATTERN.matcher(token).matches() ? Optional.of(token) : Optional.empty();
    }
}
