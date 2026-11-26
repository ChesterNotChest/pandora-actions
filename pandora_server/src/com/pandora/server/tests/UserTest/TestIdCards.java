package com.pandora.server.tests.UserTest;

import java.time.LocalDate;
import java.util.Locale;
import java.util.concurrent.ThreadLocalRandom;
import java.util.concurrent.atomic.AtomicLong;

/**
 * 测试夹具身份证号：按 GB 11643 生成校验位正确的合成号码。
 *
 * <p>只用于既有场景的批量账号构造；身份证规则本身的正反例在
 * {@code UserServiceTest} 使用显式号码。不连接真实身份库，也不代表真实号码。
 *
 * <p>测试库在多次构建之间保留，号码不能按每次 JVM 都从同一序列重放。
 * 因此每个 JVM 从随机偏移开始，在 {@code 出生日期 × 顺序号} 的
 * 20,000,000 个组合中顺序分配；正常测试量不会在库内复用一个号码。
 */
public final class TestIdCards {

    private static final LocalDate BIRTHDAY_BASE = LocalDate.of(1960, 1, 1);
    private static final int BIRTHDAY_SPAN_DAYS = 20_000;
    private static final int SEQUENCE_SPAN = 1_000;
    private static final long CAPACITY = (long) BIRTHDAY_SPAN_DAYS * SEQUENCE_SPAN;
    private static final AtomicLong SEQUENCE = new AtomicLong(
            ThreadLocalRandom.current().nextLong(CAPACITY));
    private static final int[] WEIGHTS = {7, 9, 10, 5, 8, 4, 2, 1, 6, 3, 7, 9, 10, 5, 8, 4, 2};
    private static final String CHECK_CODES = "10X98765432";

    private TestIdCards() {
    }

    /** 生成一个跨构建可用的合法号码；同一 JVM 内按大空间顺序分配。 */
    public static String next() {
        long ordinal = Math.floorMod(SEQUENCE.getAndIncrement(), CAPACITY);
        LocalDate birthday = BIRTHDAY_BASE.plusDays((int) (ordinal % BIRTHDAY_SPAN_DAYS));
        int sequence = (int) ((ordinal / BIRTHDAY_SPAN_DAYS) % SEQUENCE_SPAN);
        return of(birthday, sequence);
    }

    /** 按给定出生日期与顺序号生成合法号码。 */
    public static String of(LocalDate birthday, int sequence) {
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
