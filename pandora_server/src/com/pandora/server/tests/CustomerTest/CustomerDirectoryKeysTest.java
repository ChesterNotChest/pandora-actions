package com.pandora.server.tests.CustomerTest;

import com.pandora.server.services.CustomerModule.CustomerDirectoryKeys;
import com.pandora.server.services.CustomerModule.CustomerDirectoryKeys.Key;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.nio.charset.StandardCharsets;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/** 目录排序键纯函数单测：不依赖 MySQL，可在普通 mvn test 直接执行。 */
public class CustomerDirectoryKeysTest {

    private static String keyText(String name) {
        return new String(CustomerDirectoryKeys.of(name).key(), StandardCharsets.UTF_8);
    }

    @Test
    @DisplayName("首字符分组：英文/拼音归 A–Z，数字与符号归 #")
    void groupsByFirstCodePoint() {
        assertEquals('Z' - 'A', CustomerDirectoryKeys.of("张三").group());
        assertEquals('A' - 'A', CustomerDirectoryKeys.of("alice").group());
        assertEquals('A' - 'A', CustomerDirectoryKeys.of("阿明").group());
        assertEquals(CustomerDirectoryKeys.HASH_GROUP, CustomerDirectoryKeys.of("3号店").group());
        assertEquals(CustomerDirectoryKeys.HASH_GROUP, CustomerDirectoryKeys.of("!符号").group());
    }

    @Test
    @DisplayName("多音字取固定首选音：重→ZHONG")
    void pinsFirstPinyinReading() {
        assertEquals('Z' - 'A', CustomerDirectoryKeys.of("重庆").group());
        assertEquals("ZHONGQING", keyText("重庆"));
    }

    @Test
    @DisplayName("组内键按名称拼音/原名排序，与联系人等无关")
    void keyDependsOnlyOnName() {
        assertEquals("ZHANGSAN", keyText("张三"));
        assertEquals("ALICE", keyText(" alice "));
        assertEquals("LV", keyText("绿"));
        assertEquals("ZHUANG", keyText("庄"));
    }

    @Test
    @DisplayName("128 码点边界：全拼音 768 字节、补充平面 512 字节")
    void enforcesByteBoundaries() {
        String zhuang = "庄".repeat(128);
        Key longKey = CustomerDirectoryKeys.of(zhuang);
        assertEquals(CustomerDirectoryKeys.MAX_KEY_BYTES, longKey.key().length);
        assertEquals("ZHUANG".repeat(128), new String(longKey.key(), StandardCharsets.UTF_8));

        String supplementary = "\uD801\uDC00".repeat(128); // U+10400，4 字节/码点
        Key supKey = CustomerDirectoryKeys.of(supplementary);
        assertEquals(CustomerDirectoryKeys.HASH_GROUP, supKey.group());
        assertEquals(CustomerDirectoryKeys.MAX_NAME_BYTES, supKey.nameBytes().length);
        assertEquals(512, supKey.key().length);
    }

    @Test
    @DisplayName("空名称与超长名称显式失败")
    void rejectsInvalidNames() {
        assertThrows(IllegalArgumentException.class, () -> CustomerDirectoryKeys.of("   "));
        assertThrows(IllegalArgumentException.class, () -> CustomerDirectoryKeys.of("a".repeat(129)));
    }

    @Test
    @DisplayName("末码点不同仍可区分：名称二进制序随原名返回")
    void keepsNameBytesForTiebreak() {
        Key a = CustomerDirectoryKeys.of("张三");
        Key b = CustomerDirectoryKeys.of("张叁");
        assertTrue(java.util.Arrays.equals(
                "张三".getBytes(StandardCharsets.UTF_8), a.nameBytes()));
        assertTrue(!java.util.Arrays.equals(a.nameBytes(), b.nameBytes()));
    }
}
