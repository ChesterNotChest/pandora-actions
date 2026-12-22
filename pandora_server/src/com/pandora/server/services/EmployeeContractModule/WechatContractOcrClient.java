package com.pandora.server.services.EmployeeContractModule;

import com.pandora.server.services.shared.ApiErrors;
import com.pandora.server.services.shared.BusinessException;
import com.sun.jna.Library;
import com.sun.jna.Memory;
import com.sun.jna.Native;
import com.sun.jna.Pointer;
import com.sun.jna.Structure;
import com.sun.jna.ptr.PointerByReference;
import org.apache.pdfbox.Loader;
import org.apache.pdfbox.pdmodel.PDDocument;
import org.apache.pdfbox.rendering.ImageType;
import org.apache.pdfbox.rendering.PDFRenderer;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Component;

import java.awt.image.BufferedImage;
import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Duration;
import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.locks.ReentrantLock;
import java.util.stream.Stream;

/**
 * 本地微信 OCR（WeChatOCR-SDK v0.2.1 C ABI）的单适配器。
 *
 * <p>只在成功获得进程内串行锁后加载 native 库/创建 engine/临时目录；
 * 每次调用独立 engine 并在 finally 销毁，不持有全局 engine，不启动后台线程。
 */
@Component
public class WechatContractOcrClient implements ContractOcrClient {

    private static final Logger log = LoggerFactory.getLogger(WechatContractOcrClient.class);

    static final String SDK_LIBRARY = "/opt/wechat-ocr-sdk/lib/libWeChatOCR.so.0.2.1";
    static final String RUNTIME_DIR = "/opt/wechat";
    static final String OCR_PATH = "/opt/wechat/wxocr";
    static final String WORKER_PATH = "/opt/wechat-ocr-sdk/bin/wechatocr-worker";

    private static final int WCO_OK = 0;
    private static final int WCO_PIXEL_RGB = 3;
    private static final long MIN_BUDGET_NANOS = 1_000_000L;
    private static final ReentrantLock OCR_LOCK = new ReentrantLock();

    private static volatile Wco wco;

    @Override
    public String extractText(byte[] pdfBytes, Instant deadline) {
        if (pdfBytes == null || pdfBytes.length == 0 || deadline == null
                || remainingNanos(deadline) < MIN_BUDGET_NANOS) {
            throw failed("BUDGET");
        }
        long waitNanos = remainingNanos(deadline);
        if (waitNanos < MIN_BUDGET_NANOS) {
            throw failed("BUDGET");
        }
        boolean locked = false;
        try {
            locked = OCR_LOCK.tryLock(waitNanos, TimeUnit.NANOSECONDS);
            if (!locked) {
                throw failed("LOCK_TIMEOUT");
            }
            if (remainingNanos(deadline) < MIN_BUDGET_NANOS) {
                throw failed("BUDGET");
            }
            return recognizeWithinLock(pdfBytes, deadline);
        } catch (InterruptedException ex) {
            Thread.currentThread().interrupt();
            throw failed("INTERRUPTED");
        } finally {
            if (locked) {
                OCR_LOCK.unlock();
            }
        }
    }

