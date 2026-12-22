package com.pandora.server.services.shared.messaging;

import jakarta.mail.internet.MimeMessage;
import org.springframework.mail.javamail.JavaMailSender;
import org.springframework.mail.javamail.JavaMailSenderImpl;
import org.springframework.mail.javamail.MimeMessageHelper;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;

import java.io.IOException;
import java.net.URI;
import java.net.URLEncoder;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.net.http.HttpTimeoutException;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.util.Objects;
import java.util.concurrent.CompletableFuture;
import java.util.concurrent.ExecutionException;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.TimeoutException;
import java.util.regex.Pattern;

/**
 * 公共外部消息发送能力：Textbelt 短信与 SMTP 邮件，按调用方提供的收件人与内容发送并返回明确结果。
 */
public class MessageDelivery {

    public static final String TEXTBELT_ENDPOINT = "https://textbelt.com/text";

    private static final JsonMapper JSON = JsonMapper.builder().build();
    private static final Pattern CHINESE_MOBILE = Pattern.compile("1[3-9]\\d{9}");
    private static final Pattern INTERNATIONAL = Pattern.compile("\\+[1-9]\\d{7,14}");

    private final MessageDeliveryProperties properties;
    private final JavaMailSender mailSender;
    private final String textbeltEndpoint;
    private final HttpClient httpClient;

    public MessageDelivery(MessageDeliveryProperties properties, JavaMailSender mailSender) {
        this(properties, mailSender, null);
    }

    public MessageDelivery(MessageDeliveryProperties properties, JavaMailSender mailSender,
                           String textbeltEndpointOverride) {
        this.properties = Objects.requireNonNull(properties, "properties");
        properties.validate();
        this.mailSender = mailSender;
        this.textbeltEndpoint = textbeltEndpointOverride == null
                ? TEXTBELT_ENDPOINT : textbeltEndpointOverride;
        this.httpClient = HttpClient.newBuilder()
                .connectTimeout(Duration.ofMillis(properties.getTextbelt().getConnectTimeoutMs()))
                .followRedirects(HttpClient.Redirect.NEVER)
                .build();
    }

    public SendResult sendSms(String phone, String text) {
        String apiKey = properties.getTextbelt().getApiKey();
        if (apiKey == null || apiKey.isBlank()) {
            return result(Status.UNCONFIGURED, "textbelt is not configured");
        }
        String normalizedPhone = normalizePhone(phone);
        if (normalizedPhone == null) {
            return result(Status.FAILED, "invalid phone");
        }
        if (text == null || text.isBlank()) {
            return result(Status.FAILED, "message text is required");
        }

        HttpRequest request;
        try {
            String body = "key=" + encode(apiKey)
                    + "&phone=" + encode(normalizedPhone)
                    + "&message=" + encode(text);
            request = HttpRequest.newBuilder(URI.create(textbeltEndpoint))
                    .timeout(Duration.ofMillis(properties.getTextbelt().getRequestTimeoutMs()))
                    .header("Content-Type", "application/x-www-form-urlencoded; charset=UTF-8")
                    .header("Accept", "application/json")
                    .POST(HttpRequest.BodyPublishers.ofString(body, StandardCharsets.UTF_8))
                    .build();
        } catch (RuntimeException ex) {
            return result(Status.FAILED, "invalid textbelt request");
        }

        CompletableFuture<HttpResponse<String>> future = null;
        try {
            long deadlineNanos = System.nanoTime()
                    + Duration.ofMillis(properties.getTextbelt().getRequestTimeoutMs()).toNanos();
            future = httpClient.sendAsync(
                    request, HttpResponse.BodyHandlers.ofString(StandardCharsets.UTF_8));
            long remainingNanos = deadlineNanos - System.nanoTime();
            if (remainingNanos <= 0) {
                future.cancel(true);
                return result(Status.FAILED, "request timed out");
            }
            HttpResponse<String> response = future.get(remainingNanos, TimeUnit.NANOSECONDS);
            int status = response.statusCode();
            JsonNode root = parse(response.body());
            if (status < 200 || status >= 300) {
                return result(Status.FAILED,
                        failureDetail("http " + status, root, apiKey));
            }
            if (root == null || !root.isObject()) {
                return result(Status.FAILED, "malformed provider response");
            }
            JsonNode success = root.path("success");
            if (!success.isBoolean() || !success.asBoolean()) {
                return result(Status.FAILED,
                        failureDetail("provider rejected", root, apiKey));
            }
            return result(Status.ACCEPTED, "accepted by provider");
        } catch (TimeoutException ex) {
            if (future != null) {
                future.cancel(true);
            }
            return result(Status.FAILED, "request timed out");
        } catch (InterruptedException ex) {
            if (future != null) {
                future.cancel(true);
            }
            Thread.currentThread().interrupt();
            return result(Status.FAILED, "request interrupted");
        } catch (ExecutionException ex) {
            Throwable cause = ex.getCause();
            if (cause instanceof HttpTimeoutException) {
                return result(Status.FAILED, "request timed out");
            }
            if (cause instanceof IOException) {
                return result(Status.FAILED, "provider unavailable");
            }
            return result(Status.FAILED, "request failed");
        } catch (RuntimeException ex) {
            return result(Status.FAILED, "request failed");
        }
    }

