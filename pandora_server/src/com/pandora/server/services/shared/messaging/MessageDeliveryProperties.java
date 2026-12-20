package com.pandora.server.services.shared.messaging;

import org.springframework.beans.factory.InitializingBean;
import org.springframework.boot.context.properties.ConfigurationProperties;

/**
 * 公共消息发送的外部配置绑定。
 */
@ConfigurationProperties(prefix = "pandora.messaging")
public class MessageDeliveryProperties implements InitializingBean {

    private final Textbelt textbelt = new Textbelt();
    private final Mail mail = new Mail();

    public Textbelt getTextbelt() {
        return textbelt;
    }

    public Mail getMail() {
        return mail;
    }

    @Override
    public void afterPropertiesSet() {
        validate();
    }

    void validate() {
        if (textbelt.getConnectTimeoutMs() <= 0 || textbelt.getRequestTimeoutMs() <= 0) {
            throw new IllegalArgumentException(
                    "Invalid pandora.messaging.textbelt timeouts: values must be positive");
        }
    }

    public static class Textbelt {
        private String apiKey = "";
        private long connectTimeoutMs = 3000;
        private long requestTimeoutMs = 8000;

        public String getApiKey() {
            return apiKey;
        }

        public void setApiKey(String apiKey) {
            this.apiKey = apiKey == null ? "" : apiKey;
        }

        public long getConnectTimeoutMs() {
            return connectTimeoutMs;
        }

        public void setConnectTimeoutMs(long connectTimeoutMs) {
            this.connectTimeoutMs = connectTimeoutMs;
        }

        public long getRequestTimeoutMs() {
            return requestTimeoutMs;
        }

        public void setRequestTimeoutMs(long requestTimeoutMs) {
            this.requestTimeoutMs = requestTimeoutMs;
        }
    }

    public static class Mail {
        private String from = "";

        public String getFrom() {
            return from;
        }

        public void setFrom(String from) {
            this.from = from == null ? "" : from;
        }
    }
}
