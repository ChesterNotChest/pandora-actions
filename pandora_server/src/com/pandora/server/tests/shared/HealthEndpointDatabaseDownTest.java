package com.pandora.server.tests.shared;

import com.pandora.server.tests.*;

import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.context.annotation.Primary;
import org.springframework.jdbc.datasource.AbstractDataSource;
import org.springframework.jdbc.datasource.DriverManagerDataSource;
import org.springframework.test.context.ActiveProfiles;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;
import javax.sql.DataSource;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.sql.Connection;
import java.sql.SQLException;
import java.util.concurrent.atomic.AtomicBoolean;
import static org.junit.jupiter.api.Assertions.assertEquals;

@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT, properties = {
        "server.ssl.enabled=false", "management.endpoints.web.exposure.include=health",
        "management.endpoint.health.show-details=always", "pandora.avatar.storage-root=target/health-down-avatars"
})
@ActiveProfiles("test")
@EnabledIfEnvironmentVariable(named="PANDORA_MYSQL_TEST", matches="true")
@Import(HealthEndpointDatabaseDownTest.DataSourceConfig.class)
class HealthEndpointDatabaseDownTest {
    @LocalServerPort int port;
    @Autowired SwitchableDataSource dataSource;

    @Test
    void databaseFailureAfterStartupReturnsServiceUnavailableAndNamesDatabase() throws Exception {
        HttpClient client = HttpClient.newHttpClient();
        HttpRequest request = HttpRequest.newBuilder(URI.create("http://127.0.0.1:" + port + "/actuator/health")).GET().build();
        assertEquals(200, client.send(request, HttpResponse.BodyHandlers.ofString()).statusCode());
        dataSource.fail.set(true);
        try {
            HttpResponse<String> response = client.send(request, HttpResponse.BodyHandlers.ofString());
            assertEquals(503, response.statusCode(), response.body());
            JsonNode body = JsonMapper.builder().build().readTree(response.body());
            assertEquals("DOWN", body.path("status").asText());
            assertEquals("DOWN", body.path("components").path("db").path("status").asText(), response.body());
        } finally {
            dataSource.fail.set(false);
        }
    }

    @TestConfiguration(proxyBeanMethods = false)
    static class DataSourceConfig {
        @Bean @Primary SwitchableDataSource dataSource(@Value("${spring.datasource.url}") String url,
                @Value("${spring.datasource.username}") String user, @Value("${spring.datasource.password}") String password) {
            return new SwitchableDataSource(new DriverManagerDataSource(url, user, password));
        }
    }
    static class SwitchableDataSource extends AbstractDataSource {
        final DataSource delegate;
        final AtomicBoolean fail = new AtomicBoolean();
        SwitchableDataSource(DataSource delegate) { this.delegate = delegate; }
        @Override public Connection getConnection() throws SQLException {
            if (fail.get()) throw new SQLException("simulated database outage");
            return delegate.getConnection();
        }
        @Override public Connection getConnection(String username, String password) throws SQLException {
            if (fail.get()) throw new SQLException("simulated database outage");
            return delegate.getConnection(username, password);
        }
    }
}
