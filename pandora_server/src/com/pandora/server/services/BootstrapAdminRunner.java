package com.pandora.server.services;


import com.pandora.server.services.UserModule.PasswordPolicy;
import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.schema.Position;
import com.pandora.server.schema.User;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

/**
 * 首个管理员的部署期引导。
 *
 * <p>规格同时定死了「账号由具备管理权限的人员建立」与「不提供本人自助注册」。
 * 两条合起来会卡在第一天：没有管理员就没人能建立第一个管理员。这里只认
 * 部署配置 {@code pandora.bootstrap-admin.*}，不对外提供接口，也不构成自助注册。
 *
 * <p><b>只在空库时动作</b>：表里已有任何用户就跳过，避免每次重启拿配置口令
 * 覆盖既有账号。配置不完整或口令不合规时启动失败，避免生产静默地没有管理员；
 * 未配置时只记一条警告，本地开发与自动化测试不被拦住。日志不输出口令。
 */
@Component
public class BootstrapAdminRunner implements ApplicationRunner {

    private static final Logger log = LoggerFactory.getLogger(BootstrapAdminRunner.class);

    private final UserRepository users;
    private final String username;
    private final String password;
    private final String realName;

    public BootstrapAdminRunner(
            UserRepository users,
            @Value("${pandora.bootstrap-admin.username:}") String username,
            @Value("${pandora.bootstrap-admin.password:}") String password,
            @Value("${pandora.bootstrap-admin.real-name:管理员}") String realName) {
        this.users = users;
        this.username = username == null ? "" : username.trim();
        this.password = password == null ? "" : password;
        this.realName = realName == null || realName.isBlank() ? "管理员" : realName.trim();
    }

    @Override
    @Transactional
    public void run(ApplicationArguments args) {
        boolean configured = !username.isEmpty() || !password.isEmpty();
        if (!configured) {
            log.warn("未配置引导管理员（pandora.bootstrap-admin.username/password）。"
                    + "空库时将没有第一个可登录账号。");
            return;
        }
        if (username.isEmpty() || password.isEmpty()) {
            throw new IllegalStateException(
                    "引导管理员配置不完整：username 与 password 必须同时提供");
        }
        if (users.count() > 0) {
            return;
        }
        try {
            PasswordPolicy.requireAcceptable(password);
        } catch (BusinessException invalid) {
            // 不把配置里的口令写进异常或日志。
            throw new IllegalStateException("引导管理员口令不符合口令策略");
        }

        User admin = new User(username, realName, Position.ADMIN);
        // 明文经仓储的唯一入口散列；引导口令不打印、不写入日志。
        users.saveWithPassword(admin, password);
        log.info("已按部署配置建立引导管理员：{}", username);
    }
}
