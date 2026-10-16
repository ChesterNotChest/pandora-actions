package com.pandora.server.services;

import com.pandora.server.repositories.*;
import com.pandora.server.requests.LoginResult;
import com.pandora.server.schema.*;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.SecureRandom;
import java.time.Clock;
import java.time.Instant;
import java.util.Arrays;
import java.util.Base64;
import java.util.HexFormat;

@Service
public class AuthService {
    private final UserRepository users;
    private final AuthSessionRepository sessions;
    private final LoginGuardRepository guards;
    private final AuthEventRepository events;
    private final PasswordCodec passwords;
    private final Clock clock;
    private final String dummyHash;
    private final int accountThreshold, sourceThreshold;
    private final long windowSeconds, blockSeconds, sessionSeconds;
    private final SecureRandom random = new SecureRandom();

    public AuthService(UserRepository users, AuthSessionRepository sessions, LoginGuardRepository guards,
                       AuthEventRepository events, PasswordCodec passwords, Clock clock,
                       @Value("${pandora.auth.account-threshold:5}") int accountThreshold,
                       @Value("${pandora.auth.source-threshold:20}") int sourceThreshold,
                       @Value("${pandora.auth.window-seconds:300}") long windowSeconds,
                       @Value("${pandora.auth.block-seconds:900}") long blockSeconds,
                       @Value("${pandora.auth.session-seconds:28800}") long sessionSeconds) {
        if (accountThreshold < 1 || sourceThreshold < 1 || windowSeconds < 1 || blockSeconds < 1
                || blockSeconds > 86400 || sessionSeconds < 1) throw new IllegalArgumentException("认证配置无效");
        this.users = users; this.sessions = sessions; this.guards = guards; this.events = events;
        this.passwords = passwords; this.clock = clock; this.accountThreshold = accountThreshold;
        this.sourceThreshold = sourceThreshold; this.windowSeconds = windowSeconds;
        this.blockSeconds = blockSeconds; this.sessionSeconds = sessionSeconds;
        char[] dummy = Base64.getEncoder().encodeToString(random.generateSeed(32)).toCharArray();
        this.dummyHash = passwords.encode(dummy); Arrays.fill(dummy, '\0');
    }

    /** 预期拒绝仍提交防护计数；持久化异常照常整体回滚。 */
    @Transactional(noRollbackFor = BusinessException.class)
    public LoginResult login(long userId, char[] raw, String source, boolean admin) {
        try {
        Instant now = clock.instant();
        events.save(new AuthEvent(now, source, "ATTEMPT"));
        String accountKey = digest("account:" + userId), sourceKey = digest("source:" + source);
        guards.ensure(accountKey, now); guards.ensure(sourceKey, now);
        LoginGuard account = guards.lock(accountKey), origin = guards.lock(sourceKey);
            if (account.blockedAt(now) || origin.blockedAt(now)) {
                events.save(new AuthEvent(now, source, "REJECTED"));
                throw new BusinessException("RATE_LIMITED", 429, "登录尝试暂不可用，请稍后重试");
            }
            User user = users.find(userId).orElse(null);
            boolean matched = passwords.matches(raw, user == null ? dummyHash : user.getPasswordHash());
            if (!matched || user == null || user.getStatus() != UserStatus.ACTIVE) {
                account.fail(now, accountThreshold, windowSeconds, blockSeconds);
                origin.fail(now, sourceThreshold, windowSeconds, blockSeconds);
                events.save(new AuthEvent(now, source, "FAILURE"));
                if (account.blockedAt(now) || origin.blockedAt(now))
                    events.save(new AuthEvent(now, source, "PROTECTION_TRIGGERED"));
                throw unauthenticated();
            }
            account.reset(now);
            users.upgradeIfNeeded(user, raw);
            if (admin && !PermissionEvaluator.canEnterAdmin(user.getRole())) {
                events.save(new AuthEvent(now, source, "ADMISSION_DENIED"));
                throw BusinessException.forbidden();
            }
            byte[] bytes = new byte[32]; random.nextBytes(bytes);
            String token = Base64.getUrlEncoder().withoutPadding().encodeToString(bytes);
            Instant expiresAt = now.plusSeconds(sessionSeconds);
            sessions.save(new AuthSession(digest(token), userId, expiresAt));
            events.save(new AuthEvent(now, source, "SUCCESS"));
            return new LoginResult(token, expiresAt, userId, user.getRole());
        } finally { Arrays.fill(raw, '\0'); }
    }

    @Transactional(readOnly = true)
    public User authenticate(String authorization, boolean admin) {
        AuthSession session = session(authorization);
        if (!session.validAt(clock.instant())) throw unauthenticated();
        User user = users.find(session.getUserId()).orElseThrow(AuthService::unauthenticated);
        if (user.getStatus() != UserStatus.ACTIVE) throw unauthenticated();
        if (admin && !PermissionEvaluator.canEnterAdmin(user.getRole())) throw BusinessException.forbidden();
        return user;
    }

    @Transactional
    public void logout(String authorization) { session(authorization).revoke(); }

    private AuthSession session(String authorization) {
        if (authorization == null || !authorization.matches("Bearer [A-Za-z0-9_-]{43}")) throw unauthenticated();
        return sessions.findById(digest(authorization.substring(7))).orElseThrow(AuthService::unauthenticated);
    }

    public static BusinessException unauthenticated() {
        return new BusinessException("UNAUTHENTICATED", 401, "身份验证失败，请重新登录");
    }
    public static String digest(String value) {
        try { return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256")
                .digest(value.getBytes(StandardCharsets.UTF_8))); }
        catch (java.security.NoSuchAlgorithmException ex) { throw new IllegalStateException("凭据处理不可用", ex); }
    }
}
