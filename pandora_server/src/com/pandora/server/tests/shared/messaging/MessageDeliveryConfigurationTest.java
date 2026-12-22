package com.pandora.server.tests.shared.messaging;

import com.pandora.server.services.shared.messaging.MessageDelivery;
import com.pandora.server.services.shared.messaging.MessageDelivery.Status;
import com.pandora.server.services.shared.messaging.MessageDeliveryProperties;
import com.pandora.server.services.shared.messaging.MessagingConfiguration;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.boot.autoconfigure.AutoConfigurations;
import org.springframework.boot.autoconfigure.context.ConfigurationPropertiesAutoConfiguration;
import org.springframework.boot.env.YamlPropertySourceLoader;
import org.springframework.boot.mail.autoconfigure.MailSenderAutoConfiguration;
import org.springframework.boot.test.context.runner.ApplicationContextRunner;
import org.springframework.core.io.FileSystemResource;
import org.springframework.mail.javamail.JavaMailSender;
import org.springframework.mail.javamail.JavaMailSenderImpl;

import java.nio.file.Path;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 公共消息发送的 Spring 装配与配置绑定测试。
 */
public class MessageDeliveryConfigurationTest {

    private final ApplicationContextRunner runner = new ApplicationContextRunner()
            .withConfiguration(AutoConfigurations.of(
                    ConfigurationPropertiesAutoConfiguration.class,
                    MailSenderAutoConfiguration.class))
            .withUserConfiguration(MessagingConfiguration.class);

    @Test
    @DisplayName("assemblesWithoutConfigurationAndReturnsUnconfigured")
    void assemblesWithoutConfigurationAndReturnsUnconfigured() {
        runner.run(context -> {
            assertFalse(context.getStartupFailure() != null);
            assertEquals(1, context.getBeansOfType(MessageDelivery.class).size());
            MessageDeliveryProperties properties =
                    context.getBean(MessageDeliveryProperties.class);
            assertEquals("", properties.getTextbelt().getApiKey());
            assertEquals(3000, properties.getTextbelt().getConnectTimeoutMs());
            assertEquals(8000, properties.getTextbelt().getRequestTimeoutMs());
            assertEquals("", properties.getMail().getFrom());
            assertEquals(0, context.getBeanNamesForType(JavaMailSender.class).length);

            MessageDelivery delivery = context.getBean(MessageDelivery.class);
            assertEquals(Status.UNCONFIGURED,
                    delivery.sendSms("13800138000", "提醒").status());
            assertEquals(Status.UNCONFIGURED,
                    delivery.sendEmail("admin@example.com", "主题", "正文").status());
        });
    }

    @Test
    @DisplayName("bindsTextbeltAndSmtpConfigurationWithDefaultsAndTimeouts")
    void bindsTextbeltAndSmtpConfigurationWithDefaultsAndTimeouts() {
        runner.withPropertyValues(
                        "spring.mail.host=smtp.example.test",
                        "spring.mail.port=2525",
                        "spring.mail.username=mail-user",
                        "spring.mail.password=mail-pass",
                        "spring.mail.default-encoding=UTF-8",
                        "spring.mail.properties.mail.smtp.auth=true",
                        "spring.mail.properties.mail.smtp.connectiontimeout=1111",
                        "spring.mail.properties.mail.smtp.timeout=2222",
                        "spring.mail.properties.mail.smtp.writetimeout=3333",
                        "pandora.messaging.mail.from=sender@example.com",
                        "pandora.messaging.textbelt.api-key=textbelt",
                        "pandora.messaging.textbelt.connect-timeout-ms=4444",
                        "pandora.messaging.textbelt.request-timeout-ms=5555")
                .run(context -> {
                    assertFalse(context.getStartupFailure() != null);
                    MessageDeliveryProperties properties =
                            context.getBean(MessageDeliveryProperties.class);
                    assertEquals("textbelt", properties.getTextbelt().getApiKey());
                    assertEquals(4444, properties.getTextbelt().getConnectTimeoutMs());
                    assertEquals(5555, properties.getTextbelt().getRequestTimeoutMs());
                    assertEquals("sender@example.com", properties.getMail().getFrom());

                    JavaMailSenderImpl sender = mailSender(context.getBean(JavaMailSender.class));
                    assertEquals("smtp.example.test", sender.getHost());
                    assertEquals(2525, sender.getPort());
                    assertEquals("mail-user", sender.getUsername());
                    assertEquals("mail-pass", sender.getPassword());
                    assertEquals("UTF-8", sender.getDefaultEncoding());
                    assertEquals("true", sender.getJavaMailProperties()
                            .getProperty("mail.smtp.auth"));
                    assertEquals("1111", sender.getJavaMailProperties()
                            .getProperty("mail.smtp.connectiontimeout"));
                    assertEquals("2222", sender.getJavaMailProperties()
                            .getProperty("mail.smtp.timeout"));
                    assertEquals("3333", sender.getJavaMailProperties()
                            .getProperty("mail.smtp.writetimeout"));
                });
    }

