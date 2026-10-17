package com.pandora.server.controller;

import org.springframework.core.io.ClassPathResource;
import org.springframework.core.io.Resource;
import org.springframework.web.servlet.resource.PathResourceResolver;

import java.io.IOException;

/**
 * 管理端单页应用的静态资源解析与深链回退。
 *
 * <p>规则只有两条：
 * <ol>
 *   <li>请求的静态文件真实存在 —— 原样返回，绝不回退成入口页。
 *       否则浏览器会把 HTML 当脚本/样式解析。</li>
 *   <li>否则回退到入口页，交给客户端路由接管（深链、刷新都靠这条）。</li>
 * </ol>
 *
 * <p><b>⚠️ 入口页也不存在时必须返回 {@code null}</b>：本地开发未跑
 * {@code scripts/build-admin-web.sh} 时 {@code static/admins/} 是空的。
 * 若仍返回一个不存在的 {@link ClassPathResource}，
 * {@code ResourceHttpRequestHandler} 会去读它的 {@code lastModified}，
 * 抛 {@code FileNotFoundException}，最终被兜底异常处理成 <b>500</b>——
 * 把「管理端产物没构建」伪装成「服务端内部错误」。返回 {@code null}
 * 才会走到框架的找不到资源分支，给出 404。
 *
 * <p>路径耦合与产物来源见 {@link AdminWebConfig}。
 */
public class AdminSpaResolver extends PathResourceResolver {

    /** 单页应用入口页在 classpath 中的路径。 */
    private final String indexPath;

    public AdminSpaResolver(String indexPath) {
        this.indexPath = indexPath;
    }

    @Override
    public Resource getResource(String resourcePath, Resource location) throws IOException {
        Resource requested = location.createRelative(resourcePath);
        if (requested.exists() && requested.isReadable()) {
            return requested;
        }
        ClassPathResource index = new ClassPathResource(indexPath);
        return index.exists() ? index : null;
    }
}
