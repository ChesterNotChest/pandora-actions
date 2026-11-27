package com.pandora.server.tests.UserTest;

import com.pandora.server.services.UserModule.AvatarImageNormalizer;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import javax.imageio.ImageIO;
import java.io.ByteArrayInputStream;
import java.awt.image.BufferedImage;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/** 头像只按真实内容接受 PNG/JPEG，并限制体积、尺寸与输出格式。 */
public class AvatarImageNormalizerTest {

    @Test
    @DisplayName("合法 PNG 缩放后重编码为 PNG")
    void normalizesPngToBoundedPng() throws Exception {
        byte[] output = AvatarImageNormalizer.normalize(AvatarTestImages.png(800, 600));

        assertTrue(output.length > 8);
        assertEquals((byte) 0x89, output[0]);
        assertEquals('P', output[1]);
        assertEquals('N', output[2]);
        assertEquals('G', output[3]);
        BufferedImage decoded = ImageIO.read(new ByteArrayInputStream(output));
        assertTrue(decoded.getWidth() <= AvatarImageNormalizer.OUTPUT_MAX_DIMENSION);
        assertTrue(decoded.getHeight() <= AvatarImageNormalizer.OUTPUT_MAX_DIMENSION);
    }

    @Test
    @DisplayName("合法 JPEG 同样重编码为 PNG")
    void normalizesJpegToPng() throws Exception {
        byte[] output = AvatarImageNormalizer.normalize(AvatarTestImages.jpeg(640, 480));

        assertEquals((byte) 0x89, output[0]);
        assertEquals('P', output[1]);
        assertEquals('N', output[2]);
        assertEquals('G', output[3]);
    }

    @Test
    @DisplayName("客户端扩展名/伪 MIME 不是判断依据：文本内容被拒绝")
    void rejectsSpoofedImage() {
        assertThrows(RuntimeException.class,
                () -> AvatarImageNormalizer.normalize("not-an-image".getBytes()));
    }

    @Test
    @DisplayName("GIF 不是支持的头像格式")
    void rejectsGif() {
        assertThrows(RuntimeException.class,
                () -> AvatarImageNormalizer.normalize(AvatarTestImages.gif(64, 64)));
    }

    @Test
    @DisplayName("超过 2 MiB 直接拒绝")
    void rejectsOversizedBytes() {
        byte[] oversized = new byte[AvatarImageNormalizer.MAX_UPLOAD_BYTES + 1];
        assertThrows(RuntimeException.class,
                () -> AvatarImageNormalizer.normalize(oversized));
    }

    @Test
    @DisplayName("小于 16×16 拒绝")
    void rejectsTooSmall() {
        assertThrows(RuntimeException.class,
                () -> AvatarImageNormalizer.normalize(AvatarTestImages.png(8, 8)));
    }

    @Test
    @DisplayName("超过 4096 边长在完整解码前拒绝")
    void rejectsTooLargeDimension() {
        assertThrows(RuntimeException.class,
                () -> AvatarImageNormalizer.normalize(AvatarTestImages.png(4097, 16)));
    }
}
