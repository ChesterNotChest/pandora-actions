package com.pandora.server.services;

import jakarta.servlet.http.HttpServletRequest;

/**
 * 解析请求的来源标识。频控的来源维度用的就是它。
 *
 * <h2>只在自己人后面才信转发头</h2>
 *
 * <p>{@code X-Forwarded-For} 是客户端随手可写的：无条件采信它，攻击者只要
 * 每次换一个值，来源维度的频控就形同虚设。故这里只在<b>直接对端是内网或
 * 回环地址</b>时才采信转发头的第一段 —— 那种情况下请求确实是从我们自己的
 * 反向代理进来的。
 *
 * <p>这不等于完整的可信代理链校验。代理链的配置与信任边界见部署规格；
 * 本类只做「不为攻击者提供伪造来源」这一件事。
 */
public final class ClientAddress {

    private ClientAddress() {
        // 工具类，不实例化。
    }

    private static final String FORWARDED_FOR = "X-Forwarded-For";

    /**
     * 取来源标识。
     *
     * @param request 当前请求
     * @return 来源地址；无法判定时返回固定的占位值，使频控仍然生效
     */
    public static String of(HttpServletRequest request) {
        if (request == null) {
            return "unknown";
        }
        String remote = request.getRemoteAddr();
        if (isInternal(remote)) {
            String forwarded = request.getHeader(FORWARDED_FOR);
            if (forwarded != null && !forwarded.isBlank()) {
                // 取第一段：最靠近客户端的那个地址。
                String first = forwarded.split(",")[0].trim();
                if (!first.isEmpty()) {
                    return first;
                }
            }
        }
        return remote == null || remote.isBlank() ? "unknown" : remote;
    }

    /**
     * 是否内网或回环。
     *
     * <p>IPv4 私有段、回环段，以及 IPv6 回环与唯一本地地址。
     * 判断放在字符串层面，不做 DNS 反查 —— 反查会被伪造的 PTR 记录牵着走。
     */
    private static boolean isInternal(String address) {
        if (address == null || address.isBlank()) {
            return false;
        }
        if ("::1".equals(address) || address.startsWith("fc") || address.startsWith("fd")
                || address.startsWith("fe80")) {
            return true;
        }
        if (address.startsWith("10.") || address.startsWith("192.168.")
                || address.startsWith("127.")) {
            return true;
        }
        if (address.startsWith("172.")) {
            String[] parts = address.split("\\.");
            if (parts.length > 1) {
                try {
                    int second = Integer.parseInt(parts[1]);
                    return second >= 16 && second <= 31;
                } catch (NumberFormatException ignored) {
                    return false;
                }
            }
        }
        return false;
    }
}
