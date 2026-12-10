package com.pandora.server.controller;

import com.pandora.server.PandoraServerApplication;
import com.pandora.server.schema.Role;
import com.pandora.server.services.TaskService;
import com.pandora.server.tests.TaskTest.TaskFixture;
import com.pandora.server.tests.shared.ModuleTestConfiguration;
import java.util.UUID;
import org.springframework.boot.WebApplicationType;
import org.springframework.boot.builder.SpringApplicationBuilder;
import org.springframework.jdbc.core.JdbcTemplate;

/** 独立 JVM 中启动第二个服务上下文，经真实业务入口提交任务。 */
public final class ConditionalReadSecondProcessWriter {
    private ConditionalReadSecondProcessWriter() {}

    public static void main(String[] args) {
        try (var context = new SpringApplicationBuilder(PandoraServerApplication.class, ModuleTestConfiguration.class)
                .web(WebApplicationType.SERVLET).profiles("test")
                .properties("spring.config.import=", "spring.main.banner-mode=off",
                        "server.port=0", "server.address=127.0.0.1", "server.ssl.enabled=false").run()) {
            var users = context.getBean(ModuleTestConfiguration.TestUsers.class);
            users.enableDatabaseIdentities(context.getBean(JdbcTemplate.class));
            var owner = users.create(Role.EMPLOYEE);
            context.getBean(TaskService.class).create(owner.id(), users.inDepartment(owner.id(),
                    TaskFixture.createRequest("second-process-" + UUID.randomUUID(), TaskFixture.at(1), TaskFixture.at(5))));
        }
    }
}
