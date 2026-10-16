package com.pandora.server.services;

import com.pandora.server.repositories.UserRepository;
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
 * 首个管理员的引导。
 *
 * <h2>为什么必须有这一环</h2>
 *
 * <p>规格把「账号由具备管理权限的人员建立」和「不提供本人自助注册」同时
 * 定死了。两条都对，但合起来会卡在第一天：<b>没有管理员，就没人能建立第一个
 * 管理员</b>。引导入口就是解开这个死结的地方 —— 它只认部署配置，不对外
 * 开放，也不构成自助注册。
 *
 * <h2>只在空库时动手</h2>
 *
 * <p>表里已有任何一条用户记录，它就不做任何事。否则每次重启都会拿配置里的
 * 口令覆盖既有账号 —— 那是个后门，不是引导。
 *
 * <p>配置缺失时不阻断启动，只留一条警告：本地开发与自动化测试都不该被这一项
 * 拦住。首登流程的具体形态见 QUESTIONS.md 的 H-4。
 */
@Component
public class BootstrapRunner implements ApplicationRunner {

    private static final Logger log = LoggerFactory.getLogger(BootstrapRunner.class);

    private final UserRepository userRepository;
    private final String username;
    private final String password;
    private final String realName;

    public BootstrapRunner(UserRepository userRepository,
                           @Value("${pandora.bootstrap-admin.username:}") String username,
                           @Value("${pandora.bootstrap-admin.password:}") String password,
                           @Value("${pandora.bootstrap-admin.real-name:管理员}") String realName) {
        this.userRepository = userRepository;
        this.username = username == null ? "" : username.trim();
        this.password = password == null ? "" : password;
        this.realName = realName == null || realName.isBlank() ? "管理员" : realName.trim();
    }

    @Override
    @Transactional
    public void run(ApplicationArguments args) {
        if (username.isEmpty() || password.isEmpty()) {
            log.warn("未配置引导管理员（pandora.bootstrap-admin.username / password）。"
                    + "库里没有管理员时，将无法建立第一个账号。");
            return;
        }
        if (userRepository.count() > 0) {
            return;
        }
        PasswordPolicy.requireAcceptable(password);
        if (userRepository.existsByUsername(username)) {
            return;
        }

        User admin = new User(username, realName, Position.ADMIN);
        // 明文经仓储的唯一入口散列；引导口令不打印、不写入任何日志。
        userRepository.saveWithPassword(admin, password);
        log.info("已按部署配置建立引导管理员：{}", username);
    }
}
