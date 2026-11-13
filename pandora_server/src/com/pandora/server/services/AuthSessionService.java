package com.pandora.server.services;

import com.pandora.server.repositories.AuthSessionRefreshRepository;
import com.pandora.server.repositories.AuthSessionRepository;
import com.pandora.server.schema.AuthChannel;
import com.pandora.server.schema.AuthSession;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Isolation;
import org.springframework.transaction.annotation.Transactional;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.security.SecureRandom;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.Base64;
import java.util.HexFormat;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.concurrent.ConcurrentHashMap;
import java.util.regex.Pattern;

/**
 * 会话凭据的签发、解析、刷新与撤销。
 *
 * <h2>不透明随机串 + 服务端登记</h2>
 *
 * <p>规格要求退出后服务端撤销凭据。自包含签名令牌在服务端不留痕，退出时无从
 * 撤销，因此这里签发 32 字节随机串，只把摘要写进 {@code auth_session}。
 * 令牌本身不携带身份，也不可从摘要还原。
 *
 * <h2>访问凭据与员工端长期刷新凭据</h2>
 *
 * <p>所有访问凭据都有确定的绝对到期时刻，解析时只做「现在是否早于它」的
 * 判断。员工端（{@link AuthChannel#FIELD}）登录时另发一枚不随时间到期的
 * 刷新凭据；访问凭据过期后，APP 用刷新凭据换取新的访问凭据，而不是重新输入
 * 密码。刷新凭据只在显式退出、改密、重置、停用等安全撤销时失效，因此从用户
 * 视角只有主动登出（及安全失效）才会结束登录。管理端（{@link AuthChannel#ADMIN}）
 * 没有刷新凭据，仍按签发时的绝对到期时刻失效。
 *
 * <p>刷新只签发新的访问记录，不改变刷新凭据本身，也不会让已撤销的会话恢复；
 * 退出时同一刷新凭据下的全部访问记录一并撤销。改造前签发、没有刷新摘要的
 * 历史会话不能刷新，过期后仍按未认证处理。
 */
@Service
public class AuthSessionService implements SessionRevocation {

    private static final int TOKEN_BYTES = 32;
    private static final Pattern TOKEN_PATTERN = Pattern.compile("[A-Za-z0-9_-]{43}");
    private static final String BEARER_PREFIX = "Bearer ";

    private final AuthSessionRepository sessions;
    private final AuthSessionRefreshRepository refreshes;
    private final Clock clock;
    private final Duration accessTtl;
    private final SecureRandom random = new SecureRandom();

    /**
     * 无刷新仓储时的进程内索引；只用于单元测试与手工构造，生产注入仓储后
     * 不读取这些映射。生产重启后长期会话必须由数据库恢复，不能依赖此索引。
     */
    private final Map<String, String> localRefreshAnchors = new ConcurrentHashMap<>();
    private final Map<String, Set<String>> localRefreshFamilies = new ConcurrentHashMap<>();

    /**
     * 生产构造器：刷新凭据查询由独立仓储提供。
     */
    @Autowired
    public AuthSessionService(
            AuthSessionRepository sessions,
            AuthSessionRefreshRepository refreshes,
            Clock clock,
            @Value("${pandora.auth.session-seconds:28800}") long sessionSeconds) {
        if (sessionSeconds <= 0) {
            throw new IllegalArgumentException("会话有效期必须为正数");
        }
        this.sessions = sessions;
        this.refreshes = refreshes;
        this.clock = clock;
        this.accessTtl = Duration.ofSeconds(sessionSeconds);
    }

