package com.pandora.server.tests.shared.messaging;

import java.io.BufferedReader;
import java.io.IOException;
import java.io.InputStreamReader;
import java.io.OutputStream;
import java.net.InetAddress;
import java.net.InetSocketAddress;
import java.net.ServerSocket;
import java.net.Socket;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.Collections;
import java.util.List;
import java.util.concurrent.atomic.AtomicInteger;

/**
 * 本机真实 SMTP 协议接收器，支持拒收与响应延迟并捕获原始 MIME 报文。
 */
final class LocalSmtpServer implements AutoCloseable {

    private final ServerSocket serverSocket;
    private final List<Socket> sockets = Collections.synchronizedList(new ArrayList<>());
    private final AtomicInteger connections = new AtomicInteger();
    private volatile boolean rejectRcp;
    private volatile boolean advertiseAuth;
    private volatile long responseDelayMs;
    private final AtomicInteger authAttempts = new AtomicInteger();
    private volatile String lastMessage;
    private volatile String lastMailFrom;
    private volatile String lastRcptTo;
    private volatile boolean running = true;
    private final Thread acceptThread;

    LocalSmtpServer() throws IOException {
        this.serverSocket = new ServerSocket();
        this.serverSocket.bind(new InetSocketAddress(InetAddress.getLoopbackAddress(), 0));
        this.acceptThread = new Thread(this::acceptLoop, "local-smtp-server");
        this.acceptThread.setDaemon(true);
        this.acceptThread.start();
    }

    int port() {
        return serverSocket.getLocalPort();
    }

    void setRejectRcp(boolean rejectRcp) {
        this.rejectRcp = rejectRcp;
    }

    void setResponseDelayMs(long responseDelayMs) {
        this.responseDelayMs = responseDelayMs;
    }

    void setAdvertiseAuth(boolean advertiseAuth) {
        this.advertiseAuth = advertiseAuth;
    }

    int authAttempts() {
        return authAttempts.get();
    }

    int connectionCount() {
        return connections.get();
    }

    String lastMessage() {
        return lastMessage;
    }

    String lastMailFrom() {
        return lastMailFrom;
    }

    String lastRcptTo() {
        return lastRcptTo;
    }

    private void acceptLoop() {
        while (running) {
            try {
                Socket socket = serverSocket.accept();
                sockets.add(socket);
                connections.incrementAndGet();
                Thread handler = new Thread(() -> handle(socket), "local-smtp-connection");
                handler.setDaemon(true);
                handler.start();
            } catch (IOException ex) {
                if (running) {
                    // 关闭时的 accept 异常用于结束监听线程。
                }
            }
        }
    }

    private void handle(Socket socket) {
        try (socket;
             BufferedReader reader = new BufferedReader(new InputStreamReader(
                     socket.getInputStream(), StandardCharsets.ISO_8859_1))) {
            OutputStream output = socket.getOutputStream();
            send(output, "220 localhost ESMTP\r\n");
            StringBuilder data = null;
            String line;
            while ((line = reader.readLine()) != null) {
                if (data != null) {
                    if (".".equals(line)) {
                        lastMessage = data.toString();
                        data = null;
                        send(output, "250 OK\r\n");
                    } else {
                        data.append(line).append("\r\n");
                    }
                    continue;
                }
                String upper = line.toUpperCase();
                if (upper.startsWith("EHLO") || upper.startsWith("HELO")) {
                    delay();
                    if (advertiseAuth && upper.startsWith("EHLO")) {
                        send(output, "250-localhost\r\n250-AUTH PLAIN\r\n250 OK\r\n");
                    } else {
                        send(output, "250-localhost\r\n250 OK\r\n");
                    }
                } else if (upper.startsWith("AUTH ")) {
                    authAttempts.incrementAndGet();
                    send(output, "235 2.7.0 Authentication successful\r\n");
                } else if (upper.startsWith("MAIL FROM:")) {
                    lastMailFrom = line.substring("MAIL FROM:".length()).trim();
                    send(output, "250 OK\r\n");
                } else if (upper.startsWith("RCPT TO:")) {
                    lastRcptTo = line.substring("RCPT TO:".length()).trim();
                    if (rejectRcp) {
                        send(output, "550 5.1.1 rejected\r\n");
                    } else {
                        send(output, "250 OK\r\n");
                    }
                } else if (upper.startsWith("DATA")) {
                    data = new StringBuilder();
                    send(output, "354 End data with <CR><LF>.<CR><LF>\r\n");
                } else if (upper.startsWith("QUIT")) {
                    send(output, "221 Bye\r\n");
                    break;
                } else {
                    send(output, "250 OK\r\n");
                }
            }
        } catch (IOException ignored) {
            // 客户端超时或关闭连接时结束本次会话。
        }
    }

    private void delay() throws IOException {
        long delay = responseDelayMs;
        if (delay <= 0) {
            return;
        }
        try {
            Thread.sleep(delay);
        } catch (InterruptedException ex) {
            Thread.currentThread().interrupt();
            throw new IOException("smtp response interrupted", ex);
        }
    }

    private static void send(OutputStream output, String text) throws IOException {
        output.write(text.getBytes(StandardCharsets.US_ASCII));
        output.flush();
    }

    @Override
    public void close() {
        running = false;
        try {
            serverSocket.close();
        } catch (IOException ignored) {
            // 关闭监听失败不覆盖测试主结果。
        }
        synchronized (sockets) {
            for (Socket socket : sockets) {
                try {
                    socket.close();
                } catch (IOException ignored) {
                    // 关闭会话失败不覆盖测试主结果。
                }
            }
            sockets.clear();
        }
    }
}
