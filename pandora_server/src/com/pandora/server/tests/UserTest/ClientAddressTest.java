package com.pandora.server.tests.UserTest;

import com.pandora.server.controller.ClientAddress;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.mock.web.MockHttpServletRequest;

import static org.junit.jupiter.api.Assertions.assertDoesNotThrow;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;

/** 来源标识：默认只信 TCP 对端，XFF 仅在显式可信代理列表内采信。 */
public class ClientAddressTest {

    private static MockHttpServletRequest request(String remote, String forwarded) {
        MockHttpServletRequest request = new MockHttpServletRequest();
        request.setRemoteAddr(remote);
        if (forwarded != null) {
            request.addHeader("X-Forwarded-For", forwarded);
        }
        return request;
    }

    @Test
    @DisplayName("默认不采信任何 XFF，内网直连同样不可信")
    void defaultUsesRemoteAddress() {
        ClientAddress address = new ClientAddress("");
        assertEquals("10.1.2.3",
                address.of(request("10.1.2.3", "198.51.100.7")));
        assertEquals("127.0.0.1",
                address.of(request("127.0.0.1", "198.51.100.7")));
    }

    @Test
    @DisplayName("显式可信对端才采信 XFF 第一段")
    void trustedProxyUsesForwardedFor() {
        ClientAddress exact = new ClientAddress("10.1.2.3");
        assertEquals("198.51.100.7",
                exact.of(request("10.1.2.3", "198.51.100.7, 10.1.2.3")));

        ClientAddress cidr = new ClientAddress("10.0.0.0/8");
        assertEquals("203.0.113.9",
                cidr.of(request("10.9.8.7", "203.0.113.9")));
        // 列表外的来源仍用对端地址。
        assertEquals("192.0.2.5",
                cidr.of(request("192.0.2.5", "203.0.113.9")));
    }

    @Test
    @DisplayName("可信代理的 XFF 仅逗号或首段为空时回退对端且不抛异常")
    void emptyForwardedFirstSegmentFallsBackToRemote() {
        ClientAddress exact = new ClientAddress("10.1.2.3");
        String[] forwardedValues = {",", ",,,", ",   ", ", 198.51.100.7"};
        for (String forwarded : forwardedValues) {
            String source = assertDoesNotThrow(
                    () -> exact.of(request("10.1.2.3", forwarded)),
                    "仅逗号或空首段不应抛异常：" + forwarded);
            assertEquals("10.1.2.3", source);
        }
    }

    @Test
    @DisplayName("只带 Forwarded 或 X-Real-IP 时不采信，仍取直接对端")
    void otherForwardingHeadersAreIgnored() {
        ClientAddress exact = new ClientAddress("10.1.2.3");
        MockHttpServletRequest request = request("10.1.2.3", null);
        request.addHeader("Forwarded", "for=198.51.100.7");
        request.addHeader("X-Real-IP", "198.51.100.7");

        assertEquals("10.1.2.3", exact.of(request));
    }

    @Test
    @DisplayName("非法可信代理配置启动失败，不静默忽略")
    void invalidTrustedProxyIsRejected() {
        assertThrows(IllegalArgumentException.class, () -> new ClientAddress("10.0.0.0/99"));
        assertThrows(IllegalArgumentException.class, () -> new ClientAddress("proxy.local"));
    }
}
