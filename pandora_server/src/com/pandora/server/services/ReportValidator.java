package com.pandora.server.services;

import com.pandora.server.requests.ReportContent;
import org.springframework.stereotype.Component;
import tools.jackson.core.StreamReadFeature;
import tools.jackson.databind.DeserializationFeature;
import tools.jackson.databind.json.JsonMapper;
import java.util.Map;

@Component
public class ReportValidator {
    private final JsonMapper json=JsonMapper.builder().enable(StreamReadFeature.STRICT_DUPLICATE_DETECTION)
            .enable(DeserializationFeature.FAIL_ON_TRAILING_TOKENS).build();
    public ReportContent validate(String output) {
        try {
            Map<?,?> values=json.readValue(output,Map.class);
            if(values.size()!=3 || !values.keySet().equals(java.util.Set.of("portrait","recentAdvice","careerAdvice")))
                throw new IllegalArgumentException();
            return new ReportContent(field(values.get("portrait")),field(values.get("recentAdvice")),field(values.get("careerAdvice")));
        } catch(RuntimeException ex) { throw failed(); }
    }
    private String field(Object value) {
        if(!(value instanceof String text) || text.isBlank() || text.codePointCount(0,text.length())>500)
            throw new IllegalArgumentException();
        String[] lines=text.split("\n",-1);
        if(lines.length<1 || lines.length>6) throw new IllegalArgumentException();
        for(String line:lines) {
            if(!line.startsWith("- ") || line.substring(2).isBlank() || line.codePointCount(0,line.length())>80
                    || line.indexOf('\r')>=0 || line.contains("```") || line.contains("|"))
                throw new IllegalArgumentException();
            String item=line.substring(2).stripLeading();
            if(item.startsWith("#")) throw new IllegalArgumentException();
        }
        return text;
    }
    public static BusinessException failed() {
        return new BusinessException("AI_UPSTREAM_FAILED",502,"报告生成失败",Map.of());
    }
}