    private String recognizeWithinLock(byte[] pdfBytes, Instant deadline) {
        Path tempDir = null;
        Wco nativeApi = null;
        Pointer engine = null;
        try {
            long remaining = remainingNanos(deadline);
            if (remaining < MIN_BUDGET_NANOS) {
                throw failed("BUDGET");
            }
            tempDir = Files.createTempDirectory("pandora-contract-ocr-");
            nativeApi = loadWco();
            WcoOptions options = new WcoOptions();
            nativeApi.wco_options_init(options);
            options.runtime_dir = RUNTIME_DIR;
            options.ocr_path = OCR_PATH;
            options.worker_path = WORKER_PATH;
            options.temp_dir = tempDir.toString();
            options.startup_timeout_ms = timeoutMillis(remaining);
            options.write();

            PointerByReference engineRef = new PointerByReference();
            int createStatus = nativeApi.wco_create(options, engineRef);
            if (createStatus != WCO_OK || engineRef.getValue() == null) {
                log.warn("contract_ocr event=create_failed status={} reason=ENGINE_CREATE", createStatus);
                throw failed("ENGINE_CREATE");
            }
            engine = engineRef.getValue();

            StringBuilder allText = new StringBuilder();
            try (PDDocument document = Loader.loadPDF(pdfBytes)) {
                int pageCount = document.getNumberOfPages();
                if (pageCount <= 0) {
                    throw failed("EMPTY_PDF");
                }
                PDFRenderer renderer = new PDFRenderer(document);
                for (int page = 0; page < pageCount; page++) {
                    if (remainingNanos(deadline) < MIN_BUDGET_NANOS) {
                        log.warn("contract_ocr page={} total={} reason=BUDGET_BEFORE_RENDER",
                                page + 1, pageCount);
                        throw failed("BUDGET");
                    }
                    BufferedImage image = renderer.renderImageWithDPI(page, 200, ImageType.RGB);
                    int width = image.getWidth();
                    int height = image.getHeight();
                    if (width <= 0 || height <= 0 || width > 32768 || height > 32768) {
                        throw failed("PAGE_LIMIT");
                    }
                    byte[] rgb = toRgb(image, width, height);
                    if (rgb.length > 64 * 1024 * 1024) {
                        throw failed("PAGE_LIMIT");
                    }
                    if (remainingNanos(deadline) < MIN_BUDGET_NANOS) {
                        log.warn("contract_ocr page={} total={} reason=BUDGET_BEFORE_RECOGNIZE",
                                page + 1, pageCount);
                        throw failed("BUDGET");
                    }
                    long callBudget = remainingNanos(deadline);
                    if (callBudget < MIN_BUDGET_NANOS) {
                        throw failed("BUDGET");
                    }
                    Memory pixels = new Memory(rgb.length);
                    pixels.write(0, rgb, 0, rgb.length);
                    WcoImageView view = new WcoImageView();
                    view.struct_size = view.size();
                    view.format = WCO_PIXEL_RGB;
                    view.data = pixels;
                    view.data_size = rgb.length;
                    view.width = width;
                    view.height = height;
                    view.stride = width * 3L;
                    view.write();

                    PointerByReference resultRef = new PointerByReference();
                    int status = nativeApi.wco_recognize(engine, view, timeoutMillis(callBudget), resultRef);
                    Pointer result = resultRef.getValue();
                    try {
                        if (status != WCO_OK || result == null) {
                            log.warn("contract_ocr page={} total={} status={} reason=RECOGNIZE_FAILED",
                                    page + 1, pageCount, status);
                            throw failed("RECOGNIZE_FAILED");
                        }
                        int lineCount = nativeApi.wco_result_line_count(result);
                        StringBuilder pageText = new StringBuilder();
                        for (int lineIndex = 0; lineIndex < lineCount; lineIndex++) {
                            WcoLine line = new WcoLine();
                            line.struct_size = line.size();
                            int lineStatus = nativeApi.wco_result_get_line(result, lineIndex, line);
                            if (lineStatus != WCO_OK) {
                                throw failed("LINE_READ_FAILED");
                            }
                            line.read();
                            if (line.text != null && !line.text.isEmpty()) {
                                if (pageText.length() > 0) {
                                    pageText.append('\n');
                                }
                                pageText.append(line.text);
                            }
                        }
                        String pageValue = pageText.toString();
                        if (!pageValue.isBlank()) {
                            if (allText.length() > 0) {
                                allText.append('\n');
                            }
                            allText.append(pageValue);
                        }
                    } finally {
                        if (result != null) {
                            nativeApi.wco_result_destroy(result);
                        }
                    }
                }
            }
            String text = allText.toString();
            if (text.isBlank()) {
                log.warn("contract_ocr reason=EMPTY_TEXT");
                throw failed("EMPTY_TEXT");
            }
            return text;
        } catch (BusinessException ex) {
            throw ex;
        } catch (Exception | LinkageError ex) {
            log.warn("contract_ocr reason=ADAPTER_ERROR type={}", ex.getClass().getSimpleName());
            throw failed("ADAPTER_ERROR");
        } finally {
            if (engine != null && nativeApi != null) {
                try {
                    nativeApi.wco_destroy(engine);
                } catch (RuntimeException | LinkageError ex) {
                    log.warn("contract_ocr reason=DESTROY_FAILED type={}", ex.getClass().getSimpleName());
                }
            }
            if (tempDir != null) {
                deleteTree(tempDir);
            }
        }
    }

