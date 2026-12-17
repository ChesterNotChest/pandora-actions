import com.sun.tools.attach.VirtualMachine;
import java.io.*;
import java.net.*;
import java.nio.file.*;
import java.util.*;
import java.util.concurrent.*;
import javax.management.*;
import javax.management.openmbean.CompositeData;
import javax.management.remote.*;

/** Runs beside PID 1 in the isolated app container. No remote JMX port. */
class Probe {
    final MBeanServerConnection server;
    final ObjectName threads, requests, memory, os, pool;
    final Set<ObjectName> collectors;
    final PrintWriter csv;
    String window = "preflight";
    ScheduledFuture<?> timer;

    Probe(MBeanServerConnection server) throws Exception {
        this.server = server;
        threads = connector("ThreadPool");
        requests = connector("GlobalRequestProcessor");
        memory = new ObjectName("java.lang:type=Memory");
        os = new ObjectName("java.lang:type=OperatingSystem");
        pool = selectPool(server);
        collectors = server.queryNames(new ObjectName("java.lang:type=GarbageCollector,*"), null);
        if (collectors.isEmpty()) throw new IOException("Missing GC beans");
        Files.writeString(Path.of("/out/beans.txt"), threads+"\n"+requests+"\n"+collectors+"\n"
                + "cores="+attr(os,"AvailableProcessors")+" memoryBytes="+attr(os,"TotalMemorySize")+"\n");
        csv = new PrintWriter(new FileWriter("/out/jmx.csv"), true);
        csv.println("utc_ms,window,kind,busy,threads,max,requests,errors,heap_B,limit_B,cpu_ns,gc_count,gc_ms,recv_q,active,pending");
    }

    static ObjectName selectPool(MBeanServerConnection server) throws Exception {
        var poolNames = server.queryNames(new ObjectName("com.zaxxer.hikari:*"), null);
        return poolNames.stream().filter(n -> {
            String type = n.getKeyProperty("type");
            return type != null && (type.equals("Pool") || type.startsWith("Pool ("));
        }).findFirst().orElseThrow(() ->
                new IOException("Missing HikariCP pool MBean: " + poolNames));
    }

    ObjectName connector(String type) throws Exception {
        var names = server.queryNames(new ObjectName("*:type="+type+",name=*"), null);
        return names.stream().filter(n -> n.getKeyProperty("name").contains("8080"))
                .findFirst().orElseThrow(() -> new IOException("Missing "+type+": "+names));
    }

    Object attr(ObjectName name, String key) throws Exception {
        return server.getAttribute(name, key);
    }

    long total(String key) throws Exception {
        long sum = 0;
        for (var gc : collectors) {
            long value = (Long) attr(gc,key);
            if (value < 0) throw new IOException("Unsupported "+key);
            sum += value;
        }
        return sum;
    }

    String backlog() {
        try {
            var cmd = new ProcessBuilder("ss","-H","-lnt","sport = :8080").start();
            if (cmd.waitFor(1,TimeUnit.SECONDS) && cmd.exitValue()==0)
                return cmd.inputReader().readLine().trim().split("\\s+")[1];
            cmd.destroyForcibly();
        } catch (Exception e) {
            System.err.println("ss: "+e);
        }
        return "N/A";
    }

    synchronized void sample(String kind) {
        long now = System.currentTimeMillis();
        try {
            var heap = (CompositeData) attr(memory,"HeapMemoryUsage");
            csv.println(now+","+window+","+kind+","+attr(threads,"currentThreadsBusy")+","
                    +attr(threads,"currentThreadCount")+","+attr(threads,"maxThreads")+","
                    +attr(requests,"requestCount")+","+attr(requests,"errorCount")+","
                    +heap.get("used")+","+heap.get("max")+","+attr(os,"ProcessCpuTime")+","
                    +total("CollectionCount")+","+total("CollectionTime")+","+backlog()+","
                    +attr(pool,"ActiveConnections")+","+attr(pool,"ThreadsAwaitingConnection"));
        } catch (Exception e) {
            System.err.println(now+" "+window+" "+e);
            csv.println(now+","+window+",failed"+",N/A".repeat(13));
        }
    }

    void apply(ScheduledExecutorService scheduler, String command) throws Exception {
        if (command.equals("end") && timer!=null) {
            timer.cancel(false);
            timer = null;
            sample("end");
        } else if (timer==null && command.matches("[a-z0-9-]+")) {
            window = command;
            sample("start");
            timer = scheduler.scheduleAtFixedRate(() -> sample("tick"),5,5,TimeUnit.SECONDS);
        } else throw new IOException("Bad phase transition: "+command);
    }

    void serve() throws Exception {
        var scheduler = Executors.newSingleThreadScheduledExecutor();
        try (var socket = new ServerSocket(9191,1,InetAddress.getByName("127.0.0.1"));
             var client = socket.accept();
             var input = new BufferedReader(new InputStreamReader(client.getInputStream()));
             var output = new PrintWriter(client.getOutputStream(),true)) {
            for (String command; (command=input.readLine())!=null;) {
                apply(scheduler, command);
                output.println(System.currentTimeMillis());
            }
        } finally {
            scheduler.shutdownNow();
            csv.close();
        }
    }

    void serveFile(Path file) throws Exception {
        var scheduler = Executors.newSingleThreadScheduledExecutor();
        long position = 0;
        try {
            while (true) {
                if (Files.exists(file)) {
                    byte[] all = Files.readAllBytes(file);
                    if (all.length > position) {
                        String chunk = new String(all, (int) position,
                                all.length - (int) position, java.nio.charset.StandardCharsets.UTF_8);
                        position = all.length;
                        for (String command : chunk.split("\\R")) {
                            if (command.trim().isEmpty()) continue;
                            if (command.equals("quit")) return;
                            apply(scheduler, command.trim());
                        }
                    }
                }
                Thread.sleep(200);
            }
        } finally {
            scheduler.shutdownNow();
            csv.close();
        }
    }

    public static void main(String[] args) throws Exception {
        var vm = VirtualMachine.attach("1");
        String address;
        try { address = vm.startLocalManagementAgent(); } finally { vm.detach(); }
        try (var connection = JMXConnectorFactory.connect(new JMXServiceURL(address))) {
            var probe = new Probe(connection.getMBeanServerConnection());
            probe.sample("check");
            if (args.length > 0 && args[0].equals("--file")) {
                probe.serveFile(Path.of(args.length > 1 ? args[1] : "/out/window-cmd"));
            } else {
                probe.serve();
            }
        }
    }
}
