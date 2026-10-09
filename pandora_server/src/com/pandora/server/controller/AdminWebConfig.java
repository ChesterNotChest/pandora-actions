package com.pandora.server.controller;

import org.springframework.context.annotation.Configuration;
import org.springframework.core.io.ClassPathResource;
import org.springframework.core.io.Resource;
import org.springframework.web.servlet.config.annotation.ResourceHandlerRegistry;
import org.springframework.web.servlet.config.annotation.WebMvcConfigurer;
import org.springframework.web.servlet.resource.PathResourceResolver;

import java.io.IOException;

/**
 * 管理端 Web 产物的托管配置。
 *
 * <p>把 Flutter 构建出的管理端静态产物挂在 {@code /admins} 下，
 * 并实现单页应用的深链回退。
 *
 * <p><b>⚠️ base-href 耦合</b>：下面的挂载路径 {@code /admins/} 必须与
 * 客户端构建时使用的 {@code --base-href=/admins/} 完全一致。
 * 两者是成对修改的关系，改一处必须改另一处，否则全部静态资源 404。
 * 客户端侧的对应位置：{@code pandora_actions/lib/main_admin.dart}。
 *
 * <p>见 openspec/changes/archive/2026-09-19-bootstrap-scaffold/design.md 决策 D2。
 *
 * <p>注：本类是 Web 层配置，暂置于 {@code controller} 包。若日后配置类增多，
 * 可考虑单开 {@code config} 包。
 */
@Configuration
public class AdminWebConfig implements WebMvcConfigurer {

    /** 管理端挂载路径 —— 必须与客户端 --base-href 一致。 */
    private static final String ADMIN_PATH = "/admins";

    /** 管理端产物在 classpath 中的位置，由构建流程拷入。 */
    private static final String ADMIN_LOCATION = "classpath:/static/admins/";

    /** 单页应用入口页。 */
    private static final String ADMIN_INDEX = "/static/admins/index.html";

    @Override
    public void addResourceHandlers(ResourceHandlerRegistry registry) {
        // 同时注册 /admins 与 /admins/** —— 前者用于直接访问挂载根路径。
        // 只注册 /** 的话 /admins 本身不会被匹配，会走到 404。
        registry.addResourceHandler(ADMIN_PATH, ADMIN_PATH + "/**")
                .addResourceLocations(ADMIN_LOCATION)
                .resourceChain(true)
                .addResolver(new PathResourceResolver() {
                    @Override
                    protected Resource getResource(String resourcePath, Resource location)
                            throws IOException {
                        Resource requested = location.createRelative(resourcePath);
                        if (requested.exists() && requested.isReadable()) {
                            // 真实存在的静态资源（JS / WASM / 字体 / 图片）直接返回，
                            // 绝不能被回退逻辑吞掉，否则页面会加载到 HTML 而去解析脚本。
                            return requested;
                        }
                        // 单页应用深链回退：未匹配到静态文件的路径交给客户端路由处理。
                        // 例如直接访问 /admins/system 或在该页面刷新。
                        return new ClassPathResource(ADMIN_INDEX);
                    }
                });
    }
}
