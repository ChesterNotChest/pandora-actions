package com.pandora.server.services.UserModule;

import com.pandora.server.services.UserService;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.stereotype.Component;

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
 *
 * <p>本 Runner 只保留配置绑定/标准化和 run 编排；configured 判定、空库判定、
 * 口令策略与唯一写入入口（含日志顺序）整块位于
 * {@link UserOperations#bootstrapAdmin}，经 {@link UserService#bootstrapAdmin}
 * 公共事务入口执行，事务语义不变。
 */
@Component
public class BootstrapAdminRunner implements ApplicationRunner {

    private final UserService userService;
    private final String username;
    private final String password;
    private final String realName;

    public BootstrapAdminRunner(
            UserService userService,
            @Value("${pandora.bootstrap-admin.username:}") String username,
            @Value("${pandora.bootstrap-admin.password:}") String password,
            @Value("${pandora.bootstrap-admin.real-name:管理员}") String realName) {
        this.userService = userService;
        this.username = username == null ? "" : username.trim();
        this.password = password == null ? "" : password;
        this.realName = realName == null || realName.isBlank() ? "管理员" : realName.trim();
    }

    @Override
    public void run(ApplicationArguments args) {
        userService.bootstrapAdmin(username, password, realName);
    }
}
