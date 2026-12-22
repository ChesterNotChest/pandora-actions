package com.pandora.server.services.shared.messaging;

import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.context.properties.EnableConfigurationProperties;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.mail.javamail.JavaMailSender;

/**
 * 装配公共消息发送能力并绑定外部配置。
 */
@Configuration(proxyBeanMethods = false)
@EnableConfigurationProperties(MessageDeliveryProperties.class)
public class MessagingConfiguration {

    @Bean
    public MessageDelivery messageDelivery(MessageDeliveryProperties properties,
                                           ObjectProvider<JavaMailSender> mailSender) {
        return new MessageDelivery(properties, mailSender.getIfAvailable());
    }
}
