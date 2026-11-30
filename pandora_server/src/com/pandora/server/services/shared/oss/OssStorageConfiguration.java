package com.pandora.server.services.shared.oss;

import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.context.annotation.Profile;
import org.springframework.scheduling.annotation.EnableScheduling;

/**
 * Dev/prod OSS assembly: bind external configuration and register the single
 * shared client. The test profile must provide an explicit test-only
 * {@link OssStorage}; there is no runtime branch to a local directory or a
 * test double. Missing or invalid required settings fail application startup.
 */
@Configuration(proxyBeanMethods = false)
@Profile("!test")
@EnableScheduling
public class OssStorageConfiguration {

    @Bean
    @ConfigurationProperties(prefix = "pandora.oss")
    public OssStorageProperties ossStorageProperties() {
        return new OssStorageProperties();
    }

    @Bean(destroyMethod = "close")
    public OssStorage ossStorage(OssStorageProperties properties) {
        return new OssStorage(properties);
    }
}
