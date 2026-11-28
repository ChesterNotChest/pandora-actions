package com.pandora.server.tests.DailyItemTest;


import com.pandora.server.controller.ApiTimeJsonConfig;
import com.pandora.server.controller.DailyItemController;
import com.pandora.server.controller.DailyItemRequestJsonStrictness;
import com.pandora.server.requests.DailyItemCreateRequest;
import com.pandora.server.requests.DailyItemEditRequest;
import com.pandora.server.requests.DailyItemView;
import com.pandora.server.schema.Role;
import com.pandora.server.services.shared.ApiException;
import com.pandora.server.services.DailyItemService;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import com.pandora.server.services.PermissionService;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest;
import org.springframework.context.annotation.Import;
import org.springframework.http.MediaType;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;

import java.time.Instant;
import java.time.OffsetDateTime;
import java.util.List;

import static org.hamcrest.Matchers.containsString;
import static org.hamcrest.Matchers.not;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.clearInvocations;
import static org.mockito.Mockito.doNothing;
import static org.mockito.Mockito.doReturn;
import static org.mockito.Mockito.doThrow;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.patch;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;

/** 每日事项 HTTP 契约：Bearer 身份、严格请求体、统一错误与最小响应。 */
@WebMvcTest(controllers = DailyItemController.class)
@Import({ApiTimeJsonConfig.class, DailyItemRequestJsonStrictness.class})
public class DailyItemApiTest {

    private static final long 员工 = 5L;
    private static final String AUTHORIZATION = "Bearer daily-item-api-token";
    private static final String VALID_BODY = """
            {"content":"写周报","start_time":"2026-11-04T14:30:45.123+08:00"}
            """;
    private static final String RANGE_QUERY = "2026-11-04T00:00:00+08:00";
    private static final String RANGE_END = "2026-11-05T00:00:00+08:00";
    private static final Instant FROM = Instant.parse("2026-11-03T16:00:00Z");
    private static final Instant TO = Instant.parse("2026-11-04T16:00:00Z");
    private static final DailyItemView SAMPLE = new DailyItemView(
            1L, "写周报", Instant.parse("2026-11-04T06:30:45.123Z"));

    @Autowired
    private MockMvc mockMvc;

    @MockitoBean
    private DailyItemService dailyItems;

    @MockitoBean
    private PermissionService permissions;

    @BeforeEach
    void authenticate() {
        when(permissions.currentActor(any())).thenAnswer(invocation -> {
            String token = invocation.getArgument(0);
            if (token == null || token.isBlank()) {
                throw ApiException.unauthenticated();
            }
            return new UserFact(员工, Role.ADMIN);
        });
    }

