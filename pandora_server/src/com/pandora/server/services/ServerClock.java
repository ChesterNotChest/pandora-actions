package com.pandora.server.services;

import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import java.time.Clock;

@Configuration
public class ServerClock {
    @Bean public Clock businessClock() { return Clock.systemUTC(); }
}
