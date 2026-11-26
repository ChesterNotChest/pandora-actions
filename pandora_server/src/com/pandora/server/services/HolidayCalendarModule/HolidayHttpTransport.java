package com.pandora.server.services.HolidayCalendarModule;


import java.nio.charset.StandardCharsets;

/**
 * 节假日来源的 HTTP 传输端口。
 *
 * <p>生产实现使用有连接/读取上限的 {@link java.net.http.HttpClient}；测试可注入
 * 内存替身，完全不访问外网。适配器只依赖本端口，因此两个第三方来源共享同一套
 * 超时、响应大小和错误边界。
 */
public interface HolidayHttpTransport {

    /**
     * 发起一次有界 GET。
     *
     * @param url 固定来源 URL；不接受调用方传入的任意地址
     * @throws HolidayCalendarSourceException 网络失败、超时或响应超过大小上限
     */
    Response get(String url) throws HolidayCalendarSourceException;

    /** 一次 HTTP 响应。body 不可变，避免适配器之间共享可变缓冲区。 */
    record Response(int status, byte[] body) {
        public Response {
            if (status < 100 || status > 599) {
                throw new IllegalArgumentException("HTTP 状态码非法: " + status);
            }
            body = body == null ? new byte[0] : body.clone();
        }

        @Override
        public byte[] body() {
            return body.clone();
        }

        public String textUtf8() {
            return new String(body, StandardCharsets.UTF_8);
        }
    }
}
