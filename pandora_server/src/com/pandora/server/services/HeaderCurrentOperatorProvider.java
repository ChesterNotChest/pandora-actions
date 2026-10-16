package com.pandora.server.services;

import com.pandora.server.requests.BusinessException;
import com.pandora.server.requests.ErrorCode;
import org.springframework.stereotype.Component;
import org.springframework.web.context.request.RequestContextHolder;
import org.springframework.web.context.request.ServletRequestAttributes;

/**
 * 从请求头解析操作者的临时实现。
 *
 * <p><b>⚠️ 这不是认证。</b>它只从 {@value #OPERATOR_HEADER} 读出用户标识，再确认该用户
 * 存在且未离职，然后按该用户**当前**的职位判定权限。它不做凭据校验、不校验会话，
 * 因此本实现下的接口不可直接对外暴露 —— 这是明确记录的代价，而不是被忽略的漏洞。
 *
 * <p>为什么仍然要读一次职位而不直接信任请求头里的身份：职位是权限判定的输入，
 * 必须来自服务端数据；放在请求头里等于让调用方自带权限。
 */
@Component
public class HeaderCurrentOperatorProvider implements CurrentOperatorProvider {

    /** 承载操作者用户标识的请求头。认证链路落地后本常量应一并删除。 */
    public static final String OPERATOR_HEADER = "X-Pandora-User-Id";

    private final UserFacts userFacts;

    public HeaderCurrentOperatorProvider(UserFacts userFacts) {
        this.userFacts = userFacts;
    }

    @Override
    public Operator currentOperator() {
        ServletRequestAttributes attributes =
                (ServletRequestAttributes) RequestContextHolder.getRequestAttributes();
        if (attributes == null) {
            throw unauthenticated();
        }
        String raw = attributes.getRequest().getHeader(OPERATOR_HEADER);
        Integer userId = parseUserId(raw);
        if (userId == null) {
            throw unauthenticated();
        }
        return userFacts.operatorOf(userId).orElseThrow(HeaderCurrentOperatorProvider::unauthenticated);
    }

    private static Integer parseUserId(String raw) {
        if (raw == null || raw.isBlank()) {
            return null;
        }
        try {
            int parsed = Integer.parseInt(raw.trim());
            return parsed > 0 ? parsed : null;
        } catch (NumberFormatException ex) {
            return null;
        }
    }

    /** 未认证的对外文案统一，不透露请求头名称、用户是否存在等可枚举的差异。 */
    private static BusinessException unauthenticated() {
        return new BusinessException(ErrorCode.UNAUTHENTICATED, "未认证或凭据无效");
    }
}
