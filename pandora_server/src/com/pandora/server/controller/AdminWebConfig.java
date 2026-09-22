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
 * <p>见 openspec/changes/bootstrap-scaffold/design.md 决策 D2。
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

    /**
     * 尾斜杠形式 —— 与 {@link #ADMIN_PATH} 只差一个斜杠，但它的路径匹配结果
     * <b>是空的</b>：{@code /admins/**} 匹配 {@code /admins/} 时，模式内的那段
     * 是空串，而 {@code ResourceHttpRequestHandler} 见到空路径直接判「没有资源」
     * 返回 404，<b>根本轮不到下面的回退解析器</b>。于是尾斜杠这一种形式成了
     * 唯一 404 的入口 —— 而它恰恰是浏览器地址栏补全、书签与 {@code <base href>}
     * 的常见形式。
     *
     * <p>解法是把 {@code /admins/} 单独登记成一个<b>字面量</b>路径：没有模式语法，
     * 它就落在直接匹配表里，此时框架交给处理器的路径是整段查找路径
     * （{@code /admins/}，非空），回退解析器因而能照常接手。
     */
    private static final String ADMIN_TRAILING_SLASH_PATH = ADMIN_PATH + "/";

    @Override
    public void addResourceHandlers(ResourceHandlerRegistry registry) {
        // 同时注册 /admins、/admins/ 与 /admins/** —— 前两者用于直接访问挂载根路径
        // （有无尾斜杠各一种写法），后者用于深链与静态资源。
        registry.addResourceHandler(ADMIN_PATH, ADMIN_TRAILING_SLASH_PATH, ADMIN_PATH + "/**")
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
