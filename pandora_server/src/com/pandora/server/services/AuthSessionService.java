package com.pandora.server.services;

import com.pandora.server.repositories.AuthSessionRepository;
import com.pandora.server.schema.AuthChannel;
import com.pandora.server.schema.AuthSession;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.security.SecureRandom;
import java.time.Clock;
import java.time.Duration;
import java.time.LocalDateTime;
import java.util.Base64;
import java.util.HexFormat;
import java.util.Optional;
import java.util.regex.Pattern;

/**
 * 会话凭据的签发、解析与撤销。
 *
 * <h2>不透明随机串 + 服务端登记</h2>
 *
 * <p>规格要求退出后服务端撤销凭据。自包含签名令牌在服务端不留痕，退出时无从
 * 撤销，因此这里签发 32 字节随机串，只把摘要写进 {@code auth_session}。
 * 令牌本身不携带身份，也不可从摘要还原。
 *
 * <h2>绝对有效期</h2>
 *
 * <p>到期时刻在签发时固定，解析时只做「现在是否早于它」的判断。任何后续
 * 请求都不会延长它。
 */
@Service
public class AuthSessionService implements SessionRevocation {

    private static final int TOKEN_BYTES = 32;
    private static final Pattern TOKEN_PATTERN = Pattern.compile("[A-Za-z0-9_-]{43}");
    private static final String BEARER_PREFIX = "Bearer ";

    private final AuthSessionRepository sessions;
    private final Clock clock;
    private final Duration absoluteTtl;
    private final SecureRandom random = new SecureRandom();

    public AuthSessionService(
            AuthSessionRepository sessions,
            Clock clock,
            @Value("${pandora.auth.session-seconds:28800}") long sessionSeconds) {
        if (sessionSeconds <= 0) {
            throw new IllegalArgumentException("会话有效期必须为正数");
        }
        this.sessions = sessions;
        this.clock = clock;
        this.absoluteTtl = Duration.ofSeconds(sessionSeconds);
    }

    /**
     * 签发一条新会话。
     *
     * @param userId  持有者
     * @param channel 签发通道
     * @return 明文令牌与已持久化的会话记录；明文只在此刻交付一次
     */
    @Transactional
    public IssuedSession issue(long userId, AuthChannel channel) {
        byte[] bytes = new byte[TOKEN_BYTES];
        random.nextBytes(bytes);
        String token = Base64.getUrlEncoder().withoutPadding().encodeToString(bytes);

        LocalDateTime now = LocalDateTime.now(clock);
        AuthSession session = new AuthSession(
                digest(token), userId, channel, now, now.plus(absoluteTtl));
        sessions.save(session);
        return new IssuedSession(token, session);
    }

    /**
     * 按 {@code Authorization} 头解析当前有效的会话。
     *
     * <p>缺失、格式不对、不存在、已撤销与已过期一律返回空；调用方按未认证
     * 处理，不区分是哪一种。
     *
     * @param authorization 原始请求头
     */
    @Transactional(readOnly = true)
    public Optional<AuthSession> resolve(String authorization) {
        return rawToken(authorization)
                .map(AuthSessionService::digest)
                .flatMap(sessions::findById)
                .filter(session -> session.usableAt(LocalDateTime.now(clock)));
    }

    /**
     * 撤销当前凭据。幂等且单向。
     *
     * @param authorization 原始请求头
     * @return 是否确实有一条可用会话被本次调用撤销
     */
    @Transactional
    public boolean revoke(String authorization) {
        return rawToken(authorization)
                .map(AuthSessionService::digest)
                .map(digest -> sessions.revoke(digest) > 0)
                .orElse(false);
    }

    /**
     * 撤销某用户的全部可用会话。改密、重置与停用都经这一条。
     */
    @Override
    @Transactional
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

    static Optional<String> rawToken(String authorization) {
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

    /**
     * 一次签发的内部结果。
     *
     * @param token   明文令牌；不得写入日志
     * @param session 已持久化的会话记录
     */
    public record IssuedSession(String token, AuthSession session) {

        /** 明文令牌不得经默认 record {@code toString()} 进入日志。 */
        @Override
        public String toString() {
            return "IssuedSession(userId=" + (session == null ? null : session.getUserId())
                    + ", expiresAt=" + (session == null ? null : session.getExpiresAt())
                    + ", token=<redacted>)";
        }
    }
}
