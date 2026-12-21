package com.pandora.server.tests.shared.messaging;

import com.pandora.server.services.shared.messaging.MessageDelivery;
import com.pandora.server.services.shared.messaging.MessageDelivery.SendResult;
import com.pandora.server.services.shared.messaging.MessageDelivery.Status;
import com.pandora.server.services.shared.messaging.MessageDeliveryProperties;
import jakarta.mail.Message;
import jakarta.mail.Session;
import jakarta.mail.internet.InternetAddress;
import jakarta.mail.internet.MimeMessage;
import jakarta.mail.internet.MimeUtility;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.mail.javamail.JavaMailSenderImpl;

import java.io.ByteArrayInputStream;
import java.net.ServerSocket;
import java.nio.charset.StandardCharsets;
import java.util.Properties;
import java.util.regex.Pattern;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 公共 SMTP 邮件能力的真实本机协议测试。
 */
public class SmtpEmailDeliveryTest {

    @Test
    @DisplayName("sendsUtf8PlainTextMimeWithFromToSubjectAndBody")
    void sendsUtf8PlainTextMimeWithFromToSubjectAndBody() throws Exception {
        try (LocalSmtpServer server = new LocalSmtpServer()) {
            MessageDelivery delivery = delivery(server, "sender@example.com", 1000);
            String subject = "Pandora 劳动合同到期提醒";
            String text = "员工：张三\n合同编号：HT-2026-001\n到期日：2026-12-31\n剩余天数：30";

            SendResult result = delivery.sendEmail("admin@example.com", subject, text);

            assertEquals(Status.ACCEPTED, result.status());
            assertEquals(1, server.connectionCount());
            assertNotNull(server.lastMessage());
            MimeMessage message = new MimeMessage(
                    Session.getInstance(new Properties()),
                    new ByteArrayInputStream(server.lastMessage().getBytes(
                            StandardCharsets.ISO_8859_1)));
            assertEquals("sender@example.com",
                    ((InternetAddress) message.getFrom()[0]).getAddress());
            assertEquals("admin@example.com",
                    ((InternetAddress) message.getRecipients(Message.RecipientType.TO)[0])
                            .getAddress());
            assertEquals(subject, MimeUtility.decodeText(message.getSubject()));
            assertTrue(Pattern.compile("charset=UTF-8", Pattern.CASE_INSENSITIVE)
                    .matcher(message.getContentType()).find(), message.getContentType());
            assertTrue(message.isMimeType("text/plain"), message.getContentType());
            assertEquals(text, message.getContent());
            assertFalse(server.lastMessage().toLowerCase().contains("text/html"));
        }
    }

    @Test
    @DisplayName("connectionRefusedSmtpRejectionAndReadTimeoutReturnFailedWithoutRetry")
    void connectionRefusedSmtpRejectionAndReadTimeoutReturnFailedWithoutRetry() throws Exception {
        int closedPort;
        try (ServerSocket socket = new ServerSocket(0)) {
            closedPort = socket.getLocalPort();
        }
        MessageDelivery refused = delivery("127.0.0.1", closedPort,
                "sender@example.com", 500);
        SendResult refusedResult = refused.sendEmail("admin@example.com", "主题", "正文");
        assertEquals(Status.FAILED, refusedResult.status());

        try (LocalSmtpServer server = new LocalSmtpServer()) {
            server.setRejectRcp(true);
            MessageDelivery rejected = delivery(server, "sender@example.com", 1000);
            SendResult rejectedResult = rejected.sendEmail(
                    "admin@example.com", "主题", "正文");
            assertEquals(Status.FAILED, rejectedResult.status());
            assertEquals(1, server.connectionCount());
        }

        try (LocalSmtpServer server = new LocalSmtpServer()) {
            server.setResponseDelayMs(1000);
            MessageDelivery timedOut = delivery(server, "sender@example.com", 200);
            long started = System.nanoTime();
            SendResult timeoutResult = timedOut.sendEmail(
                    "admin@example.com", "主题", "正文");
            long elapsedMs = (System.nanoTime() - started) / 1_000_000;
            assertEquals(Status.FAILED, timeoutResult.status());
            assertTrue(elapsedMs < 900, "timeout must be bounded, elapsed=" + elapsedMs);
            assertEquals(1, server.connectionCount());
        }
    }

    @Test
    @DisplayName("startTlsRequiredFailsWithoutAuthOrMessageWhenUpgradeUnavailable")
    void startTlsRequiredFailsWithoutAuthOrMessageWhenUpgradeUnavailable() throws Exception {
        try (LocalSmtpServer server = new LocalSmtpServer()) {
            server.setAdvertiseAuth(true);
            JavaMailSenderImpl sender = sender("127.0.0.1", server.port(), 1000);
            sender.setUsername("mail-user");
            sender.setPassword("mail-pass");
            sender.getJavaMailProperties().setProperty("mail.smtp.auth", "true");
            sender.getJavaMailProperties().setProperty("mail.smtp.starttls.enable", "true");
            sender.getJavaMailProperties().setProperty("mail.smtp.starttls.required", "true");
            MessageDelivery delivery = new MessageDelivery(
                    properties("sender@example.com"), sender);

            SendResult result = delivery.sendEmail("admin@example.com", "主题", "正文");

            assertEquals(Status.FAILED, result.status());
            assertEquals(1, server.connectionCount());
            assertEquals(0, server.authAttempts());
            assertNull(server.lastMailFrom());
            assertNull(server.lastRcptTo());
            assertNull(server.lastMessage());
        }
    }

