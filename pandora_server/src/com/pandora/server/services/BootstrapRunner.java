package com.pandora.server.services;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.stereotype.Component;

/**
 * 启动引导 —— 只做一件事：确保系统里有一个能登录的账号。
 *
 * <p>为什么需要它：{@code scope-boundaries} 定死了「账号由具备管理权限的内部
 * 人员建立，而非本人自助注册」。于是第一个管理员<b>不可能</b>由系统里的谁创建
 * 出来 —— 鸡生蛋。引导账号由环境变量注入，是这件事唯一自洽的解法。
 *
 * <p>它<b>不是旁路</b>：引导出来的账号在数据上与其它账号没有区别，权限照样
 * 来自 {@code role_permission} 里「管理员」那 12 行，照样过认证与矩阵判定。
 * 它只是把「第一个账号从哪来」这个循环的起点挪到了配置上。
 *
 * <p>幂等：用户名已存在就什么都不做，因此重启、重跑、改口令都不会被覆盖。
 */
@Component
public class BootstrapRunner implements ApplicationRunner {

    private static final Logger log = LoggerFactory.getLogger(BootstrapRunner.class);

    private final AuthService authService;
    private final String adminUsername;
    private final String adminPassword;
    private final String adminName;

    public BootstrapRunner(AuthService authService,
                           @Value("${pandora.bootstrap-admin.username:}") String adminUsername,
                           @Value("${pandora.bootstrap-admin.password:}") String adminPassword,
                           @Value("${pandora.bootstrap-admin.name:}") String adminName) {
        this.authService = authService;
        this.adminUsername = adminUsername;
        this.adminPassword = adminPassword;
        this.adminName = adminName;
    }

    @Override
    public void run(ApplicationArguments args) {
        if (adminUsername == null || adminUsername.isBlank()) {
            log.info("未配置引导管理员（pandora.bootstrap-admin.username），跳过。");
            return;
        }
        authService.bootstrapAdmin(adminUsername, adminPassword, adminName);
    }
}
