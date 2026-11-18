package com.pandora.contractfixture;

import io.swagger.v3.oas.models.OpenAPI;
import io.swagger.v3.oas.models.info.Info;
import io.swagger.v3.oas.models.servers.Server;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

import java.util.List;

/**
 * Contract metadata for the fixture, mirroring the production OpenApiConfig
 * without importing any business code.  The empty server list keeps the
 * exported document free of the fixture's loopback address.
 */
@Configuration
public class ContractOpenApiConfig {

    @Bean
    public OpenAPI healthOnlyOpenApi() {
        return new OpenAPI()
                .info(new Info()
                        .title("Pandora Actions API")
                        .version("v1"))
                .servers(List.<Server>of());
    }
}
