package com.pandora.server.controller;

import com.pandora.server.requests.UserDtos;
import org.springframework.boot.jackson.autoconfigure.JsonMapperBuilderCustomizer;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import tools.jackson.core.JacksonException;
import tools.jackson.core.JsonParser;
import tools.jackson.databind.DeserializationContext;
import tools.jackson.databind.ValueDeserializer;
import tools.jackson.databind.deser.DeserializationProblemHandler;
import tools.jackson.databind.json.JsonMapper;

import java.util.Set;
import com.pandora.server.requests.CreateDepartmentRequest;
import com.pandora.server.requests.CreateTeamRequest;
import com.pandora.server.requests.TaskAssigneesRequest;
import com.pandora.server.requests.TaskCreateRequest;
import com.pandora.server.requests.TaskEditRequest;
import com.pandora.server.requests.TaskHistoryDtos;
import com.pandora.server.requests.TaskPinRequest;
import com.pandora.server.requests.TaskReviewRequest;
import com.pandora.server.requests.UpdateDepartmentRequest;
import com.pandora.server.requests.UpdateTeamRequest;

/**
 * 用户写入请求体的严格形状：未知字段一律拒绝，不静默丢弃。
 *
 * <p>Jackson 默认忽略未知属性。忽略会让「多传了身份/职位字段」看起来像
 * 保存成功、实际没写；用户资料合同要求整单失败，因此对
 * {@link UserDtos.CreateRequest}、{@link UserDtos.UpdateRequest} 与
 * {@link UserDtos.SelfUpdateRequest} 三个形状的未知属性报错。
 *
 * <p><b>这不是全局严格化</b>：只注册一个问题处理器，仅在这三个目标类型上
 * 报错并返回 {@code true}；其他模块的请求 DTO 返回 {@code false}，继续走
 * Jackson 原有的宽容处理，也不打开全局 {@code FAIL_ON_UNKNOWN_PROPERTIES}。
 * 拒绝由 {@code GlobalExceptionHandler} 统一落成 HTTP 400 与
 * {@code VALIDATION_FAILED}。
 */
@Configuration
public class UserRequestJsonStrictness {

    private static final Set<Class<?>> STRICT_TYPES = Set.of(
            UserDtos.CreateRequest.class,
            UserDtos.UpdateRequest.class,
            UserDtos.SelfUpdateRequest.class,
            com.pandora.server.requests.TaskPinRequest.class,
            com.pandora.server.requests.TaskCreateRequest.class,
            com.pandora.server.requests.TaskEditRequest.class,
            com.pandora.server.requests.TaskReviewRequest.class,
            com.pandora.server.requests.TaskAssigneesRequest.class,
            com.pandora.server.requests.TaskHistoryDtos.TaskHistoryRestoreRequest.class,
            com.pandora.server.requests.CreateDepartmentRequest.class,
            com.pandora.server.requests.UpdateDepartmentRequest.class,
            com.pandora.server.requests.CreateTeamRequest.class,
            com.pandora.server.requests.UpdateTeamRequest.class,
            OrganizationPersonnelController.DepartmentAssignment.class,
            OrganizationPersonnelController.TeamAssignment.class,
            OrganizationPersonnelController.LeaderAppointment.class,
            com.pandora.server.requests.CustomerDtos.CreateRequest.class,
            com.pandora.server.requests.CustomerDtos.UpdateRequest.class,
            com.pandora.server.requests.CustomerDtos.CustomerUserCreateRequest.class,
            com.pandora.server.requests.CustomerImportDtos.CustomerImportRequest.class,
            com.pandora.server.requests.CustomerImportDtos.CustomerImportRow.class,
            com.pandora.server.requests.CustomerDtos.CustomerUserWrite.class);

    @Bean
    public JsonMapperBuilderCustomizer strictUserRequestJsonCustomizer() {
        return UserRequestJsonStrictness::configure;
    }

    /** 测试复用同一份配置，避免测试与生产各配一套。 */
    public static void configure(JsonMapper.Builder builder) {
        builder.addHandler(new UserRequestUnknownFieldHandler());
    }

    private static final class UserRequestUnknownFieldHandler extends DeserializationProblemHandler {

        @Override
        public boolean handleUnknownProperty(
                DeserializationContext context,
                JsonParser parser,
                ValueDeserializer<?> deserializer,
                Object beanOrClass,
                String propertyName) throws JacksonException {
            if (!isStrictTarget(beanOrClass)) {
                return false;
            }
            throw tools.jackson.databind.exc.UnrecognizedPropertyException.from(
                    parser, beanOrClass, propertyName, java.util.List.of());
        }

        private static boolean isStrictTarget(Object beanOrClass) {
            if (beanOrClass instanceof Class<?> target) {
                return STRICT_TYPES.contains(target);
            }
            return STRICT_TYPES.contains(beanOrClass.getClass());
        }
    }
}
