package com.pandora.server.tests;

import com.pandora.server.controller.TaskController;
import com.pandora.server.controller.UserTeamController;
import com.pandora.server.requests.PageResult;
import com.pandora.server.requests.UserTeamRelationResponse;
import com.pandora.server.schema.Role;
import com.pandora.server.services.ApiException;
import com.pandora.server.services.PermissionEvaluator.UserFact;
import com.pandora.server.services.PermissionService;
import com.pandora.server.services.RelationReadGate;
import com.pandora.server.services.UserTeamService;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest;
import org.springframework.http.MediaType;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

import java.util.List;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyInt;
import static org.mockito.ArgumentMatchers.anyLong;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.doThrow;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/**
 * 用户—团队关系接口的对外契约：统一响应体、错误族、请求接入与路径。
 *
 * <p>只加载 Web 层，服务层与共享身份边界以替身注入。维护资格与部门一致性属
 * 服务层，由 {@link UserTeamServiceTest} 覆盖；本测试验对外的样子。
 */
@WebMvcTest(controllers = UserTeamController.class)
class UserTeamApiTest {

    private static final long 队长 = 4L;

    private static final String AUTHORIZATION = "Bearer user-team-test-token";

    @Autowired
    private MockMvc mockMvc;

    @MockitoBean
    private UserTeamService userTeamService;

    @MockitoBean
    private PermissionService permissions;

    @MockitoBean
    private RelationReadGate relationReadGate;

    @BeforeEach
    void authenticate() {
        when(permissions.currentActor(any())).thenAnswer(invocation -> {
            String token = invocation.getArgument(0);
            if (token == null || token.isBlank()) {
                throw ApiException.unauthenticated();
            }
            return new UserFact(队长, Role.TEAM_LEAD);
        });
    }

    @Test
    @DisplayName("新增成员：统一响应体返回两端标识")
    void addMemberUsesUnifiedEnvelope() throws Exception {
        when(userTeamService.addMember(队长, 10, 5L))
                .thenReturn(new UserTeamRelationResponse(5L, 10));

        mockMvc.perform(post("/api/teams/10/members")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"userId\":5}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.success").value(true))
                .andExpect(jsonPath("$.data.userId").value(5))
                .andExpect(jsonPath("$.data.teamId").value(10));
    }

    @Test
    @DisplayName("移除成员：成功返回统一响应体，data 为空")
    void removeMemberReturnsSuccessEnvelope() throws Exception {
        mockMvc.perform(delete("/api/teams/10/members/5")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.success").value(true))
                .andExpect(jsonPath("$.data").isEmpty());
    }

    @Test
    @DisplayName("移除不存在的成员关系：404 且 code 为 NOT_FOUND")
    void removeAbsentMemberReturnsNotFound() throws Exception {
        doThrow(ApiException.userTeamRelationNotFound())
                .when(userTeamService).removeMember(队长, 10, 5L);

        mockMvc.perform(delete("/api/teams/10/members/5")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION))
                .andExpect(status().isNotFound())
                .andExpect(jsonPath("$.error.code").value("NOT_FOUND"));
    }

    @Test
    @DisplayName("按团队读取成员：分页外壳")
    void membersOfTeamArePaged() throws Exception {
        when(userTeamService.membersOfTeam(any(), eq(10), eq(0), eq(20)))
                .thenReturn(PageResult.of(
                        List.of(new UserTeamRelationResponse(5L, 10)), 0, 20, 1));

        mockMvc.perform(get("/api/teams/10/members")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.items[0].userId").value(5))
                .andExpect(jsonPath("$.data.last").value(true))
                .andExpect(jsonPath("$.data.total").value(1));
    }

    @Test
    @DisplayName("按用户读取团队：分页外壳")
    void teamsOfUserArePaged() throws Exception {
        when(userTeamService.teamsOfUser(any(), eq(5L), eq(0), eq(20)))
                .thenReturn(PageResult.of(
                        List.of(new UserTeamRelationResponse(5L, 10)), 0, 20, 1));

        mockMvc.perform(get("/api/users/5/teams")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.items[0].teamId").value(10));
    }

    @Test
    @DisplayName("无维护资格：403 且 code 为 FORBIDDEN")
    void forbiddenFamily() throws Exception {
        when(userTeamService.addMember(anyLong(), anyInt(), anyLong()))
                .thenThrow(ApiException.forbidden());

        mockMvc.perform(post("/api/teams/10/members")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"userId\":5}"))
                .andExpect(status().isForbidden())
                .andExpect(jsonPath("$.error.code").value("FORBIDDEN"));
    }

    @Test
    @DisplayName("团队或用户不存在：404 且 code 为 NOT_FOUND")
    void notFoundFamily() throws Exception {
        when(userTeamService.teamsOfUser(any(), anyLong(), anyInt(), anyInt()))
                .thenThrow(ApiException.userNotFound());

        mockMvc.perform(get("/api/users/99/teams")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION))
                .andExpect(status().isNotFound())
                .andExpect(jsonPath("$.error.code").value("NOT_FOUND"));
    }

    @Test
    @DisplayName("成员不归属团队部门：400 并指明字段")
    void departmentConsistencyIsValidationFailure() throws Exception {
        when(userTeamService.addMember(anyLong(), anyInt(), anyLong()))
                .thenThrow(ApiException.validation("userId", "用户不归属团队所属部门"));

        mockMvc.perform(post("/api/teams/10/members")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"userId\":5}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.userId").exists());
    }

    @Test
    @DisplayName("请求体缺少用户标识：400 并指明字段，不进入服务层")
    void missingUserIdIsRejectedBeforeService() throws Exception {
        mockMvc.perform(post("/api/teams/10/members")
                        .header(TaskController.AUTHORIZATION_HEADER, AUTHORIZATION)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.fields.userId").exists());

        verifyNoInteractions(userTeamService);
    }

    @Test
    @DisplayName("未认证：缺少共享凭据时 401，且不进入服务层")
    void missingActorIsUnauthenticated() throws Exception {
        mockMvc.perform(get("/api/teams/10/members"))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.error.code").value("UNAUTHENTICATED"));

        verifyNoInteractions(userTeamService);
    }

    @Test
    @DisplayName("离职用户：认证边界拒绝，且不进入服务层")
    void departedActorIsUnauthenticated() throws Exception {
        when(permissions.currentActor("Bearer departed"))
                .thenThrow(ApiException.unauthenticated());

        mockMvc.perform(get("/api/users/5/teams")
                        .header(TaskController.AUTHORIZATION_HEADER, "Bearer departed"))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.error.code").value("UNAUTHENTICATED"));

        verifyNoInteractions(userTeamService);
    }
}
