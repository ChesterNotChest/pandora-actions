package com.pandora.server.services.AIReportModule;

import com.pandora.server.services.*;

import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

import java.util.concurrent.ArrayBlockingQueue;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.ThreadPoolExecutor;
import java.util.concurrent.TimeUnit;

/**
 * 报告后台生成的进程内有界执行器。
 *
 * <p>固定单线程、固定容量队列；队列满时由调用方接到
 * {@link java.util.concurrent.RejectedExecutionException} 并记录 FAILED。
 * 不使用无界队列，也不引入持久化队列或调度框架。
 */
@Configuration
public class ReportGenerationExecutorConfig {

    public static final int THREADS = 1;
    public static final int QUEUE_CAPACITY = 32;

    @Bean(name = "reportGenerationExecutor", destroyMethod = "shutdown")
    public ExecutorService reportGenerationExecutor() {
        return new ThreadPoolExecutor(
                THREADS, THREADS, 0L, TimeUnit.MILLISECONDS,
                new ArrayBlockingQueue<>(QUEUE_CAPACITY),
                runnable -> {
                    Thread thread = new Thread(runnable, "report-generation");
                    thread.setDaemon(true);
                    return thread;
                },
                new ThreadPoolExecutor.AbortPolicy());
    }
}
