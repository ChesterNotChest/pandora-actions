package com.pandora.server.services;

import com.pandora.server.services.EmployeeContractModule.EmployeeContractExpiryReminderOperations;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.scheduling.TaskScheduler;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;

import java.time.Clock;

@Service
public class EmployeeContractExpiryReminderService {
    private static final Logger log = LoggerFactory.getLogger(EmployeeContractExpiryReminderService.class);

    private final EmployeeContractExpiryReminderOperations operations;
    private final TaskScheduler scheduler;
    private final Clock clock;

    public EmployeeContractExpiryReminderService(EmployeeContractExpiryReminderOperations operations,
                                                TaskScheduler scheduler, Clock clock) {
        this.operations = operations;
        this.scheduler = scheduler;
        this.clock = clock;
    }

    @Scheduled(cron = "0 0 9 * * *", zone = "Asia/Shanghai")
    public void scheduled() {
        operations.runDaily();
    }

    /** 登录会话已经签发，投递与执行失败都不能影响登录响应。 */
    public void onAdminLogin(long adminId) {
        try {
            scheduler.schedule(() -> {
                try {
                    operations.runForAdmin(adminId);
                } catch (RuntimeException failure) {
                    log.warn("Contract expiry login task failed adminId={} error={}",
                            adminId, failure.getClass().getSimpleName());
                }
            }, clock.instant());
        } catch (RuntimeException failure) {
            log.warn("Contract expiry login scheduling failed adminId={} error={}",
                    adminId, failure.getClass().getSimpleName());
        }
    }
}
