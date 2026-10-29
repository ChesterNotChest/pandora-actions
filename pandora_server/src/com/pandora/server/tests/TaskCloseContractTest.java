package com.pandora.server.tests;

import org.junit.jupiter.api.Test;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.server.LocalServerPort;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.file.Files;
import java.nio.file.Path;
import static org.junit.jupiter.api.Assertions.*;

/** 从实际 Springdoc 资源导出契约；SQLite 仅用于启动，不执行数据库迁移或业务写入。 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT, properties = {
    "spring.config.import=", "server.ssl.enabled=false", "spring.flyway.enabled=false",
    "springdoc.packages-to-scan=com.pandora.server.controller",
    "spring.datasource.url=jdbc:sqlite:file:task-close-contract?mode=memory&cache=shared",
    "spring.datasource.driver-class-name=org.sqlite.JDBC",
    "spring.jpa.database-platform=org.hibernate.community.dialect.SQLiteDialect",
    "spring.jpa.hibernate.ddl-auto=none", "pandora.bootstrap-admin.username=",
    "pandora.bootstrap-admin.password="
})
class TaskCloseContractTest {
    @LocalServerPort int port;

    @Test void contractIncludesClosureStateAndReviewSemantics() throws Exception {
        var response = HttpClient.newHttpClient().send(HttpRequest.newBuilder(
                URI.create("http://127.0.0.1:" + port + "/v3/api-docs")).GET().build(),
                HttpResponse.BodyHandlers.ofString());
        assertEquals(200, response.statusCode());
        assertTrue(response.body().contains("TO_BE_CLOSED"));
        assertTrue(response.body().contains("/api/tasks/{taskId}/terminate"));
        assertTrue(response.body().contains("\"initialTagIds\""));
        assertTrue(response.body().contains("/api/profile/avatar"));
        assertTrue(response.body().contains("/api/users/{userId}/avatar"));
        assertTrue(response.body().contains("\"avatarUrl\""));
        assertTrue(response.body().contains("multipart/form-data"));
        assertTrue(response.body().contains("image/png"));
        Files.createDirectories(Path.of("target"));
        Files.writeString(Path.of("target/task-close-openapi.json"), response.body());
    }
}
