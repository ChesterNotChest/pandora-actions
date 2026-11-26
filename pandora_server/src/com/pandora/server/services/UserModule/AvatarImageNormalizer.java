package com.pandora.server.services.UserModule;

import javax.imageio.ImageIO;
import javax.imageio.ImageReader;
import javax.imageio.stream.ImageInputStream;
import java.awt.Graphics2D;
import java.awt.RenderingHints;
import java.awt.image.BufferedImage;
import java.io.ByteArrayInputStream;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.util.Iterator;
import java.util.Locale;
import java.util.Set;

/**
 * 头像真实格式校验与归一化。
 *
 * <p>不信任客户端声明的 MIME、扩展名或文件名：只让 ImageIO 按字节识别格式，
 * 并在完整解码前读取头部尺寸。通过后等比缩放到最长边 512 像素，统一重编码为
 * PNG，剥离 EXIF/ICC 等原始元数据，也避免把带尾部载荷的文件原样保存。
 */
public final class AvatarImageNormalizer {

    public static final int MAX_UPLOAD_BYTES = 2 * 1024 * 1024;
    public static final int MIN_DIMENSION = 16;
    public static final int MAX_DIMENSION = 4096;
    public static final long MAX_PIXELS = 16_000_000L;
    public static final int OUTPUT_MAX_DIMENSION = 512;

    private static final Set<String> ACCEPTED_FORMATS = Set.of("png", "jpeg", "jpg");

    private AvatarImageNormalizer() {
    }

    /**
     * 校验并归一化为 PNG 字节；失败抛 {@link AvatarValidationException}。
     */
    public static byte[] normalize(byte[] source) {
        if (source == null || source.length == 0) {
            throw new AvatarValidationException("请选择图片文件");
        }
        if (source.length > MAX_UPLOAD_BYTES) {
            throw new AvatarValidationException("头像不能超过 2 MiB");
        }

        ImageReader reader = null;
        try (ImageInputStream input = ImageIO.createImageInputStream(
                new ByteArrayInputStream(source))) {
            if (input == null) {
                throw new AvatarValidationException("图片内容无法读取");
            }
            Iterator<ImageReader> readers = ImageIO.getImageReaders(input);
            if (!readers.hasNext()) {
                throw new AvatarValidationException("只支持真实的 PNG 或 JPEG 图片");
            }
            reader = readers.next();
            reader.setInput(input, true, true);

            String format = reader.getFormatName().toLowerCase(Locale.ROOT);
            if (!ACCEPTED_FORMATS.contains(format)) {
                throw new AvatarValidationException("只支持真实的 PNG 或 JPEG 图片");
            }

            int width = reader.getWidth(0);
            int height = reader.getHeight(0);
            requireDimensions(width, height);

            BufferedImage decoded = reader.read(0);
            if (decoded == null) {
                throw new AvatarValidationException("图片内容无法解码");
            }
            requireDimensions(decoded.getWidth(), decoded.getHeight());
            return encodePng(scale(decoded));
        } catch (AvatarValidationException ex) {
            throw ex;
        } catch (IOException | RuntimeException ex) {
            throw new AvatarValidationException("图片内容无法解码");
        } finally {
            if (reader != null) {
                reader.dispose();
            }
        }
    }

    private static void requireDimensions(int width, int height) {
        if (width < MIN_DIMENSION || height < MIN_DIMENSION) {
            throw new AvatarValidationException("头像尺寸不能小于 16×16");
        }
        if (width > MAX_DIMENSION || height > MAX_DIMENSION
                || (long) width * height > MAX_PIXELS) {
            throw new AvatarValidationException("头像尺寸不能超过 4096×4096 或 1600 万像素");
        }
    }

    private static BufferedImage scale(BufferedImage source) {
        int width = source.getWidth();
        int height = source.getHeight();
        if (width <= OUTPUT_MAX_DIMENSION && height <= OUTPUT_MAX_DIMENSION) {
            return source;
        }
        double ratio = Math.min(
                (double) OUTPUT_MAX_DIMENSION / width,
                (double) OUTPUT_MAX_DIMENSION / height);
        int targetWidth = Math.max(1, (int) Math.round(width * ratio));
        int targetHeight = Math.max(1, (int) Math.round(height * ratio));
        BufferedImage output = new BufferedImage(
                targetWidth, targetHeight, BufferedImage.TYPE_INT_ARGB);
        Graphics2D graphics = output.createGraphics();
        try {
            graphics.setRenderingHint(
                    RenderingHints.KEY_INTERPOLATION,
                    RenderingHints.VALUE_INTERPOLATION_BICUBIC);
            graphics.setRenderingHint(
                    RenderingHints.KEY_RENDERING,
                    RenderingHints.VALUE_RENDER_QUALITY);
            graphics.setRenderingHint(
                    RenderingHints.KEY_ANTIALIASING,
                    RenderingHints.VALUE_ANTIALIAS_ON);
            graphics.drawImage(source, 0, 0, targetWidth, targetHeight, null);
        } finally {
            graphics.dispose();
        }
        return output;
    }

    private static byte[] encodePng(BufferedImage image) {
        try (ByteArrayOutputStream output = new ByteArrayOutputStream()) {
            if (!ImageIO.write(image, "png", output)) {
                throw new AvatarValidationException("图片无法转换为 PNG");
            }
            return output.toByteArray();
        } catch (AvatarValidationException ex) {
            throw ex;
        } catch (IOException ex) {
            throw new AvatarValidationException("图片无法转换为 PNG");
        }
    }
}
