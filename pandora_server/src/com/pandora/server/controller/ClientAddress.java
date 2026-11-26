package com.pandora.server.controller;

import jakarta.servlet.http.HttpServletRequest;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

import java.util.ArrayList;
import java.util.List;

/**
 * 解析请求来源标识，供登录频控的来源维度使用。
 *
 * <h2>默认只信 TCP 对端</h2>
 *
 * <p>{@code X-Forwarded-For} 是客户端可写的。默认一律使用
 * {@link HttpServletRequest#getRemoteAddr()}；只有在部署配置
 * {@code pandora.auth.trusted-proxies} 中显式列出的对端地址（或 IPv4 CIDR）
 * 发来的请求，才采信该头。**不按私网/回环地址自动推断可信** —— 内网直连
 * 同样可能是攻击者。
 *
 * <p>这不是完整可信代理链校验；显式列表就是部署方对「谁是我们自己的代理」
 * 的声明。
 */
@Component
public class ClientAddress {

    private static final String FORWARDED_FOR = "X-Forwarded-For";

    private final List<String> trustedProxies;

    public ClientAddress(
            @Value("${pandora.auth.trusted-proxies:}") String trustedProxies) {
        this.trustedProxies = parse(trustedProxies);
    }

    public String of(HttpServletRequest request) {
        if (request == null) {
            return "unknown";
        }
        String remote = normalize(request.getRemoteAddr());
        if (isTrusted(remote)) {
            String forwarded = request.getHeader(FORWARDED_FOR);
            if (forwarded != null && !forwarded.isBlank()) {
                String first = forwarded.split(",", 2)[0].trim();
                if (!first.isEmpty()) {
                    return first;
                }
            }
        }
        return remote == null || remote.isBlank() ? "unknown" : remote;
    }

    private boolean isTrusted(String address) {
        if (address == null || address.isBlank()) {
            return false;
        }
        for (String proxy : trustedProxies) {
            if (matches(address, proxy)) {
                return true;
            }
        }
        return false;
    }

    private static List<String> parse(String configured) {
        if (configured == null || configured.isBlank()) {
            return List.of();
        }
        List<String> result = new ArrayList<>();
        for (String raw : configured.split(",")) {
            String value = raw.trim();
            if (value.isEmpty()) {
                continue;
            }
            validate(value);
            result.add(value);
        }
        return List.copyOf(result);
    }

    private static void validate(String value) {
        if (!value.contains("/")) {
            if (ipv4(value) == null && !isIpv6(value)) {
                throw new IllegalArgumentException("可信代理格式非法：" + value);
            }
            return;
        }
        String[] parts = value.split("/", -1);
        if (parts.length != 2) {
            throw new IllegalArgumentException("可信代理格式非法：" + value);
        }
        Integer address = ipv4(parts[0]);
        int bits;
        try {
            bits = Integer.parseInt(parts[1]);
        } catch (NumberFormatException ex) {
            throw new IllegalArgumentException("可信代理格式非法：" + value);
        }
        if (address == null || bits < 0 || bits > 32) {
            throw new IllegalArgumentException("可信代理格式非法：" + value);
        }
    }

    private static boolean isIpv6(String value) {
        return value != null
                && value.contains(":")
                && value.matches("[0-9a-fA-F:.]+");
    }

    private static boolean matches(String address, String trusted) {
        if (!trusted.contains("/")) {
            return normalize(trusted).equalsIgnoreCase(normalize(address));
        }
        String[] parts = trusted.split("/", -1);
        Integer candidate = ipv4(address);
        Integer network = ipv4(parts[0]);
        if (candidate == null || network == null) {
            return false;
        }
        int bits = Integer.parseInt(parts[1]);
        int mask = bits == 0 ? 0 : (int) (0xFFFFFFFFL << (32 - bits));
        return (candidate & mask) == (network & mask);
    }

    private static Integer ipv4(String value) {
        if (value == null) {
            return null;
        }
        String[] parts = value.split("\\.", -1);
        if (parts.length != 4) {
            return null;
        }
        int result = 0;
        for (String part : parts) {
            if (part.isEmpty() || part.length() > 3) {
                return null;
            }
            int octet;
            try {
                octet = Integer.parseInt(part);
            } catch (NumberFormatException ex) {
                return null;
            }
            if (octet < 0 || octet > 255) {
                return null;
            }
            result = (result << 8) | octet;
        }
        return result;
    }

    private static String normalize(String value) {
        if (value == null) {
            return null;
        }
        String trimmed = value.trim();
        if (trimmed.startsWith("[") && trimmed.endsWith("]")) {
            return trimmed.substring(1, trimmed.length() - 1);
        }
        return trimmed;
    }
}
