package com.pandora.server.services.TaskModule;

import com.pandora.server.services.*;

import com.pandora.server.requests.TaskSearchPerson;
import net.sourceforge.pinyin4j.PinyinHelper;
import java.util.*;

/** 仅扩展有效关联人的匹配；任务名称和内容仍使用数据库字面子串。 */
public final class TaskKeywordMatcher {
    private TaskKeywordMatcher() { }

    public static boolean matches(TaskSearchPerson person, String keyword) {
        String query = normalize(keyword);
        if (query.isEmpty()) return false;
        String name = normalize(person.realName()), account = normalize(person.username());
        if (name.contains(query) || account.contains(query) || normalize(person.phone()).contains(query)) return true;
        if (query.codePoints().allMatch(c -> c >= 'a' && c <= 'z')
                && (pinyinContains(name, query, false) || pinyinContains(name, query, true))) return true;
        if (query.codePointCount(0, query.length()) < 2 || !query.codePoints().allMatch(Character::isLetterOrDigit)) {
            return false;
        }
        return oneEditSubstring(name, query) || oneEditSubstring(account, query);
    }

    private static String normalize(String value) {
        return value == null ? "" : value.strip().toLowerCase(Locale.ROOT);
    }

    /** 半全局编辑距离：匹配任意子串，按 Unicode 码点计算一次插入/删除/替换。 */
    static boolean oneEditSubstring(String value, String query) {
        int[] pattern = query.codePoints().toArray(), text = value.codePoints().toArray();
        if (text.length == 0 || pattern.length > text.length + 1) return false;
        int[] previous = new int[pattern.length + 1];
        for (int i = 0; i < previous.length; i++) previous[i] = i;
        for (int codePoint : text) {
            int[] current = new int[pattern.length + 1];
            for (int i = 1; i <= pattern.length; i++) {
                current[i] = Math.min(Math.min(previous[i] + 1, current[i - 1] + 1),
                        previous[i - 1] + (pattern[i - 1] == codePoint ? 0 : 1));
            }
            if (current[pattern.length] <= 1) return true;
            previous = current;
        }
        return false;
    }

    /** KMP 前缀状态允许每个字的全部读音，不生成指数数量的姓名拼音组合。 */
    private static boolean pinyinContains(String name, String query, boolean initials) {
        int[] prefix = new int[query.length()];
        for (int i = 1, j = 0; i < query.length(); i++) {
            while (j > 0 && query.charAt(i) != query.charAt(j)) j = prefix[j - 1];
            if (query.charAt(i) == query.charAt(j)) j++;
            prefix[i] = j;
        }
        Set<Integer> states = Set.of(0);
        for (int point : name.codePoints().toArray()) {
            String[] readings = point <= Character.MAX_VALUE
                    ? PinyinHelper.toHanyuPinyinStringArray((char) point) : null;
            Set<String> options = new HashSet<>();
            if (readings == null) options.add(new String(Character.toChars(point)));
            else for (String reading : readings) {
                String syllable = reading.replaceAll("[1-5]$", "").replace("u:", "v");
                options.add(initials ? syllable.substring(0, 1) : syllable);
            }
            Set<Integer> next = new HashSet<>();
            for (int state : states) for (String option : options) {
                int matched = state;
                for (int i = 0; i < option.length(); i++) {
                    char letter = option.charAt(i);
                    while (matched > 0 && letter != query.charAt(matched)) matched = prefix[matched - 1];
                    if (letter == query.charAt(matched)) matched++;
                    if (matched == query.length()) return true;
                }
                next.add(matched);
            }
            states = next;
        }
        return false;
    }
}
