package com.pandora.contractfixture;

import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;

/**
 * Minimal server for the bootstrap-shaped contract check.
 *
 * <p>The application deliberately has no business controller.  The actuator
 * health endpoint is the only runtime surface, so springdoc exports a valid
 * OpenAPI document with an empty {@code paths} object.
 */
@SpringBootApplication
public class HealthOnlyApplication {

    public static void main(String[] args) {
        SpringApplication.run(HealthOnlyApplication.class, args);
    }
}
