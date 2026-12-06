package com.pandora.server.tests.DepartmentTest;

import com.pandora.server.controller.DepartmentController;
import com.pandora.server.requests.CountResult;
import com.pandora.server.requests.DepartmentDetail;
import com.pandora.server.requests.DepartmentListSummary;
import com.pandora.server.requests.PageResult;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.services.DepartmentService;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest;
import org.springframework.http.MediaType;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

import java.util.List;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/**
 * 部门接口的对外契约。
 *
 * <p>只加载 Web 层，服务被模拟，因此断言的是「接口形状与失败映射」，
 * 不是业务规则本身 —— 业务规则由服务层测试负责。全程不需要数据库。
 */
@WebMvcTest(controllers = DepartmentController.class)
public class DepartmentControllerTest {

    @Autowired
    private MockMvc mockMvc;

    @MockitoBean
    private DepartmentService departmentService;

    @Test
    @DisplayName("集合读取：返回统一结构，数据在数据字段中")
    void listReturnsUnifiedEnvelope() throws Exception {
        when(departmentService.readDepartments(any(), any(), any())).thenReturn(
                new PageResult<>(List.of(new DepartmentListSummary(3, "研发部", 9L, false)), 0, 20, 1, true));

        mockMvc.perform(get("/api/departments"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.success").value(true))
                .andExpect(jsonPath("$.error").isEmpty())
                .andExpect(jsonPath("$.data.items[0].deptId").value(3))
                .andExpect(jsonPath("$.data.items[0].deptName").value("研发部"))
                .andExpect(jsonPath("$.data.items[0].restrictedBusiness").isBoolean())
                .andExpect(jsonPath("$.data.items[0].restrictedBusiness").value(false))
                .andExpect(jsonPath("$.data.last").value(true));
    }

    @Test
    @DisplayName("空集合是成功的读取结果，不是错误")
    void emptyCollectionIsSuccess() throws Exception {
        when(departmentService.readDepartments(any(), any(), any())).thenReturn(
                new PageResult<>(List.of(), 0, 20, 0, true));

        mockMvc.perform(get("/api/departments").param("name", "不存在的部门"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.success").value(true))
                .andExpect(jsonPath("$.data.items").isEmpty())
                .andExpect(jsonPath("$.data.total").value(0));
    }

    @Test
    @DisplayName("计数：数据字段承载真实计数")
    void countReturnsCount() throws Exception {
        when(departmentService.countDepartments()).thenReturn(new CountResult(0L));

        mockMvc.perform(get("/api/departments/count"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.count").value(0));
    }

    @Test
    @DisplayName("详情：不存在映射为 404，且与无权限可区分")
    void missingDepartmentIsNotFound() throws Exception {
        when(departmentService.readDepartment(404))
                .thenThrow(new BusinessException("NOT_FOUND", 404, "部门不存在"));

        mockMvc.perform(get("/api/departments/404"))
                .andExpect(status().isNotFound())
                .andExpect(jsonPath("$.success").value(false))
                .andExpect(jsonPath("$.error.code").value("NOT_FOUND"));
    }

    @Test
    @DisplayName("创建：无权映射为 403")
    void forbiddenCreateIsForbidden() throws Exception {
        when(departmentService.createDepartment(any()))
                .thenThrow(BusinessException.forbidden());

        mockMvc.perform(post("/api/departments")
                        .contentType(MediaType.APPLICATION_JSON)
                        .characterEncoding("UTF-8")
                        .content("{\"deptName\":\"研发部\"}"))
                .andExpect(status().isForbidden())
                .andExpect(jsonPath("$.error.code").value("FORBIDDEN"));
    }

    @Test
    @DisplayName("创建：部门名为空映射为 400，并指明字段")
    void blankDepartmentNameIsValidationFailure() throws Exception {
        mockMvc.perform(post("/api/departments")
                        .contentType(MediaType.APPLICATION_JSON)
                        .characterEncoding("UTF-8")
                        .content("{\"deptName\":\"  \"}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.deptName").exists());
    }

    @Test
    @DisplayName("请求体不可解析映射为 400，而不是 500")
    void unreadableBodyIsValidationFailure() throws Exception {
        mockMvc.perform(post("/api/departments")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{ this is not json }"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"));
    }

    @Test
    @DisplayName("路径参数类型不合法映射为 400，并指明参数名")
    void nonNumericPathVariableIsValidationFailure() throws Exception {
        mockMvc.perform(get("/api/departments/abc"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.deptId").exists());
    }

    @Test
    @DisplayName("删除：成功响应与失败响应同构")
    void deleteReturnsUnifiedEnvelope() throws Exception {
        mockMvc.perform(delete("/api/departments/3"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.success").value(true))
                .andExpect(jsonPath("$.data").isEmpty())
                .andExpect(jsonPath("$.error").isEmpty());
    }

    @Test
    @DisplayName("详情：返回负责人姓名与状态")
    void detailCarriesLeaderName() throws Exception {
        when(departmentService.readDepartment(3)).thenReturn(
                new DepartmentDetail(3, "研发部", 9L, "张三", "ENABLED", null));

        mockMvc.perform(get("/api/departments/3"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.leaderName").value("张三"))
                .andExpect(jsonPath("$.data.status").value("ENABLED"));
    }
}
