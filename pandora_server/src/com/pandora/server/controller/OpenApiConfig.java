package com.pandora.server.controller;

import io.swagger.v3.oas.models.OpenAPI;
import io.swagger.v3.oas.models.info.Info;
import io.swagger.v3.oas.models.servers.Server;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

import java.util.List;

/**
 * OpenAPI 契约的元数据。
 *
 * <p>契约由控制器代码派生，本类只补充元信息，不定义接口内容。
 *
 * <p><b>⚠️ 关于 servers</b>：springdoc 默认会把「当前请求的地址」写进契约的
 * {@code servers} 字段。开发机上这意味着契约里会出现
 * {@code http://localhost:8080} —— 而契约是要提交进版本库、并被两端用来
 * 生成客户端的，硬编码本机地址会让生成出的客户端指向错误的目标。
 *
 * <p>因此这里显式置空：<b>服务端地址由部署环境决定，不属于契约内容</b>。
 * 客户端应在运行时配置 baseUrl。
 *
 * <p>见 openspec/changes/archive/2026-09-19-bootstrap-scaffold/design.md 决策 D6。
 */
@Configuration
public class OpenApiConfig {

    @Bean
    public OpenAPI pandoraOpenApi() {
        return new OpenAPI()
                .info(new Info()
                        .title("Pandora Actions API")
                        .version("v1")
                        .description("Pandora Actions 服务端接口。员工端与管理端共用。"))
                // 刻意为空 —— 不把开发机地址固化进契约
                .servers(List.<Server>of());
    }
}