    @Test
    @DisplayName("跨天结束时刻经 HTTP 解析并在响应中返回")
    void createAcceptsAndReturnsEndTime() throws Exception {
        Instant end = Instant.parse("2026-11-05T09:45:00Z");
        when(dailyItems.create(eq(员工), any())).thenReturn(
                new DailyItemView(1L, "跨天", FROM, end));
        mockMvc.perform(post(DailyItemController.BASE_PATH)
                        .header(DailyItemController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"content":"跨天","start_time":"2026-11-04T00:00:00+08:00","end_time":"2026-11-05T17:45:00+08:00"}
                                """))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.end_time").value("2026-11-05T09:45:00.000Z"));
        ArgumentCaptor<DailyItemCreateRequest> captor = ArgumentCaptor.forClass(DailyItemCreateRequest.class);
        verify(dailyItems).create(eq(员工), captor.capture());
        assertEquals(end, captor.getValue().endTime().toInstant());
    }

    @Test
    @DisplayName("四个接口都要求 Bearer 身份")
    void allEndpointsRequireAuthorization() throws Exception {
        List<MockHttpServletRequestBuilder> requests = List.of(
                get(DailyItemController.BASE_PATH)
                        .param("start_time_from", RANGE_QUERY)
                        .param("start_time_to", RANGE_END),
                post(DailyItemController.BASE_PATH)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(VALID_BODY),
                patch(DailyItemController.BASE_PATH + "/1")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(VALID_BODY),
                delete(DailyItemController.BASE_PATH + "/1"));
        for (MockHttpServletRequestBuilder request : requests) {
            mockMvc.perform(request)
                    .andExpect(status().isUnauthorized())
                    .andExpect(jsonPath("$.success").value(false))
                    .andExpect(jsonPath("$.error.code").value("UNAUTHENTICATED"));
        }
        verifyNoInteractions(dailyItems);
    }

    @Test
    @DisplayName("范围参数缺失时仍先校验 Bearer 身份，不改变认证顺序")
    void missingRangeParamsStillAuthenticateFirst() throws Exception {
        mockMvc.perform(get(DailyItemController.BASE_PATH))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.error.code").value("UNAUTHENTICATED"));
        verifyNoInteractions(dailyItems);
    }

    @Test
    @DisplayName("创建返回最小形状，owner 只取认证身份")
    void createReturnsMinimalShape() throws Exception {
        when(dailyItems.create(eq(员工), any())).thenReturn(SAMPLE);

        mockMvc.perform(post(DailyItemController.BASE_PATH)
                        .header(DailyItemController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(VALID_BODY))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.success").value(true))
                .andExpect(jsonPath("$.data.id").value(1))
                .andExpect(jsonPath("$.data.content").value("写周报"))
                .andExpect(jsonPath("$.data.start_time").value("2026-11-04T06:30:45.123Z"))
                .andExpect(jsonPath("$.data.owner_id").doesNotExist())
                .andExpect(jsonPath("$.data.ownerId").doesNotExist())
                .andExpect(jsonPath("$.data.created_at").doesNotExist())
                .andExpect(jsonPath("$.data.updated_at").doesNotExist());

        ArgumentCaptor<DailyItemCreateRequest> captor = ArgumentCaptor.forClass(DailyItemCreateRequest.class);
        verify(dailyItems).create(eq(员工), captor.capture());
        assertEquals("写周报", captor.getValue().content());
        assertEquals(Instant.parse("2026-11-04T06:30:45.123Z"),
                captor.getValue().startTime().toInstant());
    }

    @Test
    @DisplayName("内容按 trim 后长度校验，200 接受、空白和 201 拒绝")
    void createValidatesContentLengthBoundaries() throws Exception {
        when(dailyItems.create(eq(员工), any())).thenReturn(SAMPLE);

        mockMvc.perform(post(DailyItemController.BASE_PATH)
                        .header(DailyItemController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"content":"   ","start_time":"2026-11-04T14:30:45.123+08:00"}
                                """))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.content").exists());

