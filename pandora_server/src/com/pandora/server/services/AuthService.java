package com.pandora.server.services;

import com.pandora.server.repositories.UserRepository;
import com.pandora.server.schema.Position;
import com.pandora.server.schema.RecordStatus;
import com.pandora.server.schema.User;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.time.Instant;
import java.time.LocalDateTime;
import java.time.temporal.ChronoUnit;
import java.util.Base64;
import java.util.Optional;

/**
 * 认证。
 *
 * <p><b>规格只说了「账号由具备管理权限的内部人员建立，而非本人自助注册」，
 * 没规定登录方式。本类取的方案记在仓库根 QUESTIONS.md 的 Q-42。</b>
 *
 * <p>方案要点：
 * <ul>
 *   <li>凭据是<b>用户名 + 口令</b>，口令以 BCrypt 存储，任何地方都不落明文</li>
 *   <li>登录换取<b>不透明令牌</b>，形如 {@code <载荷>.<签名>}，载荷里带到期时刻，
 *       由 HMAC-SHA256 签名。服务端不存会话，重启不掉线</li>
 *   <li>首个管理员由环境变量注入、首次启动时创建 —— 这是一次<b>引导</b>，
 *       不是旁路：它的权限来自 {@code V3} 里管理员那 12 行矩阵，不来自本类</li>
 * </ul>
 *
 * <p>之所以不引 {@code spring-boot-starter-security}：那一整套过滤器链与默认
 * 登录页与本方案叠在一起只会互相打架，而这里真正需要的只是 BCrypt 一个类。
 */
@Service
public class AuthService {

    private static final Logger log = LoggerFactory.getLogger(AuthService.class);

    /** 令牌有效期。课程项目，取 7 天。 */
    private static final long TOKEN_TTL_HOURS = 24 * 7;

    private final UserRepository userRepository;
    private final BCryptPasswordEncoder encoder = new BCryptPasswordEncoder();

    private final byte[] secret;

    public AuthService(UserRepository userRepository,
                       @Value("${pandora.auth.secret:}") String configuredSecret) {
        this.userRepository = userRepository;
        if (configuredSecret == null || configuredSecret.isBlank()) {
            // 开发环境的缺省值。生产必须注入 —— 见 application-prod.yml 的注释。
            // 这里之所以不直接启动失败：本地跑起来不应该先被一个环境变量卡住。
            // 生产侧由配置层强制要求，见 pandora.auth.require-secret。
            this.secret = "pandora-dev-only-secret".getBytes(StandardCharsets.UTF_8);
            log.warn("未提供 pandora.auth.secret，正在使用开发缺省值。生产环境必须注入。");
        } else {
            this.secret = configuredSecret.getBytes(StandardCharsets.UTF_8);
        }
    }

    /** 登录成功返回令牌。失败一律是同一句话，不区分「用户名不存在」与「口令错」。 */
    @Transactional
    public String login(String username, String rawPassword) {
        Optional<User> found = userRepository.findByUsername(username);
        if (found.isEmpty() || !encoder.matches(rawPassword, found.get().getPasswordHash())) {
            throw ApiException.unauthorized("用户名或口令不正确");
        }
        User user = found.get();
        if (!user.getRecordStatus().isActive()) {
            throw ApiException.unauthorized("该账号已停用");
        }
        return issueToken(user.getId());
    }

    /** 令牌 → 用户。令牌无效、过期、签名不符、或用户已停用，一律返回空。 */
    @Transactional(readOnly = true)
    public Optional<User> resolve(String token) {
        if (token == null || token.isBlank()) {
            return Optional.empty();
        }
        int dot = token.lastIndexOf('.');
        if (dot <= 0) {
            return Optional.empty();
        }
        String payloadPart = token.substring(0, dot);
        String signaturePart = token.substring(dot + 1);

        String expected = sign(payloadPart);
        if (!MessageDigest.isEqual(expected.getBytes(StandardCharsets.UTF_8),
                signaturePart.getBytes(StandardCharsets.UTF_8))) {
            return Optional.empty();
        }

        String payload = new String(Base64.getUrlDecoder().decode(payloadPart), StandardCharsets.UTF_8);
        String[] parts = payload.split(":");
        if (parts.length != 2) {
            return Optional.empty();
        }
        long userId;
        long expiresAt;
        try {
            userId = Long.parseLong(parts[0]);
            expiresAt = Long.parseLong(parts[1]);
        } catch (NumberFormatException e) {
            return Optional.empty();
        }
        if (Instant.now().getEpochSecond() > expiresAt) {
            return Optional.empty();
        }
        return userRepository.findById(userId).filter(u -> u.getRecordStatus().isActive());
    }

    private String issueToken(Long userId) {
        long expiresAt = Instant.now().plus(TOKEN_TTL_HOURS, ChronoUnit.HOURS).getEpochSecond();
        String payload = userId + ":" + expiresAt;
        String encoded = Base64.getUrlEncoder().withoutPadding()
                .encodeToString(payload.getBytes(StandardCharsets.UTF_8));
        return encoded + "." + sign(encoded);
    }

    private String sign(String payloadPart) {
        try {
            Mac mac = Mac.getInstance("HmacSHA256");
            mac.init(new SecretKeySpec(secret, "HmacSHA256"));
            byte[] out = mac.doFinal(payloadPart.getBytes(StandardCharsets.UTF_8));
            return Base64.getUrlEncoder().withoutPadding().encodeToString(out);
        } catch (Exception e) {
            throw new IllegalStateException("令牌签名失败", e);
        }
    }

    /** 口令散列，供人员管理使用。 */
    public String encode(String rawPassword) {
        return encoder.encode(rawPassword);
    }

    /**
     * 引导首个管理员。
     *
     * <p>只在库中<b>没有</b>该用户名时创建。已存在则什么都不做 —— 因此
     * 重启与重跑都是幂等的，且不会覆盖后来在人员管理里改过的口令。
     *
     * <p>创建出来的管理员，其权限来自 {@code role_permission} 中「管理员」那 12 行，
     * 与本方法无关。本方法只是让系统有一个能登录进去建其他人的账号。
     */
    @Transactional
    public void bootstrapAdmin(String username, String rawPassword, String name) {
        if (username == null || username.isBlank() || rawPassword == null || rawPassword.isBlank()) {
            return;
        }
        if (userRepository.findByUsername(username).isPresent()) {
            return;
        }
        LocalDateTime now = LocalDateTime.now();
        User admin = new User();
        admin.setUsername(username);
        admin.setPasswordHash(encoder.encode(rawPassword));
        admin.setName(name == null || name.isBlank() ? username : name);
        admin.setPosition(Position.ADMIN);
        admin.setRecordStatus(RecordStatus.ACTIVE);
        admin.setCreatedAt(now);
        admin.setUpdatedAt(now);
        userRepository.save(admin);
        log.info("已创建引导管理员账号: {}", username);
    }
}
