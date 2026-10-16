package com.pandora.server.tests;

import com.pandora.server.services.*;
import org.junit.jupiter.api.Test;
import static org.junit.jupiter.api.Assertions.*;

class ReportValidatorTest {
    private final ReportValidator validator=new ReportValidator();
    private String valid(String value) {
        return "{\"portrait\":\""+value+"\",\"recentAdvice\":\"- 近期建议\",\"careerAdvice\":\"- 职业建议\"}";
    }
    @Test void fixedKeysAndBulletLimitsAreStrictAndUnicodeAware() {
        assertEquals("- 原文",validator.validate(valid("- 原文")).portrait());
        assertDoesNotThrow(()->validator.validate(valid("- "+"😀".repeat(78))));
        for(String output:new String[]{"[]","{}",valid("- x")+" {}",
                valid("- x").replace("\"portrait\":", "\"portrait\":\"- 重复\",\"portrait\":"),
                valid("- x").replace("\"portrait\"","\"other\""),valid(""),valid("普通段落"),valid("- "),
                valid("- "+"😀".repeat(79)),valid("- x\\n"),valid("- # 标题"),valid("- ```代码```"),
                valid("- a\\n- b\\n- c\\n- d\\n- e\\n- f\\n- g"),
                valid("- x").replace("\"- x\"","null"),valid("- x").replace("\"- x\"","123")}) {
            assertEquals("AI_UPSTREAM_FAILED",assertThrows(BusinessException.class,()->validator.validate(output)).code(),output);
        }
    }
}