        mockMvc.perform(post(DailyItemController.BASE_PATH)
                        .header(DailyItemController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"content":"%s","start_time":"2026-11-04T14:30:45.123+08:00"}
                                """.formatted("a".repeat(201))))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.content").exists());
        verifyNoInteractions(dailyItems);

        mockMvc.perform(post(DailyItemController.BASE_PATH)
                        .header(DailyItemController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"content":"%s","start_time":"2026-11-04T14:30:45.123+08:00"}
                                """.formatted("b".repeat(200))))
                .andExpect(status().isOk());
        verify(dailyItems).create(eq(员工), any());

        clearInvocations(dailyItems);
        mockMvc.perform(post(DailyItemController.BASE_PATH)
                        .header(DailyItemController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"content":"  %s  ","start_time":"2026-11-04T14:30:45.123+08:00"}
                                """.formatted("c".repeat(200))))
                .andExpect(status().isOk());
        ArgumentCaptor<DailyItemCreateRequest> captor = ArgumentCaptor.forClass(DailyItemCreateRequest.class);
        verify(dailyItems).create(eq(员工), captor.capture());
        assertEquals(200, captor.getValue().content().length());
    }

    @Test
    @DisplayName("请求体时间缺少偏移或超过毫秒被拒绝")
    void createRejectsTimeWithoutOffsetOrExcessPrecision() throws Exception {
        for (String startTime : List.of("2026-11-04T14:30:45", "2026-11-04T14:30:45.1234+08:00")) {
            mockMvc.perform(post(DailyItemController.BASE_PATH)
                            .header(DailyItemController.AUTHORIZATION_HEADER, AUTHORIZATION)
                            .contentType(MediaType.APPLICATION_JSON)
                            .content("""
                                    {"content":"写周报","start_time":"%s"}
                                    """.formatted(startTime)))
                    .andExpect(status().isBadRequest())
                    .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                    .andExpect(jsonPath("$.error.fields.body").exists());
        }
        verifyNoInteractions(dailyItems);
    }

    @Test
    @DisplayName("请求体 owner 和未知字段被拒绝")
    void createRejectsOwnerAndUnknownFields() throws Exception {
        List<String> bodies = List.of(
                "{\"content\":\"写周报\",\"start_time\":\"2026-11-04T14:30:45.123+08:00\",\"owner_id\":999}",
                "{\"content\":\"写周报\",\"start_time\":\"2026-11-04T14:30:45.123+08:00\",\"ownerId\":999}",
                "{\"content\":\"写周报\",\"start_time\":\"2026-11-04T14:30:45.123+08:00\",\"created_at\":\"2026-11-04T06:30:45.123Z\"}",
                "{\"content\":\"写周报\",\"start_time\":\"2026-11-04T14:30:45.123+08:00\",\"disabled\":true}");
        for (String body : bodies) {
            mockMvc.perform(post(DailyItemController.BASE_PATH)
                            .header(DailyItemController.AUTHORIZATION_HEADER, AUTHORIZATION)
                            .contentType(MediaType.APPLICATION_JSON)
                            .content(body))
                    .andExpect(status().isBadRequest())
                    .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"));
        }
        verifyNoInteractions(dailyItems);
    }

    @Test
    @DisplayName("PATCH 请求体 owner 和未知字段被拒绝")
    void patchRejectsOwnerAndUnknownFields() throws Exception {
        List<String> bodies = List.of(
                "{\"content\":\"改内容\",\"owner_id\":999}",
                "{\"content\":\"改内容\",\"ownerId\":999}");
        for (String body : bodies) {
            mockMvc.perform(patch(DailyItemController.BASE_PATH + "/1")
                            .header(DailyItemController.AUTHORIZATION_HEADER, AUTHORIZATION)
                            .contentType(MediaType.APPLICATION_JSON)
                            .content(body))
                    .andExpect(status().isBadRequest())
                    .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"));
        }
        verifyNoInteractions(dailyItems);
    }

    @Test
    @DisplayName("查询 owner 参数被忽略，仍以认证 actor 调用 Service")
    void queryOwnerParameterIsIgnored() throws Exception {
        when(dailyItems.list(eq(员工), any(), any())).thenReturn(List.of(SAMPLE));

        mockMvc.perform(get(DailyItemController.BASE_PATH)
                        .header(DailyItemController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .param("start_time_from", RANGE_QUERY)
                        .param("start_time_to", RANGE_END)
                        .param("owner_id", "999")
                        .param("ownerId", "999"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data[0].id").value(1));

        verify(dailyItems).list(eq(员工), eq(FROM), eq(TO));
    }

    @Test
    @DisplayName("多段 owner 路径不匹配任何每日事项接口")
    void ownerPathSegmentHasNoRoute() throws Exception {
        String path = DailyItemController.BASE_PATH + "/999/1";
        for (MockHttpServletRequestBuilder request : List.of(get(path), post(path), patch(path), delete(path))) {
            mockMvc.perform(request
                        .header(DailyItemController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(VALID_BODY))
                .andExpect(status().isNotFound());
        }
        verifyNoInteractions(dailyItems);
    }

    @Test
    @DisplayName("空 PATCH 在 Web 层被拒绝")
    void patchRequiresAtLeastOneField() throws Exception {
        for (String body : List.of("{}", "{\"content\":null}", "{\"start_time\":null}")) {
            mockMvc.perform(patch(DailyItemController.BASE_PATH + "/1")
                            .header(DailyItemController.AUTHORIZATION_HEADER, AUTHORIZATION)
                            .contentType(MediaType.APPLICATION_JSON)
                            .content(body))
                    .andExpect(status().isBadRequest())
                    .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"));
        }
        verifyNoInteractions(dailyItems);
    }

    @Test
    @DisplayName("PATCH 只带 start_time 成功，content 保持 null")
    void patchWithOnlyStartTimeSucceeds() throws Exception {
        when(dailyItems.edit(eq(员工), eq(1L), any())).thenReturn(SAMPLE);

        mockMvc.perform(patch(DailyItemController.BASE_PATH + "/1")
                        .header(DailyItemController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"start_time":"2026-11-05T14:30:45.123+08:00"}
                                """))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.id").value(1));

        ArgumentCaptor<DailyItemEditRequest> captor = ArgumentCaptor.forClass(DailyItemEditRequest.class);
        verify(dailyItems).edit(eq(员工), eq(1L), captor.capture());
        assertNull(captor.getValue().content());
        assertEquals(OffsetDateTime.parse("2026-11-05T14:30:45.123+08:00"),
                captor.getValue().startTime());
    }

    @Test
    @DisplayName("PATCH content=null 且带 start_time 成功")
    void patchWithNullContentAndStartTimeSucceeds() throws Exception {
        when(dailyItems.edit(eq(员工), eq(1L), any())).thenReturn(SAMPLE);

        mockMvc.perform(patch(DailyItemController.BASE_PATH + "/1")
                        .header(DailyItemController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"content":null,"start_time":"2026-11-05T14:30:45.123+08:00"}
                                """))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.id").value(1));

        ArgumentCaptor<DailyItemEditRequest> captor = ArgumentCaptor.forClass(DailyItemEditRequest.class);
        verify(dailyItems).edit(eq(员工), eq(1L), captor.capture());
        assertNull(captor.getValue().content());
        assertEquals(OffsetDateTime.parse("2026-11-05T14:30:45.123+08:00"),
                captor.getValue().startTime());
    }

    @Test
    @DisplayName("PATCH 显式空白 content 被拒绝")
    void patchRejectsBlankContent() throws Exception {
        for (String body : List.of(
                "{\"content\":\"   \"}",
                "{\"content\":\"\"}",
                "{\"content\":\"\\t\"}",
                "{\"content\":\"   \",\"start_time\":\"2026-11-05T14:30:45.123+08:00\"}")) {
            mockMvc.perform(patch(DailyItemController.BASE_PATH + "/1")
                            .header(DailyItemController.AUTHORIZATION_HEADER, AUTHORIZATION)
                            .contentType(MediaType.APPLICATION_JSON)
                            .content(body))
                    .andExpect(status().isBadRequest())
                    .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"));
        }
        verifyNoInteractions(dailyItems);
    }

    @Test
    @DisplayName("PATCH 只带 content 成功，start_time 保持 null")
    void patchWithOnlyContentSucceeds() throws Exception {
        when(dailyItems.edit(eq(员工), eq(1L), any())).thenReturn(SAMPLE);

        mockMvc.perform(patch(DailyItemController.BASE_PATH + "/1")
                        .header(DailyItemController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"content\":\"新内容\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.id").value(1));

        ArgumentCaptor<DailyItemEditRequest> captor = ArgumentCaptor.forClass(DailyItemEditRequest.class);
        verify(dailyItems).edit(eq(员工), eq(1L), captor.capture());
        assertEquals("新内容", captor.getValue().content());
        assertNull(captor.getValue().startTime());
    }

    @Test
    @DisplayName("范围参数缺失、格式错误或倒置都返回 400")
    void rangeRequiresBothBoundsAndFromBeforeTo() throws Exception {
        mockMvc.perform(get(DailyItemController.BASE_PATH)
                        .header(DailyItemController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .param("start_time_to", RANGE_END))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.start_time_from").exists());

        mockMvc.perform(get(DailyItemController.BASE_PATH)
                        .header(DailyItemController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .param("start_time_from", RANGE_QUERY))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.start_time_to").exists());

        mockMvc.perform(get(DailyItemController.BASE_PATH)
                        .header(DailyItemController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .param("start_time_from", "2026/11/04")
                        .param("start_time_to", RANGE_END))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.start_time_from").exists());

        for (String end : List.of(RANGE_QUERY, "2026-11-03T00:00:00+08:00")) {
            mockMvc.perform(get(DailyItemController.BASE_PATH)
                            .header(DailyItemController.AUTHORIZATION_HEADER, AUTHORIZATION)
                            .param("start_time_from", RANGE_QUERY)
                            .param("start_time_to", end))
                    .andExpect(status().isBadRequest())
                    .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                    .andExpect(jsonPath("$.error.fields.start_time_to").exists());
        }
        verifyNoInteractions(dailyItems);
    }

    @Test
    @DisplayName("空范围成功返回空数组")
    void emptyRangeReturnsEmptyArray() throws Exception {
        when(dailyItems.list(eq(员工), eq(FROM), eq(TO))).thenReturn(List.of());

        mockMvc.perform(get(DailyItemController.BASE_PATH)
                        .header(DailyItemController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .param("start_time_from", RANGE_QUERY)
                        .param("start_time_to", RANGE_END))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.success").value(true))
                .andExpect(jsonPath("$.data").isArray())
                .andExpect(jsonPath("$.data").isEmpty());
    }

    @Test
    @DisplayName("PATCH 与 DELETE 成功响应使用统一形状")
    void patchAndDeleteReturnUnifiedResponses() throws Exception {
        when(dailyItems.edit(eq(员工), eq(1L), any())).thenReturn(
                new DailyItemView(1L, "改内容", SAMPLE.startTime()));
        doNothing().when(dailyItems).delete(员工, 1L);

        mockMvc.perform(patch(DailyItemController.BASE_PATH + "/1")
                        .header(DailyItemController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"content\":\"改内容\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.id").value(1))
                .andExpect(jsonPath("$.data.content").value("改内容"))
                .andExpect(jsonPath("$.data.start_time").value("2026-11-04T06:30:45.123Z"));

        mockMvc.perform(delete(DailyItemController.BASE_PATH + "/1")
                        .header(DailyItemController.AUTHORIZATION_HEADER, AUTHORIZATION))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.success").value(true))
                .andExpect(jsonPath("$.data").isEmpty());

        verify(dailyItems).edit(eq(员工), eq(1L), any());
        verify(dailyItems).delete(员工, 1L);
    }

    @Test
    @DisplayName("非本人修改/删除返回 403 且响应不含目标内容")
    void nonOwnerPatchAndDeleteReturnForbidden() throws Exception {
        when(dailyItems.edit(eq(员工), eq(1L), any())).thenThrow(ApiException.forbidden());
        doThrow(ApiException.forbidden()).when(dailyItems).delete(员工, 1L);

        mockMvc.perform(patch(DailyItemController.BASE_PATH + "/1")
                        .header(DailyItemController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"content\":\"secret-content\"}"))
                .andExpect(status().isForbidden())
                .andExpect(jsonPath("$.error.code").value("FORBIDDEN"))
                .andExpect(content().string(not(containsString("secret-content"))));

        mockMvc.perform(delete(DailyItemController.BASE_PATH + "/1")
                        .header(DailyItemController.AUTHORIZATION_HEADER, AUTHORIZATION))
                .andExpect(status().isForbidden())
                .andExpect(jsonPath("$.error.code").value("FORBIDDEN"));
    }

    @Test
    @DisplayName("删除不存在事项返回 404")
    void deleteMissingReturnsNotFound() throws Exception {
        doThrow(ApiException.dailyItemNotFound()).when(dailyItems).delete(员工, 1L);

        mockMvc.perform(delete(DailyItemController.BASE_PATH + "/1")
                        .header(DailyItemController.AUTHORIZATION_HEADER, AUTHORIZATION))
                .andExpect(status().isNotFound())
                .andExpect(jsonPath("$.error.code").value("NOT_FOUND"));
    }

    @Test
    @DisplayName("参数、认证、权限、不存在失败都使用统一响应体")
    void errorsUseUnifiedResponseShape() throws Exception {
        mockMvc.perform(post(DailyItemController.BASE_PATH)
                        .header(DailyItemController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"content\":\"   \",\"start_time\":\"2026-11-04T14:30:45.123+08:00\"}"))
                .andExpect(DailyItemApiTest::assertSanitizedError)
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.success").value(false))
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.content").exists());

        mockMvc.perform(get(DailyItemController.BASE_PATH)
                        .param("start_time_from", RANGE_QUERY)
                        .param("start_time_to", RANGE_END))
                .andExpect(DailyItemApiTest::assertSanitizedError)
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.success").value(false))
                .andExpect(jsonPath("$.error.code").value("UNAUTHENTICATED"))
                .andExpect(jsonPath("$.error.fields").exists());

        when(dailyItems.edit(eq(员工), eq(1L), any())).thenThrow(ApiException.forbidden());
        mockMvc.perform(patch(DailyItemController.BASE_PATH + "/1")
                        .header(DailyItemController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"content\":\"改内容\"}"))
                .andExpect(DailyItemApiTest::assertSanitizedError)
                .andExpect(status().isForbidden())
                .andExpect(jsonPath("$.success").value(false))
                .andExpect(jsonPath("$.error.code").value("FORBIDDEN"))
                .andExpect(jsonPath("$.error.fields").exists());

        doThrow(ApiException.dailyItemNotFound()).when(dailyItems).delete(员工, 1L);
        mockMvc.perform(delete(DailyItemController.BASE_PATH + "/1")
                        .header(DailyItemController.AUTHORIZATION_HEADER, AUTHORIZATION))
                .andExpect(DailyItemApiTest::assertSanitizedError)
                .andExpect(status().isNotFound())
                .andExpect(jsonPath("$.success").value(false))
                .andExpect(jsonPath("$.error.code").value("NOT_FOUND"))
                .andExpect(jsonPath("$.error.fields").exists());
    }

    @Test
    @DisplayName("带 ADMIN 角色的 UserFact 只把 id 转给 Service")
    void controllerForwardsOnlyActorId() throws Exception {
        doReturn(new UserFact(77L, Role.ADMIN)).when(permissions).currentActor(any());
        when(dailyItems.list(eq(77L), any(), any())).thenReturn(List.of());

        mockMvc.perform(get(DailyItemController.BASE_PATH)
                        .header(DailyItemController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .param("start_time_from", RANGE_QUERY)
                        .param("start_time_to", RANGE_END))
                .andExpect(status().isOk());

        verify(dailyItems).list(eq(77L), eq(FROM), eq(TO));
    }
    private static void assertSanitizedError(org.springframework.test.web.servlet.MvcResult result)
            throws Exception {
        String body = result.getResponse().getContentAsString();
        for (String forbidden : List.of("stackTrace", "exception", "ApiException", "com.pandora",
                "java.lang", "org.springframework", "E:\\", "/src/", "secret-content")) {
            org.junit.jupiter.api.Assertions.assertFalse(body.contains(forbidden),
                    "错误响应泄露内部诊断：" + forbidden);
        }
    }

}
