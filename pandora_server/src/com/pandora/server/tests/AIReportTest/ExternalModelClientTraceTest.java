package com.pandora.server.tests.AIReportTest;
import com.pandora.server.services.AIReportModule.ExternalModelClient;
import com.pandora.server.services.shared.BusinessException;

import com.pandora.server.services.*;



import ch.qos.logback.classic.Logger;
import ch.qos.logback.classic.spi.ILoggingEvent;
import ch.qos.logback.core.read.ListAppender;
import com.sun.net.httpserver.HttpServer;
import org.junit.jupiter.api.Test;
import org.slf4j.LoggerFactory;
import org.slf4j.MDC;
import java.net.InetSocketAddress;
import java.nio.charset.StandardCharsets;
import static org.junit.jupiter.api.Assertions.*;

public class ExternalModelClientTraceTest {
    @Test
    void upstreamFailureLogsOnlySafeMetadata() throws Exception {
        for (int status : new int[]{500,200}) {
            String response=status==500 ? "PRIVATE_UPSTREAM_BODY Authorization: SECRET_KEY" :
                    "{\"choices\":[{\"message\":{\"tool_calls\":[]}}],\"private\":\"PRIVATE_UPSTREAM_BODY\"}";
            HttpServer server=server(status,response);
            Logger logger=(Logger)LoggerFactory.getLogger(ExternalModelClient.class);
            ListAppender<ILoggingEvent> appender=new ListAppender<>(); appender.start(); logger.addAppender(appender);
            MDC.put("reportAttempt","trace-http-test");
            try {
                ExternalModelClient client=client(server);
                assertThrows(BusinessException.class,()->client.revise("PRIVATE_SYSTEM","PRIVATE_JOURNAL"));
                String logs=appender.list.stream().map(ILoggingEvent::getFormattedMessage).reduce("",(a,b)->a+b);
                assertTrue(logs.contains("attempt=trace-http-test"));
                assertTrue(logs.contains("outcome=FAILED"));
                assertTrue(logs.contains("httpStatus="+status));
                assertFalse(logs.contains("PRIVATE_"));
                assertFalse(logs.contains("SECRET_KEY"));
                assertFalse(logs.contains("Authorization"));
            } finally {MDC.remove("reportAttempt");logger.detachAppender(appender);appender.stop();server.stop(0);}
        }
    }

    @Test
    void successfulToolCallLogsUsageWithoutArguments() throws Exception {
        String response="""
            {"choices":[{"finish_reason":"tool_calls","message":{"tool_calls":[
              {"type":"function","function":{"name":"revise_report","arguments":"{\\"recentAdvice\\":\\"- PRIVATE_REPORT\\"}"}}
            ]}}],"usage":{"prompt_tokens":123,"completion_tokens":45}}
            """;
        HttpServer server=server(200,response);
        Logger logger=(Logger)LoggerFactory.getLogger(ExternalModelClient.class);
        ListAppender<ILoggingEvent> capture=new ListAppender<>();capture.start();logger.addAppender(capture);
        try {
            assertTrue(client(server).revise("PRIVATE_SYSTEM","PRIVATE_JOURNAL").contains("recentAdvice"));
            String logs=capture.list.stream().map(ILoggingEvent::getFormattedMessage).reduce("",(a,b)->a+b);
            assertTrue(logs.contains("mode=revision"));assertTrue(logs.contains("tool=revise_report"));
            assertTrue(logs.contains("promptTokens=123"));assertTrue(logs.contains("completionTokens=45"));
            assertFalse(logs.contains("PRIVATE_"));assertFalse(logs.contains("SECRET_KEY"));
        } finally {logger.detachAppender(capture);capture.stop();server.stop(0);}
    }

    private static HttpServer server(int status,String body) throws Exception {
        HttpServer server=HttpServer.create(new InetSocketAddress("127.0.0.1",0),0);
        server.createContext("/v1/chat/completions",exchange->{
            exchange.getRequestBody().readAllBytes();
            byte[] bytes=body.getBytes(StandardCharsets.UTF_8);
            exchange.sendResponseHeaders(status,bytes.length);
            try(var out=exchange.getResponseBody()){out.write(bytes);}
        });
        server.start();return server;
    }
    private static ExternalModelClient client(HttpServer server) {
        return new ExternalModelClient("http://127.0.0.1:"+server.getAddress().getPort()+"/v1","SECRET_KEY","test-model",1024,"json_object",2,3);
    }
}
