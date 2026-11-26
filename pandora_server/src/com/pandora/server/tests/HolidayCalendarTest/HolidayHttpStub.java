package com.pandora.server.tests.HolidayCalendarTest;

import com.pandora.server.tests.*;

import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarSourceException;
import com.pandora.server.services.HolidayCalendarModule.HolidayHttpTransport;

import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/** 可注入的 HTTP 替身：按 URL 返回固定响应，并记录请求次数。 */
final class HolidayHttpStub implements HolidayHttpTransport {

    private final Map<String, Response> responses = new LinkedHashMap<>();
    private final List<String> requests = new ArrayList<>();
    private RuntimeException failure;

    void on(String url, int status, String body) {
        responses.put(url, new Response(status, body.getBytes(StandardCharsets.UTF_8)));
    }

    void failWith(RuntimeException failure) {
        this.failure = failure;
    }

    void recover() {
        this.failure = null;
    }

    int requestCount() {
        return requests.size();
    }

    List<String> requests() {
        return List.copyOf(requests);
    }

    @Override
    public Response get(String url) {
        requests.add(url);
        if (failure != null) {
            throw failure;
        }
        Response response = responses.get(url);
        if (response == null) {
            throw new HolidayCalendarSourceException("测试 HTTP 替身没有配置: " + url);
        }
        return response;
    }
}