    @Test
    @DisplayName("bindsStartTlsSslAndPlainAuthSmtpForBootMailSender")
    void bindsStartTlsSslAndPlainAuthSmtpForBootMailSender() {
        runner.withPropertyValues(
                        "spring.mail.host=smtp.example.test",
                        "spring.mail.port=587",
                        "spring.mail.username=mail-user",
                        "spring.mail.password=mail-pass",
                        "spring.mail.properties.mail.smtp.auth=true",
                        "spring.mail.properties.mail.smtp.starttls.enable=true",
                        "spring.mail.properties.mail.smtp.starttls.required=true",
                        "spring.mail.properties.mail.smtp.ssl.enable=false",
                        "spring.mail.properties.mail.smtp.connectiontimeout=101",
                        "spring.mail.properties.mail.smtp.timeout=202",
                        "spring.mail.properties.mail.smtp.writetimeout=303",
                        "pandora.messaging.mail.from=sender@example.com")
                .run(context -> {
                    JavaMailSenderImpl sender = mailSender(context.getBean(JavaMailSender.class));
                    assertEquals(587, sender.getPort());
                    assertEquals("true", sender.getJavaMailProperties()
                            .getProperty("mail.smtp.starttls.enable"));
                    assertEquals("true", sender.getJavaMailProperties()
                            .getProperty("mail.smtp.starttls.required"));
                    assertEquals("false", sender.getJavaMailProperties()
                            .getProperty("mail.smtp.ssl.enable"));
                    assertEquals("101", sender.getJavaMailProperties()
                            .getProperty("mail.smtp.connectiontimeout"));
                    assertEquals("202", sender.getJavaMailProperties()
                            .getProperty("mail.smtp.timeout"));
                    assertEquals("303", sender.getJavaMailProperties()
                            .getProperty("mail.smtp.writetimeout"));
                });

        runner.withPropertyValues(
                        "spring.mail.host=smtp.example.test",
                        "spring.mail.port=465",
                        "spring.mail.username=mail-user",
                        "spring.mail.password=mail-pass",
                        "spring.mail.properties.mail.smtp.auth=true",
                        "spring.mail.properties.mail.smtp.starttls.enable=false",
                        "spring.mail.properties.mail.smtp.starttls.required=false",
                        "spring.mail.properties.mail.smtp.ssl.enable=true",
                        "pandora.messaging.mail.from=sender@example.com")
                .run(context -> {
                    JavaMailSenderImpl sender = mailSender(context.getBean(JavaMailSender.class));
                    assertEquals(465, sender.getPort());
                    assertEquals("false", sender.getJavaMailProperties()
                            .getProperty("mail.smtp.starttls.enable"));
                    assertEquals("false", sender.getJavaMailProperties()
                            .getProperty("mail.smtp.starttls.required"));
                    assertEquals("true", sender.getJavaMailProperties()
                            .getProperty("mail.smtp.ssl.enable"));
                    assertEquals("mail-user", sender.getUsername());
                    assertEquals("mail-pass", sender.getPassword());
                });

        runner.withPropertyValues(
                        "spring.mail.host=smtp.example.test",
                        "spring.mail.port=25",
                        "spring.mail.username=mail-user",
                        "spring.mail.password=mail-pass",
                        "spring.mail.properties.mail.smtp.auth=true",
                        "spring.mail.properties.mail.smtp.starttls.enable=false",
                        "spring.mail.properties.mail.smtp.starttls.required=false",
                        "spring.mail.properties.mail.smtp.ssl.enable=false",
                        "pandora.messaging.mail.from=sender@example.com")
                .run(context -> {
                    JavaMailSenderImpl sender = mailSender(context.getBean(JavaMailSender.class));
                    assertEquals(25, sender.getPort());
                    assertEquals("true", sender.getJavaMailProperties()
                            .getProperty("mail.smtp.auth"));
                    assertEquals("false", sender.getJavaMailProperties()
                            .getProperty("mail.smtp.starttls.enable"));
                    assertEquals("false", sender.getJavaMailProperties()
                            .getProperty("mail.smtp.starttls.required"));
                    assertEquals("false", sender.getJavaMailProperties()
                            .getProperty("mail.smtp.ssl.enable"));
                    assertEquals("mail-user", sender.getUsername());
                    assertEquals("mail-pass", sender.getPassword());
                });
    }

    @Test
    @DisplayName("applicationYmlCouplesStartTlsRequiredToEnabledSwitch")
    void applicationYmlCouplesStartTlsRequiredToEnabledSwitch() throws Exception {
        assertEquals("${SMTP_STARTTLS_ENABLED:false}",
                yamlProperty("src/resources/application.yml",
                        "spring.mail.properties.mail.smtp.starttls.enable"));
        assertEquals("${SMTP_STARTTLS_ENABLED:false}",
                yamlProperty("src/resources/application.yml",
                        "spring.mail.properties.mail.smtp.starttls.required"));
    }

    private static Object yamlProperty(String path, String key) throws Exception {
        return new YamlPropertySourceLoader()
                .load("contract", new FileSystemResource(Path.of(path)))
                .get(0).getProperty(key);
    }

    private static JavaMailSenderImpl mailSender(JavaMailSender sender) {
        assertTrue(sender instanceof JavaMailSenderImpl);
        return (JavaMailSenderImpl) sender;
    }
}