    /**
     * 兼容既有单元测试与手工构造的构造器。
     *
     * <p>没有刷新仓储时，服务只在当前进程内维护刷新锚点与同族摘要索引，
     * 以便测试验证刷新/退出合同；进程重启后不保留，生产必须使用注入仓储
     * 的构造器。签发、解析、过期与撤销的判定口径与生产一致。
     */
    public AuthSessionService(
            AuthSessionRepository sessions,
            Clock clock,
            long sessionSeconds) {
        this(sessions, null, clock, sessionSeconds);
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
    @Transactional
    public IssuedSession issue(long userId, AuthChannel channel) {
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
        if (refreshDigest != null && refreshes == null) {
            localRefreshAnchors.put(refreshDigest, tokenDigest);
            localRefreshFamilies
                    .computeIfAbsent(refreshDigest, ignored -> ConcurrentHashMap.newKeySet())
                    .add(tokenDigest);
        }
        return new IssuedSession(token, refreshToken, session);
    }

    /**
     * 按 {@code Authorization} 头解析当前有效的访问凭据。
     *
     * <p>缺失、格式不对、不存在、已撤销与已过期一律返回空；调用方按未认证
     * 处理，不区分是哪一种。本方法只校验访问凭据，不刷新、不顺延。
     *
     * @param authorization 原始请求头
     */
    @Transactional(readOnly = true)
    public Optional<AuthSession> resolve(String authorization) {
        return rawToken(authorization)
                .map(AuthSessionService::digest)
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
        if (refreshes != null) {
            return refreshes.existsByRefreshDigestAndRevokedTrue(refreshDigest);
        }
        Set<String> family = localRefreshFamilies.get(refreshDigest);
        if (family == null) {
            return false;
        }
        for (String member : family) {
            Optional<AuthSession> stored = sessions.findById(member);
            if (stored.isPresent() && stored.get().isRevoked()) {
                return true;
            }
        }
        return false;
    }

    /**
     * 用员工端长期刷新凭据换取新的访问凭据。
     *
     * <p>刷新凭据必须存在、属于员工端且未撤销。旧访问记录不会被改成可用，
     * 也不会被顺延；刷新签发一条新的访问记录，登录状态本身延续。刷新凭据
     * 始终只以摘要查找，明文不落库。
     *
     * <p>本事务使用 {@code READ_COMMITTED}：家族撤销检查必须看到其他事务
     * 刚刚提交的撤销，不能沿用 REPEATABLE READ 的旧快照；否则并发退出后仍
     * 可能从快照里读到“未撤销”并签发新凭据。签发后的复查与访问解析的家族
     * 撤销检查共同兜底。
     *
     * @param authorization 携带刷新凭据的原始 {@code Authorization} 头
     * @return 新的访问凭据；刷新凭据无效时为空
     */
    @Transactional(isolation = Isolation.READ_COMMITTED)
    public Optional<IssuedSession> refresh(String authorization) {
        Optional<String> raw = rawToken(authorization);
        if (raw.isEmpty()) {
            return Optional.empty();
        }
        String refreshToken = raw.get();
        String refreshDigest = digest(refreshToken);
        if (familyRevoked(refreshDigest)) {
            return Optional.empty();
        }
        Optional<AuthSession> anchor = refreshes != null
                ? refreshes.findFirstByRefreshDigestOrderByIssuedAtAscTokenDigestAsc(
                        refreshDigest)
                : Optional.ofNullable(localRefreshAnchors.get(refreshDigest))
                        .flatMap(sessions::findById);
        return anchor
                .filter(previous -> previous.getChannel() == AuthChannel.FIELD)
                .filter(previous -> !previous.isRevoked())
                .filter(previous -> !familyRevoked(refreshDigest))
                .map(previous -> {
                    IssuedSession issued =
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

    private IssuedSession issueRefreshed(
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
        if (refreshes == null) {
            localRefreshFamilies
                    .computeIfAbsent(refreshDigest, ignored -> ConcurrentHashMap.newKeySet())
                    .add(nextDigest);
        }
        return new IssuedSession(nextToken, refreshToken, next);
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
    @Transactional
    public boolean revoke(String authorization) {
        Optional<String> digest = rawToken(authorization).map(AuthSessionService::digest);
        if (digest.isEmpty()) {
            return false;
        }
        Optional<AuthSession> current = sessions.findById(digest.get());
        if (current.isPresent() && current.get().getRefreshDigest() != null) {
            String refreshDigest = current.get().getRefreshDigest();
            if (refreshes != null) {
                if (refreshes.revokeFamily(refreshDigest) > 0) {
                    return true;
                }
            } else {
                Set<String> family = localRefreshFamilies.get(refreshDigest);
                if (family != null) {
                    boolean revoked = false;
                    for (String member : family) {
                        revoked |= sessions.revoke(member) > 0;
                    }
                    if (revoked) {
                        return true;
                    }
                }
            }
        }
        return sessions.revoke(digest.get()) > 0;
    }

    /**
     * 撤销某用户的全部可用会话。改密、重置与停用都经这一条；员工端的
     * 长期刷新凭据也随所在行一起撤销。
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

    private String newToken() {
        byte[] bytes = new byte[TOKEN_BYTES];
        random.nextBytes(bytes);
        return Base64.getUrlEncoder().withoutPadding().encodeToString(bytes);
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
     * @param token        明文访问令牌；不得写入日志
     * @param refreshToken 员工端明文刷新令牌；管理端为空；不得写入日志
     * @param session      已持久化的会话记录
     */
    public record IssuedSession(String token, String refreshToken, AuthSession session) {

        /** 两枚明文令牌都不得经默认 record {@code toString()} 进入日志。 */
        @Override
        public String toString() {
            return "IssuedSession(userId=" + (session == null ? null : session.getUserId())
                    + ", expiresAt=" + (session == null ? null : session.getExpiresAt())
                    + ", refreshable=" + (refreshToken != null)
                    + ", token=<redacted>, refreshToken=<redacted>)";
        }
    }
}
