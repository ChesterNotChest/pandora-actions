package com.pandora.server.tests;

import java.time.LocalDate;
import java.util.Locale;
import java.util.concurrent.atomic.AtomicLong;

/**
 * 测试夹具身份证号：按 GB 11643 生成校验位正确的合成号码。
 *
 * <p>只用于既有场景的批量账号构造；身份证规则本身的正反例在
 * {@code UserServiceTest} 使用显式号码。不连接真实身份库，也不代表真实号码。
 */
final class TestIdCards {

    private static final AtomicLong SEQUENCE = new AtomicLong(100);
    private static final int[] WEIGHTS = {7, 9, 10, 5, 8, 4, 2, 1, 6, 3, 7, 9, 10, 5, 8, 4, 2};
    private static final String CHECK_CODES = "10X98765432";

    private TestIdCards() {
    }

    /** 生成一个测试内唯一的合法号码（出生日期固定为 1990-01-01）。 */
    static String next() {
        return of(LocalDate.of(1990, 1, 1), (int) (SEQUENCE.incrementAndGet() % 900) + 100);
    }

    /** 按给定出生日期与顺序号生成合法号码。 */
    static String of(LocalDate birthday, int sequence) {
        String prefix = String.format(Locale.ROOT, "110105%04d%02d%02d%03d",
                birthday.getYear(), birthday.getMonthValue(), birthday.getDayOfMonth(),
                Math.floorMod(sequence, 1000));
        int sum = 0;
        for (int i = 0; i < WEIGHTS.length; i++) {
            sum += Character.digit(prefix.charAt(i), 10) * WEIGHTS[i];
        }
        return prefix + CHECK_CODES.charAt(sum % 11);
    }
}
