package com.pandora.server.services;

import com.pandora.server.repositories.UserRepository;
import com.pandora.server.requests.AuthDtos;
import com.pandora.server.requests.UserDtos;
import com.pandora.server.schema.Position;
import com.pandora.server.schema.User;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Duration;
import java.util.Optional;

/**
 * 认证与凭据管理：登录、退出、本人改密、管理员重置。
 *
 * <h2>登录失败对外只有一种样子</h2>
 *
 * <p>账号不存在、口令错误、账号已停用 —— 三种输入产生<b>同一个 code、同一个
 * HTTP 状态、同一句文案</b>，并且<b>都走一次 BCrypt 比对</b>。少了后面这半
 * 句，前面那半句就白做：报文一样，但「不存在」那条路径快得多，用响应时间
 * 就能把账号枚举出来。
 *
 * <h2>防护在凭据之前</h2>
 *
 * <p>先问防护、再比对凭据。反过来的话，攻击者只要持有任意一个正确口令，
 * 就能穿过防护继续试探别的账号。
 *
 * <p>被防护挡下的尝试同样计入失败计数 —— 否则一直撞就能把窗口一直续在
 * 「还没到阈值」的状态里。
 */
@Service
public class AuthService {

    private final UserRepository userRepository;
    private final SessionRegistry sessionRegistry;
    private final LoginAttemptGuard loginAttemptGuard;
    private final PermissionService permissionService;
    private final AuthMetrics authMetrics;

    public AuthService(UserRepository userRepository,
                       SessionRegistry sessionRegistry,
                       LoginAttemptGuard loginAttemptGuard,
                       PermissionService permissionService,
                       AuthMetrics authMetrics) {
        this.userRepository = userRepository;
        this.sessionRegistry = sessionRegistry;
        this.loginAttemptGuard = loginAttemptGuard;
        this.permissionService = permissionService;
        this.authMetrics = authMetrics;
    }

    /**
     * 员工端登录。
     *
     * @param username 登录名
     * @param password 口令明文
     * @param source   来源标识
     * @return 会话凭据与当前身份
     */
    public AuthDtos.LoginResult login(String username, String password, String source) {
        return authenticate(username, password, source, SessionRegistry.Channel.FIELD);
    }

    /**
     * 管理端登录：凭据校验通过后再做职位准入。
     *
     * <p>顺序是规格明写的：<b>准入只在校验之后</b>。凭据不过就返回统一的
     * 凭据失败结果，绝不提前进入准入判定 —— 否则「准入拒绝」与「凭据错误」
     * 的差别本身就成了一条账号探测通道。凭据通过但职位不够时返回
     * {@code FORBIDDEN}，不改写成凭据失败。
     *
     * @param username 登录名
     * @param password 口令明文
     * @param source   来源标识
     * @return 管理端通道的会话凭据与当前身份
     */
    public AuthDtos.LoginResult loginAdminConsole(String username, String password, String source) {
        return authenticate(username, password, source, SessionRegistry.Channel.ADMIN);
    }

    private AuthDtos.LoginResult authenticate(String username, String password, String source,
                                              SessionRegistry.Channel channel) {
        Optional<Duration> guarded = loginAttemptGuard.guardFor(username, source);
        if (guarded.isPresent()) {
            authMetrics.record(AuthMetrics.Event.REJECTED, source, username, guarded.get());
            loginAttemptGuard.recordRejected(username, source);
            throw ApiException.rateLimited("尝试过于频繁，请稍后再试");
        }

        authMetrics.record(AuthMetrics.Event.ATTEMPT, source, username, null);

        User user = userRepository.findByUsername(normalize(username)).orElse(null);
        if (user == null) {
            // 走一次等价比对：让「不存在」这条路径的耗时与真实比对相当。
            userRepository.passwordMatchesUnknown(password);
            throw fail(source, username);
        }
        if (!userRepository.passwordMatches(user, password) || !user.isActive()) {
            // 口令错误与账号停用合并处理：两种情况的可观测结果必须一致。
            throw fail(source, username);
        }

        if (userRepository.passwordNeedsUpgrade(user)) {
            // 提高工作因子后的一次性重算：用的是本次登录提供的明文。
            user = userRepository.saveWithPassword(user, password);
        }

        if (channel == SessionRegistry.Channel.ADMIN && !permissionService.mayEnterAdminConsole(user)) {
            // 凭据是对的，只是职位不在管理端准入名单里。这不是凭据失败。
            throw ApiException.forbidden("没有进入管理端的权限");
        }

        loginAttemptGuard.recordSuccess(username);
        SessionRegistry.Session session = sessionRegistry.issue(user.getId(), channel);
        return new AuthDtos.LoginResult(session.token(), session.expiresAt(), toCurrentUser(user));
    }

    /**
     * 退出当前会话。
     *
     * <p>撤销是服务端动作，客户端删掉本地令牌只是它自己那一半。
     * 重复调用只会重复标记同一状态，不会把凭据退活。
     *
     * @param token 凭据串
     * @param source 来源标识
     */
    public void logout(String token, String source) {
        sessionRegistry.revoke(token);
        authMetrics.record(AuthMetrics.Event.LOGOUT, source, null, null);
    }

