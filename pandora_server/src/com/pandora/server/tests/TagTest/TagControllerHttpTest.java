package com.pandora.server.tests.TagTest;

import com.pandora.server.tests.*;

import com.pandora.server.controller.TagController;
import com.pandora.server.requests.TagView;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.TargetType;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import com.pandora.server.services.PermissionService;
import com.pandora.server.services.TagService;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest;
import org.springframework.http.MediaType;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.web.bind.annotation.RequestBody;

import jakarta.servlet.http.HttpServletRequest;
import java.lang.reflect.Method;
import java.util.Arrays;
import java.util.List;

import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyBoolean;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;

@WebMvcTest(controllers = TagController.class)
public class TagControllerHttpTest {

    private static final String AUTHORIZATION = "Bearer tag-controller-token";

    @Autowired
    private MockMvc mockMvc;

    @MockitoBean
    private TagService tags;

    @MockitoBean
    private PermissionService permissions;

    @BeforeEach
    void authenticate() {
        when(permissions.currentActor(any()))
                .thenReturn(new UserFact(5L, Role.EMPLOYEE));
    }

    @Test
    void bodylessTaskTagAddAndRemoveStayLegal() throws Exception {
        when(tags.mark(any(), eq(TargetType.TASK), eq(1L), eq(9L), anyBoolean()))
                .thenReturn(List.of());

        mockMvc.perform(put("/api/targets/TASK/1/tags/9")
                        .header("Authorization", AUTHORIZATION))
                .andExpect(status().isOk());
        mockMvc.perform(delete("/api/targets/TASK/1/tags/9")
                        .header("Authorization", AUTHORIZATION))
                .andExpect(status().isOk());

        verify(tags).mark(any(), eq(TargetType.TASK), eq(1L), eq(9L), eq(true));
        verify(tags).mark(any(), eq(TargetType.TASK), eq(1L), eq(9L), eq(false));

        for (Method method : List.of(
                TagController.class.getMethod("add", String.class, TargetType.class,
                        long.class, long.class, HttpServletRequest.class),
                TagController.class.getMethod("remove", String.class, TargetType.class,
                        long.class, long.class, HttpServletRequest.class))) {
            assertFalse(Arrays.stream(method.getParameters())
                            .anyMatch(parameter -> parameter.isAnnotationPresent(RequestBody.class)),
                    method.getName() + " 不应声明 @RequestBody 契约");
        }
    }

    @Test
    void journalKeepsPreviouslyIgnoredBodyBehavior() throws Exception {
        when(tags.mark(any(), eq(TargetType.JOURNAL), eq(11L), eq(9L), anyBoolean()))
                .thenReturn(List.of());
        String ignored = "{\"ownerId\":5,\"departmentId\":10}";

        mockMvc.perform(put("/api/targets/JOURNAL/11/tags/9")
                        .header("Authorization", AUTHORIZATION)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(ignored))
                .andExpect(status().isOk());
        mockMvc.perform(delete("/api/targets/JOURNAL/11/tags/9")
                        .header("Authorization", AUTHORIZATION)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(ignored))
                .andExpect(status().isOk());

        verify(tags).mark(any(), eq(TargetType.JOURNAL), eq(11L), eq(9L), eq(true));
        verify(tags).mark(any(), eq(TargetType.JOURNAL), eq(11L), eq(9L), eq(false));
    }

    @Test
    void bodylessJournalTagAddRemainsLegal() throws Exception {
        when(tags.mark(any(), eq(TargetType.JOURNAL), eq(7L), eq(9L), eq(true)))
                .thenReturn(List.<TagView>of());

        mockMvc.perform(put("/api/targets/JOURNAL/7/tags/9")
                        .header("Authorization", AUTHORIZATION))
                .andExpect(status().isOk());

        verify(tags).mark(any(), eq(TargetType.JOURNAL), eq(7L), eq(9L), eq(true));
    }

    @Test
    void addRejectsUnexpectedJsonBodyWithoutServiceWrite() throws Exception {
        mockMvc.perform(put("/api/targets/TASK/1/tags/9")
                        .header("Authorization", AUTHORIZATION)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"ownerId\":5,\"departmentId\":10}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.body").exists());

        verifyNoInteractions(tags);
    }

    @Test
    void removeRejectsUnexpectedJsonBodyWithoutServiceWrite() throws Exception {
        mockMvc.perform(delete("/api/targets/TASK/1/tags/9")
                        .header("Authorization", AUTHORIZATION)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"ownerId\":5,\"departmentId\":10}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.body").exists());

        verifyNoInteractions(tags);
    }
}
