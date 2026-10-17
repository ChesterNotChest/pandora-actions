package com.pandora.server.tests;

import com.pandora.server.controller.AdminSpaResolver;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;
import org.springframework.core.io.PathResource;
import org.springframework.core.io.Resource;

import java.nio.file.Files;
import java.nio.file.Path;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;

/**
 * 管理端静态资源解析与深链回退的规则。
 *
 * <p>三条不变量，其中第三条是踩出来的：
 * 产物未构建时入口页同样不存在，此时必须返回 {@code null}（框架给 404），
 * 若返回一个不存在的资源，读取 {@code lastModified} 会抛异常并被兜底成 500。
 */
class AdminSpaResolverTest {

    /** classpath 中确定不存在的入口页，用来模拟「产物未构建」。 */
    private static final String ABSENT_INDEX = "/static/admins-for-test-absent/index.html";

    /** classpath 中确定存在的文件，用来模拟「入口页已构建」。 */
    private static final String PRESENT_INDEX = "/application.yml";

    @Test
    @DisplayName("真实存在的静态资源原样返回，不被回退成入口页")
    void existingAssetIsReturnedAsIs(@TempDir Path productDir) throws Exception {
        Files.writeString(productDir.resolve("app.js"), "console.log(1)");

        AdminSpaResolver resolver = new AdminSpaResolver(ABSENT_INDEX);
        Resource resolved = resolver.getResource("app.js", new PathResource(productDir));

        assertNotNull(resolved);
        assertEquals("app.js", resolved.getFilename());
    }

    @Test
    @DisplayName("深层路由回退到入口页")
    void deepLinkFallsBackToIndex(@TempDir Path emptyDir) throws Exception {
        AdminSpaResolver resolver = new AdminSpaResolver(PRESENT_INDEX);
        Resource resolved = resolver.getResource("system/users", new PathResource(emptyDir));

        assertNotNull(resolved);
        assertEquals("application.yml", resolved.getFilename());
    }

    @Test
    @DisplayName("产物未构建时返回 null，交由框架给出 404 而不是 500")
    void absentIndexReturnsNull(@TempDir Path emptyDir) throws Exception {
        AdminSpaResolver resolver = new AdminSpaResolver(ABSENT_INDEX);
        Resource resolved = resolver.getResource("index.html", new PathResource(emptyDir));

        assertNull(resolved);
    }
}
