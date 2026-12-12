package com.pandora.server.services.UserModule;

import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.schema.Position;
import com.pandora.server.schema.User;
import com.pandora.server.services.shared.BusinessException;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class AdminSetupService {
    @org.springframework.beans.factory.annotation.Autowired
    private com.pandora.server.services.shared.ConditionalReadRevisions revisions;
    private static final String SETUP_CODE = "yuyebuhuiting_012";

    private final JdbcTemplate jdbc;
    private final UserRepository users;
    private final LoginAttemptGuard guard;

    public AdminSetupService(JdbcTemplate jdbc, UserRepository users, LoginAttemptGuard guard) {
        this.jdbc = jdbc;
        this.users = users;
        this.guard = guard;
    }

    public boolean pending() {
        return Boolean.TRUE.equals(jdbc.queryForObject(
                "SELECT completed_at IS NULL FROM admin_setup WHERE id = 1", Boolean.class));
    }

    @Transactional
    public void register(Registration request, String source) {
        authorize(request.setupCode(), source);
        if (!lockPending()) throw BusinessException.conflict();

        String username = UserOperations.requireText(request.username(), "username", "登录名不能为空");
        if (username.codePointCount(0, username.length()) > 64 || username.codePoints().anyMatch(Character::isISOControl)) {
            throw BusinessException.invalid("username", "登录名最多 64 个字符，不能包含控制字符");
        }
        String name = UserOperations.requireName(request.realName());
        String email = UserOperations.validateEmail(request.email());
        String phone = UserOperations.validatePhone(request.phone());
        PasswordPolicy.requireAcceptable(request.password());
        if (users.existsByUsername(username)) throw BusinessException.conflict();

        jdbc.update("""
                UPDATE auth_session s JOIN app_user u ON u.user_id = s.user_id
                SET s.revoked = TRUE WHERE u.position_name = ? AND s.revoked = FALSE
                """, "管理员");
        jdbc.update("""
                UPDATE app_user SET position_name = ?, legacy_admin = FALSE
                WHERE position_name = ?
                """, "员工", "管理员");

        User administrator = new User(username, name, Position.ADMIN);
        administrator.setEmail(email);
        administrator.setPhone(phone);
        try {
            users.saveWithPassword(administrator, request.password());
        } catch (DataIntegrityViolationException conflict) {
            throw BusinessException.conflict();
        }
        jdbc.update("UPDATE admin_setup SET completed_at = UTC_TIMESTAMP(3) WHERE id = 1");
        if (revisions != null) revisions.mark(com.pandora.server.services.shared.ConditionalReadRevisions.Scope.AUTHORIZATION);
    }

    private boolean lockPending() {
        return Boolean.TRUE.equals(jdbc.queryForObject(
                "SELECT completed_at IS NULL FROM admin_setup WHERE id = 1 FOR UPDATE", Boolean.class));
    }

    private void authorize(String setupCode, String source) {
        String setupSource = "admin-setup:" + source;
        if (guard.guardFor(null, setupSource).isPresent()) {
            guard.recordRejected(null, setupSource);
            throw new BusinessException("RATE_LIMITED", 429, "尝试次数过多，请稍后再试");
        }
        if (!SETUP_CODE.equals(setupCode)) {
            guard.recordFailure(null, setupSource);
            throw new BusinessException("FORBIDDEN", 403, "管理员设置码不可用或不正确");
        }
    }

    public record Registration(String username, String realName, String password,
                               String email, String phone, String setupCode) {
        @Override
        public String toString() {
            return "AdminSetupRegistration[redacted]";
        }
    }
}
