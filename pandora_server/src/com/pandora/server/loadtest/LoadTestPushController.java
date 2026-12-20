package com.pandora.server.loadtest;

import com.pandora.server.services.NotificationModule.EmasNotificationPushAdapter;
import com.pandora.server.services.NotificationModule.NotificationPushPort;
import com.pandora.server.services.NotificationModule.NotificationPushScheduler;
import org.springframework.context.ApplicationContext;
import org.springframework.context.annotation.Profile;
import org.springframework.core.env.Environment;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.lang.reflect.Field;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/** Local-only control and preflight endpoints for the recording push port. */
@RestController
@RequestMapping("/__loadtest/push")
@Profile("loadtest")
public class LoadTestPushController {

    private final ApplicationContext context;
    private final LocalPushRecorder recorder;
    private final Environment environment;

    public LoadTestPushController(ApplicationContext context, LocalPushRecorder recorder,
                                  Environment environment) {
        this.context = context;
        this.recorder = recorder;
        this.environment = environment;
    }

    @GetMapping("/preflight")
    public Map<String, Object> preflight() {
        Map<String, Object> result = new LinkedHashMap<>();
        Map<String, NotificationPushPort> ports = context.getBeansOfType(NotificationPushPort.class);
        List<String> classes = new ArrayList<>();
        ports.values().forEach(port -> classes.add(port.getClass().getName()));
        NotificationPushPort selected = context.getBean(NotificationPushPort.class);
        boolean emasAdapterPresent = ports.values().stream()
                .anyMatch(port -> port instanceof EmasNotificationPushAdapter);
        boolean emasEnabled = Boolean.parseBoolean(
                environment.getProperty("pandora.push.emas.enabled", "false"));
        String emasAppKey = environment.getProperty("pandora.push.emas.app-key", "");
        boolean schedulerUsesRecorder = false;
        try {
            NotificationPushScheduler scheduler = context.getBean(NotificationPushScheduler.class);
            Field portField = NotificationPushScheduler.class.getDeclaredField("port");
            portField.setAccessible(true);
            schedulerUsesRecorder = portField.get(scheduler) == recorder;
        } catch (Exception error) {
            result.put("schedulerError", error.toString());
        }
        result.put("profile", String.join(",", environment.getActiveProfiles()));
        result.put("primaryPort", selected.getClass().getName());
        result.put("portBeans", classes);
        result.put("uniquePrimaryRecorder", selected == recorder &&
                ports.values().stream().filter(port -> port == recorder).count() == 1);
        result.put("schedulerUsesRecorder", schedulerUsesRecorder);
        result.put("emasEnabled", emasEnabled);
        result.put("emasAdapterPresent", emasAdapterPresent);
        result.put("emasAppKeyEmpty", emasAppKey == null || emasAppKey.isBlank());
        result.put("mode", recorder.mode());
        result.put("total", recorder.total());
        result.put("sink", recorder.sinkPath());
        result.put("ok", selected == recorder && schedulerUsesRecorder && !emasEnabled
                && !emasAdapterPresent && (emasAppKey == null || emasAppKey.isBlank()));
        return result;
    }

    @GetMapping("/stats")
    public Map<String, Object> stats() {
        return recorder.stats();
    }

    @PostMapping("/mode")
    public Map<String, Object> mode(@RequestBody Map<String, Object> body) {
        String mode = String.valueOf(body.getOrDefault("mode", "success"));
        recorder.setMode(mode);
        Map<String, Object> result = new LinkedHashMap<>();
        result.put("ok", true);
        result.put("mode", recorder.mode());
        return result;
    }

    @PostMapping("/reset")
    public Map<String, Object> reset() {
        recorder.reset();
        Map<String, Object> result = new LinkedHashMap<>();
        result.put("ok", true);
        result.put("mode", recorder.mode());
        return result;
    }

    @PostMapping("/release")
    public Map<String, Object> release() {
        recorder.release();
        Map<String, Object> result = new LinkedHashMap<>();
        result.put("ok", true);
        result.put("blocked", recorder.blocked());
        result.put("slowReady", recorder.slowReady());
        return result;
    }
}
