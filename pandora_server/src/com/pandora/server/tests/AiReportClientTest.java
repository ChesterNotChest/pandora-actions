package com.pandora.server.tests;

import com.pandora.server.requests.*;
import com.pandora.server.schema.Role;
import com.pandora.server.services.*;
import com.sun.net.httpserver.HttpServer;
import org.junit.jupiter.api.Test;
import tools.jackson.databind.json.JsonMapper;
import java.net.InetSocketAddress;
import java.nio.charset.StandardCharsets;
import java.time.LocalDate;
import java.util.List;
import java.util.concurrent.atomic.AtomicInteger;
import static org.junit.jupiter.api.Assertions.*;

class AiReportClientTest {
    @Test void compatibleRequestPreservesInputAndRejectsFailedOrTruncatedResponses() throws Exception {
        var json=JsonMapper.builder().build();
        var calls=new AtomicInteger();
        var captured=new java.util.concurrent.atomic.AtomicReference<String>();
        var authorization=new java.util.concurrent.atomic.AtomicReference<String>();
        var server=HttpServer.create(new InetSocketAddress("127.0.0.1",0),0);
        server.createContext("/compatible-mode/v1/chat/completions",exchange->{
            captured.set(new String(exchange.getRequestBody().readAllBytes(),StandardCharsets.UTF_8));
            authorization.set(exchange.getRequestHeaders().getFirst("Authorization"));
            int call=calls.incrementAndGet();
            String body=json.writeValueAsString(java.util.Map.of("choices",List.of(java.util.Map.of(
                    "finish_reason",call==2?"length":"stop","message",java.util.Map.of("content","原样模型输出")))));
            byte[] bytes=body.getBytes(StandardCharsets.UTF_8);
            exchange.sendResponseHeaders(call==3?503:200,bytes.length);
            try(var response=exchange.getResponseBody()){response.write(bytes);}
        });
        server.start();
        try {
            var client=new AiReportClient("http://127.0.0.1:"+server.getAddress().getPort()+"/compatible-mode/v1/",
                    "local-test-key","configured-model",32000,json);
            LocalDate day=LocalDate.of(2026,10,16);
            var input=new ReportInput(7,day,29,Role.EMPLOYEE,"INTJ",
                    List.of(new JournalView(9,"  原文\n@任务 23  ",7,day)));
            assertEquals("原样模型输出",client.generate(input));
            var body=json.readTree(captured.get());
            assertEquals("Bearer local-test-key",authorization.get());
            assertEquals("configured-model",body.path("model").asText());
            assertEquals(32000,body.path("max_tokens").asInt());
            assertEquals("json_object",body.path("response_format").path("type").asText());
            var context=json.readTree(body.path("messages").path(1).path("content").asText());
            assertEquals(29,context.path("age").asInt());
            assertEquals("INTJ",context.path("mbti").asText());
            assertEquals("  原文\n@任务 23  ",context.path("journals").path(0).path("content").asText());
            assertThrows(BusinessException.class,()->client.generate(input));
            assertEquals(2,calls.get());
            assertThrows(BusinessException.class,()->client.generate(input));
            assertEquals(3,calls.get());
            assertThrows(BusinessException.class,()->new AiReportClient("","","",32000,json).generate(input));
            assertEquals(3,calls.get());
        } finally { server.stop(0); }
    }
}
