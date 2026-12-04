package com.pandora.server.tests.CustomerUserTest;

import com.pandora.server.requests.CustomerDtos;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.ActiveProfiles;
import tools.jackson.databind.ObjectMapper;

import java.time.Instant;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 真实 JSON 反序列化的收回时间三态：缺键=保持、显式 null=清空、非空=设置；
 * 输入带偏移可解析，超过 3 位小数被拒。使用应用真实的 ObjectMapper
 * （含 ApiTimeJsonConfig 的严格时刻规则）。
 */
@SpringBootTest
@ActiveProfiles("test")
public class CustomerUserWriteSerializationTest {

    @Autowired ObjectMapper objectMapper;

    private CustomerDtos.CustomerUserWrite read(String json) throws Exception {
        return objectMapper.readValue(json, CustomerDtos.CustomerUserWrite.class);
    }

    @Test
    @DisplayName("缺 revokeAt 键时 present=false 且值保持原语义")
    void missingKeyIsAbsent() throws Exception {
        CustomerDtos.CustomerUserWrite write =
                read("{\"canViewContact\":true,\"canViewMembership\":false}");
        assertTrue(write.isCanViewContact());
        assertFalse(write.isCanViewMembership());
        assertFalse(write.hasRevokeAt());
        assertNull(write.getRevokeAt());
    }

    @Test
    @DisplayName("显式 null 时 present=true 且值为空（清空语义）")
    void explicitNullIsPresentAndEmpty() throws Exception {
        CustomerDtos.CustomerUserWrite write =
                read("{\"canViewContact\":false,\"revokeAt\":null}");
        assertTrue(write.hasRevokeAt());
        assertNull(write.getRevokeAt());
    }

    @Test
    @DisplayName("非空时间 present=true 且按同一瞬时保存，偏移可解析")
    void nonEmptyTimeIsPresentAndOffsetParsed() throws Exception {
        CustomerDtos.CustomerUserWrite zulu =
                read("{\"revokeAt\":\"2026-05-06T07:08:09.123Z\"}");
        assertTrue(zulu.hasRevokeAt());
        assertEquals(Instant.parse("2026-05-06T07:08:09.123Z"), zulu.getRevokeAt());

        CustomerDtos.CustomerUserWrite offset =
                read("{\"revokeAt\":\"2026-05-06T15:08:09.123+08:00\"}");
        assertTrue(offset.hasRevokeAt());
        assertEquals(Instant.parse("2026-05-06T07:08:09.123Z"), offset.getRevokeAt());
    }

    @Test
    @DisplayName("超过 3 位小数被拒；无偏移本地时间被拒")
    void beyondMillisAndMissingOffsetRejected() {
        assertThrows(tools.jackson.core.JacksonException.class,
                () -> read("{\"revokeAt\":\"2026-05-06T07:08:09.1234Z\"}"));
        assertThrows(tools.jackson.core.JacksonException.class,
                () -> read("{\"revokeAt\":\"2026-05-06T07:08:09\"}"));
    }
}
