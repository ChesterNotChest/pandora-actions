package com.pandora.server.tests;

import com.pandora.server.controller.UserRequestJsonStrictness;
import com.pandora.server.requests.AuthDtos;
import com.pandora.server.requests.UserDtos;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import tools.jackson.core.JacksonException;
import tools.jackson.databind.json.JsonMapper;

import java.time.LocalDate;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 用户请求体的反序列化合同：未知字段与生日空串都明确失败。
 *
 * <p>两条曾经在规格与实现之间漂移过（规格写「拒绝」、运行时静默忽略/读成
 * {@code null}）。严格性由只针对三个用户写入形状的 deserializer modifier 提供，
 * 不是全局 Jackson 开关；这里用与生产同一份配置钉住用户形状，同时验证
 * 非用户请求仍保持宽容。
 */
class UserRequestJsonContractTest {

    private final JsonMapper json = configuredMapper();

    private static JsonMapper configuredMapper() {
        JsonMapper.Builder builder = JsonMapper.builder().findAndAddModules();
        UserRequestJsonStrictness.configure(builder);
        return builder.build();
    }

    @Test
    @DisplayName("本人资料请求携带身份/职位/生日字段：整单拒绝，不静默丢弃")
    void unknownFieldsOnSelfUpdateAreRejected() {
        String body = "{\"realName\":\"不应写入\",\"idCard\":\"110101199001011234\","
                + "\"position\":\"部门老总\",\"birthday\":\"1990-01-01\",\"email\":\"me@example.com\"}";

        assertThrows(
                JacksonException.class,
                () -> json.readValue(body, UserDtos.SelfUpdateRequest.class),
                "多传身份/职位/生日字段必须明确失败，不能看起来保存成功");
        assertTrue(
                java.util.Arrays.stream(UserDtos.SelfUpdateRequest.class.getRecordComponents())
                        .noneMatch(c -> c.getName().equals("realName") || c.getName().equals("idCard")
                                || c.getName().equals("position") || c.getName().equals("birthday")),
                "自助形状不接收身份、职位与生日字段");
    }

    @Test
    @DisplayName("本人资料请求单独携带生日：作为未知字段拒绝")
    void birthdayOnSelfUpdateIsRejected() {
        assertThrows(
                JacksonException.class,
                () -> json.readValue("{\"birthday\":\"1990-01-01\"}", UserDtos.SelfUpdateRequest.class),
                "生日已退出本人可写形状，携带即拒绝");
    }

    @Test
    @DisplayName("请求携带已删除的 age：新增与更新都拒绝")
    void legacyAgeIsRejected() {
        assertThrows(
                JacksonException.class,
                () -> json.readValue("{\"age\":28,\"email\":\"a@example.com\"}", UserDtos.UpdateRequest.class));
        assertThrows(
                JacksonException.class,
                () -> json.readValue(
                        "{\"age\":28,\"username\":\"u\",\"realName\":\"名字\",\"position\":\"员工\"}",
                        UserDtos.CreateRequest.class));
    }

    @Test
    @DisplayName("生日空串/空白：被拒绝，不读成 null")
    void blankBirthdayIsRejected() {
        assertThrows(
                JacksonException.class,
                () -> json.readValue("{\"birthday\":\"\"}", UserDtos.UpdateRequest.class));
        assertThrows(
                JacksonException.class,
                () -> json.readValue("{\"birthday\":\"   \"}", UserDtos.UpdateRequest.class));
        assertThrows(
                JacksonException.class,
                () -> json.readValue("{\"birthday\":\"\"}", UserDtos.SelfUpdateRequest.class));
    }

    @Test
    @DisplayName("生日缺省或 null：保持原值；合法日期照常解析")
    void nullAndValidBirthdayStillWork() {
        assertNull(json.readValue("{}", UserDtos.UpdateRequest.class).birthday());
        assertNull(json.readValue("{\"birthday\":null}", UserDtos.UpdateRequest.class).birthday());
        assertEquals(
                LocalDate.of(1990, 1, 1),
                json.readValue("{\"birthday\":\"1990-01-01\"}", UserDtos.UpdateRequest.class).birthday());
    }

    @Test
    @DisplayName("非用户请求仍忽略未知字段：严格性没有扩大到全局")
    void nonUserRequestsKeepUnknownFieldCompatibility() {
        AuthDtos.LoginRequest login = json.readValue(
                "{\"username\":\"zhangsan\",\"password\":\"secret\",\"unexpected\":true}",
                AuthDtos.LoginRequest.class);

        assertEquals("zhangsan", login.username());
        assertEquals("secret", login.password());
    }
}
