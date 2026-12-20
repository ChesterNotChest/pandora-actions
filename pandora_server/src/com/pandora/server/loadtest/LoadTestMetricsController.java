package com.pandora.server.loadtest;

import com.sun.management.OperatingSystemMXBean;
import org.springframework.context.annotation.Profile;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import javax.management.MBeanServer;
import javax.management.ObjectName;
import java.lang.management.GarbageCollectorMXBean;
import java.lang.management.ManagementFactory;
import java.lang.management.MemoryMXBean;
import java.lang.management.MemoryUsage;
import java.lang.management.ThreadMXBean;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/** Local load-test facility sampler: JVM/GC/Tomcat/Hikari snapshot via platform MBeans. */
@RestController
@RequestMapping("/__loadtest")
@Profile("loadtest")
public class LoadTestMetricsController {

    @GetMapping("/metrics")
    public Map<String, Object> metrics() {
        Map<String, Object> result = new LinkedHashMap<>();
        result.put("atMs", System.currentTimeMillis());
        try {
            MemoryMXBean memory = ManagementFactory.getMemoryMXBean();
            MemoryUsage heap = memory.getHeapMemoryUsage();
            Map<String, Object> heapMap = new LinkedHashMap<>();
            heapMap.put("used_B", heap.getUsed());
            heapMap.put("committed_B", heap.getCommitted());
            heapMap.put("max_B", heap.getMax());
            result.put("heap", heapMap);
            ThreadMXBean threads = ManagementFactory.getThreadMXBean();
            Map<String, Object> threadMap = new LinkedHashMap<>();
            threadMap.put("count", threads.getThreadCount());
            threadMap.put("peak", threads.getPeakThreadCount());
            threadMap.put("daemon", threads.getDaemonThreadCount());
            result.put("jvmThreads", threadMap);
            long gcCount = 0;
            long gcTime = 0;
            List<Map<String, Object>> gcs = new ArrayList<>();
            for (GarbageCollectorMXBean gc : ManagementFactory.getGarbageCollectorMXBeans()) {
                Map<String, Object> item = new LinkedHashMap<>();
                item.put("name", gc.getName());
                item.put("count", gc.getCollectionCount());
                item.put("timeMs", gc.getCollectionTime());
                gcs.add(item);
                if (gc.getCollectionCount() > 0) gcCount += gc.getCollectionCount();
                if (gc.getCollectionTime() > 0) gcTime += gc.getCollectionTime();
            }
            result.put("gcCount", gcCount);
            result.put("gcTimeMs", gcTime);
            result.put("gcs", gcs);
            java.lang.management.OperatingSystemMXBean os = ManagementFactory.getOperatingSystemMXBean();
            Map<String, Object> osMap = new LinkedHashMap<>();
            osMap.put("availableProcessors", os.getAvailableProcessors());
            osMap.put("systemLoadAverage", os.getSystemLoadAverage());
            if (os instanceof OperatingSystemMXBean extended) {
                osMap.put("processCpuTimeNs", extended.getProcessCpuTime());
                try {
                    osMap.put("processCpuLoad", extended.getProcessCpuLoad());
                } catch (Throwable ignored) {
                    osMap.put("processCpuLoad", null);
                }
                try {
                    osMap.put("systemCpuLoad", extended.getCpuLoad());
                } catch (Throwable ignored) {
                    osMap.put("systemCpuLoad", null);
                }
            }
            result.put("os", osMap);
        } catch (Throwable error) {
            result.put("jvmError", error.toString());
        }
        try {
            MBeanServer server = ManagementFactory.getPlatformMBeanServer();
            List<Map<String, Object>> pools = new ArrayList<>();
            java.util.LinkedHashSet<ObjectName> tomcatNames = new java.util.LinkedHashSet<>();
            tomcatNames.addAll(server.queryNames(new ObjectName("Catalina:type=ThreadPool,*"), null));
            tomcatNames.addAll(server.queryNames(new ObjectName("Tomcat:type=ThreadPool,*"), null));
            for (ObjectName name : tomcatNames) {
                Map<String, Object> pool = new LinkedHashMap<>();
                pool.put("name", name.getKeyProperty("name"));
                for (String attribute : new String[]{"currentThreadsBusy", "currentThreadCount", "maxThreads"}) {
                    try {
                        pool.put(attribute, server.getAttribute(name, attribute));
                    } catch (Throwable ignored) {
                        pool.put(attribute, null);
                    }
                }
                pools.add(pool);
            }
            result.put("tomcatPools", pools);
            List<Map<String, Object>> hikari = new ArrayList<>();
            for (ObjectName name : server.queryNames(new ObjectName("com.zaxxer.hikari:*"), null)) {
                Map<String, Object> pool = new LinkedHashMap<>();
                pool.put("name", name.toString());
                for (String attribute : new String[]{"ActiveConnections", "IdleConnections",
                        "TotalConnections", "ThreadsAwaitingConnection", "MaxConnections",
                        "MaximumPoolSize", "MaxPoolSize"}) {
                    try {
                        pool.put(attribute, server.getAttribute(name, attribute));
                    } catch (Throwable ignored) {
                        pool.put(attribute, null);
                    }
                }
                hikari.add(pool);
            }
            result.put("hikari", hikari);
        } catch (Throwable error) {
            result.put("mbeanError", error.toString());
        }
        return result;
    }
}
