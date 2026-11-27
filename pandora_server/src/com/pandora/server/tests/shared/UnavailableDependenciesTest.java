package com.pandora.server.tests.shared;



import com.pandora.server.services.UserModule.UserFactsAdapter;
import com.pandora.server.services.UserModule.UnavailableCurrentActor;
import com.pandora.server.services.shared.BusinessException;
import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import com.pandora.server.services.InsightService;

/**
 * 生产侧仍未接线的接缝必须显式失败，不能静默放行。
 *
 * <p>用户事实与报告生成已由本分支的真实实现接上（{@code UserFactsAdapter}
 * 与 {@code InsightService}），因此这里只剩认证：它属于认证模块，
 * 未接线前一律 401，不会把任何请求当成「已认证」。
 */
public class UnavailableDependenciesTest {

    @Test
    void productionShellAlwaysFailsExplicitly() {
        var actors = new UnavailableCurrentActor();
        for (String token : new String[]{null, "", "Bearer 1", "Bearer ADMIN"}) {
            var error = assertThrows(BusinessException.class, () -> actors.authenticatedId(token));
            assertEquals(401, error.status());
            assertEquals("UNAUTHENTICATED", error.code());
        }
    }
}