    @Test
    @DisplayName("plainSmtpWithTlsExplicitlyDisabledStillAuthenticatesAndSends")
    void plainSmtpWithTlsExplicitlyDisabledStillAuthenticatesAndSends() throws Exception {
        try (LocalSmtpServer server = new LocalSmtpServer()) {
            server.setAdvertiseAuth(true);
            JavaMailSenderImpl sender = sender("127.0.0.1", server.port(), 1000);
            sender.setUsername("mail-user");
            sender.setPassword("mail-pass");
            sender.getJavaMailProperties().setProperty("mail.smtp.auth", "true");
            sender.getJavaMailProperties().setProperty("mail.smtp.starttls.enable", "false");
            sender.getJavaMailProperties().setProperty("mail.smtp.starttls.required", "false");
            sender.getJavaMailProperties().setProperty("mail.smtp.ssl.enable", "false");
            MessageDelivery delivery = new MessageDelivery(
                    properties("sender@example.com"), sender);

            SendResult result = delivery.sendEmail("admin@example.com", "主题", "正文");

            assertEquals(Status.ACCEPTED, result.status());
            assertEquals(1, server.connectionCount());
            assertEquals(1, server.authAttempts());
            assertNotNull(server.lastMessage());
        }
    }

    @Test
    @DisplayName("unconfiguredHostOrFromReturnsUnconfiguredWithoutConnection")
    void unconfiguredHostOrFromReturnsUnconfiguredWithoutConnection() throws Exception {
        try (LocalSmtpServer server = new LocalSmtpServer()) {
            MessageDelivery noFrom = delivery(server, "", 1000);
            assertEquals(Status.UNCONFIGURED,
                    noFrom.sendEmail("admin@example.com", "主题", "正文").status());

            MessageDelivery noHost = new MessageDelivery(
                    properties("sender@example.com"), sender("", server.port(), 1000));
            assertEquals(Status.UNCONFIGURED,
                    noHost.sendEmail("admin@example.com", "主题", "正文").status());

            MessageDelivery noSender = new MessageDelivery(
                    properties("sender@example.com"), null);
            assertEquals(Status.UNCONFIGURED,
                    noSender.sendEmail("admin@example.com", "主题", "正文").status());
            assertEquals(0, server.connectionCount());
        }
    }

    @Test
    @DisplayName("invalidRecipientOrContentReturnsFailedWithoutConnection")
    void invalidRecipientOrContentReturnsFailedWithoutConnection() throws Exception {
        try (LocalSmtpServer server = new LocalSmtpServer()) {
            MessageDelivery delivery = delivery(server, "sender@example.com", 1000);

            assertEquals(Status.FAILED,
                    delivery.sendEmail("not-an-email", "主题", "正文").status());
            assertEquals(Status.FAILED,
                    delivery.sendEmail("admin@example.com", " ", "正文").status());
            assertEquals(Status.FAILED,
                    delivery.sendEmail("admin@example.com", "主题", " ").status());
            assertEquals(0, server.connectionCount());
        }
    }

    private static MessageDelivery delivery(LocalSmtpServer server, String from,
                                            long readTimeoutMs) {
        return new MessageDelivery(properties(from),
                sender("127.0.0.1", server.port(), readTimeoutMs));
    }

    private static MessageDelivery delivery(String host, int port, String from,
                                            long readTimeoutMs) {
        return new MessageDelivery(properties(from), sender(host, port, readTimeoutMs));
    }

    private static MessageDeliveryProperties properties(String from) {
        MessageDeliveryProperties properties = new MessageDeliveryProperties();
        properties.getMail().setFrom(from);
        return properties;
    }

    private static JavaMailSenderImpl sender(String host, int port, long readTimeoutMs) {
        JavaMailSenderImpl sender = new JavaMailSenderImpl();
        sender.setHost(host);
        sender.setPort(port);
        sender.setDefaultEncoding("UTF-8");
        Properties javaMail = sender.getJavaMailProperties();
        javaMail.setProperty("mail.smtp.auth", "false");
        javaMail.setProperty("mail.smtp.starttls.enable", "false");
        javaMail.setProperty("mail.smtp.ssl.enable", "false");
        javaMail.setProperty("mail.smtp.connectiontimeout", "1000");
        javaMail.setProperty("mail.smtp.timeout", String.valueOf(readTimeoutMs));
        javaMail.setProperty("mail.smtp.writetimeout", "1000");
        return sender;
    }
}
