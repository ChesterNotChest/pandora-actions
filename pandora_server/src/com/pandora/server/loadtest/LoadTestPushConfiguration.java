package com.pandora.server.loadtest;

import com.pandora.server.services.NotificationModule.NotificationPushPort;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.context.annotation.Primary;
import org.springframework.context.annotation.Profile;
import org.springframework.core.env.Environment;

import java.nio.file.Path;

/**
 * Local load-test startup profile. Only selected with spring profile "loadtest".
 * Replaces the NotificationPushPort with a local recorder while production
 * NotificationPushScheduler and after-commit semantics remain untouched.
 */
@Configuration
@Profile("loadtest")
public class LoadTestPushConfiguration {

    @Bean
    @Primary
    public LocalPushRecorder localPushRecorder(Environment environment) throws Exception {
        String sink = environment.getProperty("loadtest.push.sink",
                "performance/.runtime/push-sink.jsonl");
        String host = environment.getProperty("DB_HOST", "127.0.0.1");
        String port = environment.getProperty("DB_PORT", "3306");
        String name = environment.getProperty("DB_NAME", "pandora");
        String user = environment.getProperty("DB_USER", "fixture");
        String password = environment.getProperty("DB_PASSWORD", "");
        String url = "jdbc:mysql://" + host + ":" + port + "/" + name
                + "?characterEncoding=UTF-8&connectionTimeZone=UTC&forceConnectionTimeZoneToSession=true"
                + "&sslMode=DISABLED&allowPublicKeyRetrieval=true";
        return new LocalPushRecorder(Path.of(sink), url, user, password);
    }
}