    public SendResult sendEmail(String email, String subject, String text) {
        String from = properties.getMail().getFrom();
        String host = mailHost();
        if (mailSender == null || host == null || host.isBlank()
                || from == null || from.isBlank()) {
            return result(Status.UNCONFIGURED, "smtp is not configured");
        }
        String recipient = normalizeEmail(email);
        if (recipient == null) {
            return result(Status.FAILED, "invalid email");
        }
        if (subject == null || subject.isBlank()) {
            return result(Status.FAILED, "subject is required");
        }
        if (text == null || text.isBlank()) {
            return result(Status.FAILED, "message text is required");
        }

        try {
            MimeMessage message = mailSender.createMimeMessage();
            MimeMessageHelper helper = new MimeMessageHelper(
                    message, false, StandardCharsets.UTF_8.name());
            helper.setFrom(from);
            helper.setTo(recipient);
            helper.setSubject(subject);
            helper.setText(text, false);
            mailSender.send(message);
            return result(Status.ACCEPTED, "accepted by mail server");
        } catch (Exception ex) {
            return result(Status.FAILED, "mail delivery failed");
        }
    }

    private String mailHost() {
        if (mailSender instanceof JavaMailSenderImpl sender) {
            return sender.getHost();
        }
        return null;
    }

    private static JsonNode parse(String body) {
        if (body == null || body.isBlank()) {
            return null;
        }
        try {
            return JSON.readTree(body);
        } catch (RuntimeException ex) {
            return null;
        }
    }

    private static String failureDetail(String fallback, JsonNode root, String apiKey) {
        String reason = fallback;
        if (root != null && root.isObject()) {
            String text = readableText(root.path("error"));
            if (text == null) {
                text = readableText(root.path("message"));
            }
            if (text != null) {
                reason = text;
            }
            JsonNode quota = root.path("quotaRemaining");
            if (quota.isNumber()) {
                reason = reason + " (quotaRemaining=" + quota.asInt() + ")";
            }
        }
        if (apiKey != null && !apiKey.isEmpty() && reason.contains(apiKey)) {
            reason = reason.replace(apiKey, "[redacted]");
        }
        return reason;
    }

    private static String readableText(JsonNode node) {
        if (node == null || !node.isString()) {
            return null;
        }
        String text = node.asString("").trim();
        return text.isEmpty() ? null : text;
    }

    private static String normalizePhone(String raw) {
        if (raw == null) {
            return null;
        }
        String value = raw.trim().replace(" ", "").replace("-", "");
        if (value.startsWith("+86")) {
            String national = value.substring(3);
            return CHINESE_MOBILE.matcher(national).matches() ? "+86" + national : null;
        }
        if (value.startsWith("+")) {
            return INTERNATIONAL.matcher(value).matches() ? value : null;
        }
        if (CHINESE_MOBILE.matcher(value).matches()) {
            return "+86" + value;
        }
        if (value.length() == 13 && value.startsWith("86")
                && CHINESE_MOBILE.matcher(value.substring(2)).matches()) {
            return "+86" + value.substring(2);
        }
        return null;
    }

    private static String normalizeEmail(String raw) {
        if (raw == null) {
            return null;
        }
        String value = raw.trim();
        int at = value.indexOf('@');
        if (at <= 0 || at != value.lastIndexOf('@') || at == value.length() - 1) {
            return null;
        }
        for (int i = 0; i < value.length(); i++) {
            char ch = value.charAt(i);
            if (Character.isWhitespace(ch) || Character.isISOControl(ch)) {
                return null;
            }
        }
        return value;
    }

    private static String encode(String value) {
        return URLEncoder.encode(value, StandardCharsets.UTF_8);
    }

    private static SendResult result(Status status, String detail) {
        return new SendResult(status, detail);
    }

    public enum Status {
        UNCONFIGURED,
        ACCEPTED,
        FAILED
    }

    public record SendResult(Status status, String detail) {
        public SendResult {
            Objects.requireNonNull(status, "status");
            detail = detail == null ? "" : detail;
        }
    }
}