    /**
     * 本人修改自己的密码。
     *
     * <p>必须核验当前口令：<b>仅凭持有的会话凭据不足以为改密作证</b>。
     * 当前口令核验失败按登录失败的同一条合同处理（统一结果 + 频控），
     * 否则改密接口就成了绕过登录频控的口令爆破入口。
     *
     * @param actor           已认证的操作者（即目标账号本身）
     * @param currentPassword 当前口令
     * @param newPassword     新口令
     * @param source          来源标识
     */
    @Transactional
    public void changeOwnPassword(User actor, String currentPassword, String newPassword, String source) {
        Optional<Duration> guarded = loginAttemptGuard.guardFor(actor.getUsername(), source);
        if (guarded.isPresent()) {
            authMetrics.record(AuthMetrics.Event.REJECTED, source, actor.getUsername(), guarded.get());
            loginAttemptGuard.recordRejected(actor.getUsername(), source);
            throw ApiException.rateLimited("尝试过于频繁，请稍后再试");
        }

        authMetrics.record(AuthMetrics.Event.ATTEMPT, source, actor.getUsername(), null);

        if (!userRepository.passwordMatches(actor, currentPassword)) {
            throw fail(source, actor.getUsername());
        }
        PasswordPolicy.requireAcceptable(newPassword);

        // 不经手散列：明文交给仓储的唯一入口。
        userRepository.saveWithPassword(actor, newPassword);
        authMetrics.record(AuthMetrics.Event.PASSWORD_CHANGED, source, actor.getUsername(), null);
    }

    /**
     * 管理员重置他人密码。
     *
     * <p>这是一次<b>独立的授权动作</b>，不是资料编辑的一部分：资料编辑
     * 请求里带的任何密码值都不会被采纳，重置只走这个方法。
     *
     * <p>成功后撤销目标账号的全部会话：管理员接管账号后，老口令留下的
     * 会话没有理由继续通行。新口令在本次响应里交付一次，之后不可读出。
     *
     * @param actor        操作者
     * @param targetUserId 目标用户
     * @return 一次性交付的新口令
     */
    @Transactional
    public UserDtos.InitialPasswordDelivered resetPassword(User actor, Long targetUserId) {
        requireAdministrator(actor, "只有管理员可以重置他人密码");
        User target = userRepository.findById(targetUserId)
                .orElseThrow(() -> ApiException.notFound("目标用户不存在"));

        String newPassword = PasswordPolicy.generateInitial();
        userRepository.saveWithPassword(target, newPassword);
        sessionRegistry.revokeAllOf(target.getId());
        authMetrics.record(AuthMetrics.Event.PASSWORD_RESET, null, target.getUsername(), null);

        return new UserDtos.InitialPasswordDelivered(target.getId(), target.getUsername(), newPassword);
    }

    /**
     * 按凭据取当前用户。
     *
     * @param token 凭据串
     * @return 已认证的身份与通道
     * @throws ApiException 凭据无效、已撤销、已过期，或对应账号已不可用
     */
    public AuthenticatedUser requireAuthenticated(String token) {
        SessionRegistry.Session session = sessionRegistry.resolve(token)
                .orElseThrow(ApiException::unauthenticated);
        User user = userRepository.findById(session.userId())
                .filter(User::isActive)
                .orElseThrow(ApiException::unauthenticated);
        return new AuthenticatedUser(user, session);
    }

    /**
     * 已认证的身份与它的通道。
     *
     * @param user    用户实体
     * @param session 会话记录
     */
    public record AuthenticatedUser(User user, SessionRegistry.Session session) {

        /** 本次请求是否来自管理端通道。 */
        public boolean fromAdminConsole() {
            return session.channel() == SessionRegistry.Channel.ADMIN;
        }

        /** 对外身份形状。 */
        public AuthDtos.CurrentUser toCurrentUser() {
            return AuthService.toCurrentUser(user);
        }
    }

    /**
     * 要求操作者是管理员。
     *
     * <p>「管理员」是职位这等值，不是「有某个权限」—— 人员增删与重置口令
     * 两根线都以它为门槛，故单独收在一处。
     *
     * @param actor   操作者
     * @param message 拦截文案
     * @throws ApiException 不是管理员时抛出 {@code FORBIDDEN}
     */
    public static void requireAdministrator(User actor, String message) {
        if (actor == null || actor.getPosition() != Position.ADMIN) {
            throw ApiException.forbidden(message);
        }
    }

    private static String normalize(String username) {
        return username == null ? "" : username.trim();
    }

    private static AuthDtos.CurrentUser toCurrentUser(User user) {
        return new AuthDtos.CurrentUser(
                user.getId(),
                user.getUsername(),
                user.getRealName(),
                user.getPosition() == null ? null : user.getPosition().label());
    }

    /**
     * 记一次失败，并给出统一结果。
     *
     * <p>返回异常而不是就地抛出，是为了让调用点写成 {@code throw fail(...)}：
     * 控制流在语法上就到此为止，后面的代码不会在「账号不存在」时带着空引用
     * 继续往下走。
     */
    private ApiException fail(String source, String username) {
        authMetrics.record(AuthMetrics.Event.FAILURE, source, username, null);
        loginAttemptGuard.recordFailure(username, source);
        return ApiException.unauthenticated();
    }
}
