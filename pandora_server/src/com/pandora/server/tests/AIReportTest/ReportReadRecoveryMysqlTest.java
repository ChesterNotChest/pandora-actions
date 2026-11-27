package com.pandora.server.tests.AIReportTest;


import com.pandora.server.schema.Role;
import com.pandora.server.services.shared.BusinessDate;
import com.pandora.server.services.InsightService;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import com.pandora.server.services.ReportAttemptService;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;

/** 单连接池确保报告读取不会持有外层事务连接再等待恢复事务的第二条连接。 */
@SpringBootTest(properties = {
        "spring.datasource.hikari.maximum-pool-size=1",
        "spring.datasource.hikari.connection-timeout=1000"
})
@ActiveProfiles("test")
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
public class ReportReadRecoveryMysqlTest {
    @Autowired private JdbcTemplate jdbc;
    @Autowired private ReportAttemptService attempts;
    @Autowired private InsightService insights;
    @Autowired private BusinessDate businessDate;

    @Test
    void authenticatedReadRecoversInterruptedAttemptWithSingleConnection() {
        long holder = 900007L;
        var today = businessDate.today();
        try {
            jdbc.update("insert into app_user(user_id, username, password_hash, real_name, position_name) "
                    + "values (?, 'report-recovery-reader', 'placeholder', '恢复读取测试', '员工')", holder);
            jdbc.update("insert into journal(content, creator_id, business_date, disabled) values (?, ?, ?, false)",
                    "今天的已保存原文", holder, today);
            attempts.begin(holder, today);
            jdbc.update("update ai_report_attempt set attempted_at = timestampadd(SECOND, -7426, now(3)) "
                    + "where holder_id = ? and report_date = ?", holder, today);

            var result = insights.read(new UserFact(holder, Role.EMPLOYEE), null, null);
            assertEquals("FAILED", result.lastAttempt().outcome());
            assertTrue(result.canRetry());
            assertTrue(attempts.beginRetry(holder, today).isPresent());
        } finally {
            jdbc.update("delete from ai_report_attempt where holder_id = ?", holder);
            jdbc.update("delete from journal where creator_id = ?", holder);
            jdbc.update("delete from app_user where user_id = ?", holder);
        }
    }
}
