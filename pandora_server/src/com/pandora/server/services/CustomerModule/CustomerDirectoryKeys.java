package com.pandora.server.services.CustomerModule;

import net.sourceforge.pinyin4j.PinyinHelper;

import java.nio.charset.StandardCharsets;
import java.util.Locale;

/**
 * 客户名称目录排序键：版本固定、无 I/O 的纯函数。
 *
 * <p>只依据去除首尾空白的客户名称。逐 Unicode 码点转换：ASCII 字母转大写；
 * 可由单个 Java char 表示且有 pinyin4j 2.5.0 读音的汉字取第一个读音，去声调、
 * {@code u:} 写成 {@code V}；其余码点原样以 UTF-8 编码（含无读音汉字与补充平面字符）。
 * 不做整串大小写转换，避免个别字符扩长破坏字节上限。
 *
 * <p>分组只取首码点：ASCII 字母或上述有读音汉字取转换后首字符 A–Z（0–25），
 * 其它归 {@code #}（26）。{@code directoryKey} 为逐码点转换后无分隔符拼接的
 * UTF-8 字节。规范化音节最多 6 个 ASCII 字节（如 ZHUANG），原样码点最多 4 字节，
 * 故 128 码点上限对应键最多 768 字节、原名字节最多 512 字节。
 *
 * <p>普通新建、改名、导入与 V68 迁移共用此处，确保任何写入路径的键一致。
 */
public final class CustomerDirectoryKeys {

    public static final int MAX_CODE_POINTS = 128;
    public static final int MAX_KEY_BYTES = 768;
    public static final int MAX_NAME_BYTES = 512;
    public static final int HASH_GROUP = 26;

    private CustomerDirectoryKeys() {
    }

    /** group 为 0–25（A–Z）或 26（#）；key 为非空 UTF-8 字节；nameBytes 为原名二进制序。 */
    public record Key(int group, byte[] key, byte[] nameBytes) {
        public Key {
            if (group < 0 || group > HASH_GROUP) {
                throw new IllegalArgumentException("目录分组越界: " + group);
            }
            if (key == null || key.length == 0 || key.length > MAX_KEY_BYTES) {
                throw new IllegalArgumentException("目录排序键长度越界");
            }
        }
    }

    public static Key of(String rawName) {
        if (rawName == null) {
            throw new IllegalArgumentException("客户名称不能为空");
        }
        String name = rawName.strip();
        if (name.isEmpty()) {
            throw new IllegalArgumentException("客户名称不能为空");
        }
        int[] points = name.codePoints().toArray();
        if (points.length > MAX_CODE_POINTS) {
            throw new IllegalArgumentException("客户名称最多 128 个码点");
        }

        StringBuilder key = new StringBuilder(points.length * 6);
        int firstGroup = HASH_GROUP;
        boolean first = true;
        for (int point : points) {
            Piece piece = convert(point);
            if (first) {
                int letter = piece.groupLetter();
                firstGroup = letter < 0 ? HASH_GROUP : letter;
                first = false;
            }
            key.append(piece.text());
        }

        byte[] keyBytes = key.toString().getBytes(StandardCharsets.UTF_8);
        byte[] nameBytes = name.getBytes(StandardCharsets.UTF_8);
        if (keyBytes.length == 0 || keyBytes.length > MAX_KEY_BYTES) {
            throw new IllegalArgumentException("目录排序键字节超限: " + keyBytes.length);
        }
        if (nameBytes.length == 0 || nameBytes.length > MAX_NAME_BYTES) {
            throw new IllegalArgumentException("客户名称字节超限: " + nameBytes.length);
        }
        return new Key(firstGroup, keyBytes, nameBytes);
    }

    /** 单个码点的转换结果：文本与参与分组的字母（-1 表示 #）。 */
    private record Piece(String text, int groupLetter) {
        static Piece raw(String text) {
            return new Piece(text, -1);
        }

        static Piece letter(char upper) {
            return new Piece(String.valueOf(upper), upper - 'A');
        }

        static Piece syllable(String text) {
            char first = text.charAt(0);
            int group = first >= 'A' && first <= 'Z' ? first - 'A' : -1;
            return new Piece(text, group);
        }
    }

    private static Piece convert(int point) {
        if (point >= 'A' && point <= 'Z') {
            return Piece.letter((char) point);
        }
        if (point >= 'a' && point <= 'z') {
            return Piece.letter((char) (point - 'a' + 'A'));
        }
        if (point <= Character.MAX_VALUE) {
            String[] readings = PinyinHelper.toHanyuPinyinStringArray((char) point);
            if (readings != null && readings.length > 0 && !readings[0].isEmpty()) {
                String syllable = readings[0]
                        .replaceAll("[1-5]$", "")
                        .replace("u:", "v")
                        .toUpperCase(Locale.ROOT);
                if (!syllable.isEmpty()) {
                    return Piece.syllable(syllable);
                }
            }
        }
        return Piece.raw(new String(Character.toChars(point)));
    }
}