    private static byte[] toRgb(BufferedImage image, int width, int height) {
        int[] pixels = image.getRGB(0, 0, width, height, null, 0, width);
        byte[] rgb = new byte[Math.multiplyExact(Math.multiplyExact(width, height), 3)];
        int offset = 0;
        for (int pixel : pixels) {
            rgb[offset++] = (byte) ((pixel >> 16) & 0xff);
            rgb[offset++] = (byte) ((pixel >> 8) & 0xff);
            rgb[offset++] = (byte) (pixel & 0xff);
        }
        return rgb;
    }

    private static Wco loadWco() {
        Wco loaded = wco;
        if (loaded == null) {
            synchronized (WechatContractOcrClient.class) {
                loaded = wco;
                if (loaded == null) {
                    loaded = Native.load(SDK_LIBRARY, Wco.class,
                            Map.of(Library.OPTION_STRING_ENCODING, "UTF-8"));
                    wco = loaded;
                }
            }
        }
        return loaded;
    }

    private static long remainingNanos(Instant deadline) {
        try {
            Duration remaining = Duration.between(Instant.now(), deadline);
            if (remaining.isNegative()) {
                return Long.MIN_VALUE;
            }
            return remaining.toNanos();
        } catch (ArithmeticException ex) {
            return Long.MAX_VALUE;
        }
    }

    private static int timeoutMillis(long remainingNanos) {
        long ms = TimeUnit.NANOSECONDS.toMillis(remainingNanos);
        if (ms < 1) {
            ms = 1;
        }
        return (int) Math.min(Integer.MAX_VALUE, ms);
    }

    private static BusinessException failed(String reason) {
        return ApiErrors.upstreamFailed("合同 OCR 识别失败");
    }

    private static void deleteTree(Path root) {
        try (Stream<Path> paths = Files.walk(root)) {
            paths.sorted(java.util.Comparator.reverseOrder()).forEach(path -> {
                try {
                    Files.deleteIfExists(path);
                } catch (IOException ignored) {
                    // 临时文件清理失败不覆盖既有的识别错误结果
                }
            });
        } catch (IOException ignored) {
            // 临时目录位于私有临时空间，异常路径不再抛出二次错误
        }
    }

    public static class WcoOptions extends Structure {
        public int struct_size;
        public int abi_version;
        public String runtime_dir;
        public String ocr_path;
        public String worker_path;
        public String temp_dir;
        public int protocol;
        public int startup_timeout_ms;
        public int max_pending_requests;

        @Override
        protected List<String> getFieldOrder() {
            return List.of("struct_size", "abi_version", "runtime_dir", "ocr_path", "worker_path",
                    "temp_dir", "protocol", "startup_timeout_ms", "max_pending_requests");
        }
    }

    public static class WcoImageView extends Structure {
        public int struct_size;
        public int format;
        public Pointer data;
        public long data_size;
        public int width;
        public int height;
        public long stride;

        @Override
        protected List<String> getFieldOrder() {
            return List.of("struct_size", "format", "data", "data_size", "width", "height", "stride");
        }
    }

    public static class WcoLine extends Structure {
        public int struct_size;
        public int has_confidence;
        public float[] quad = new float[8];
        public float confidence;
        public String text;
        public long text_length;

        @Override
        protected List<String> getFieldOrder() {
            return List.of("struct_size", "has_confidence", "quad", "confidence", "text", "text_length");
        }
    }

    public interface Wco extends Library {
        String wco_version();
        String wco_last_error();
        void wco_options_init(WcoOptions options);
        int wco_create(WcoOptions options, PointerByReference engine);
        int wco_recognize(Pointer engine, WcoImageView image, int timeoutMs, PointerByReference result);
        int wco_result_line_count(Pointer result);
        int wco_result_get_line(Pointer result, int index, WcoLine line);
        void wco_result_destroy(Pointer result);
        void wco_destroy(Pointer engine);
    }
}
