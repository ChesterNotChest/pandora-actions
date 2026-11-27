package com.pandora.server.tests.TaskTest;

import com.pandora.server.tests.*;

import com.pandora.server.requests.TaskSearchPerson;
import com.pandora.server.services.TaskModule.TaskKeywordMatcher;
import org.junit.jupiter.api.Test;
import static org.junit.jupiter.api.Assertions.*;

public class TaskKeywordMatcherTest {
    private final TaskSearchPerson person = new TaskSearchPerson(9L, "顾言", "guyan.work", "13812345678");
    @Test void matchesLiteralPinyinInitialsAndPhone() {
        for (String query : new String[]{"顾", "guyan", " GUYAN ", "gy", "uyan", "123456", "work"}) {
            assertTrue(TaskKeywordMatcher.matches(person, query), query);
        }
    }
    @Test void acceptsOneCodePointInsertionDeletionOrReplacementInNameAndAccount() {
        for (String query : new String[]{"顾研", "顾小言"}) {
            assertTrue(TaskKeywordMatcher.matches(person, query), query);
        }
        var account = new TaskSearchPerson(10L, null, "guyanwork", null);
        for (String query : new String[]{"guyanwor", "guyanworrk", "guyanwark"}) {
            assertTrue(TaskKeywordMatcher.matches(account, query), query);
        }
        assertFalse(TaskKeywordMatcher.matches(account, "guyanwazz"));
        assertTrue(TaskKeywordMatcher.matches(new TaskSearchPerson(1L, "𠮷田", null, null), "𠮷由"));
    }
    @Test void shortSymbolsEmptyAndPhoneTyposDoNotBecomeBroadMatches() {
        for (String query : new String[]{"王", "%", "_", "", "  ", "13812345679", "private@example.test"}) {
            assertFalse(TaskKeywordMatcher.matches(person, query), query);
        }
        assertFalse(TaskKeywordMatcher.matches(new TaskSearchPerson(1L, null, null, null), "any"));
    }
    @Test void matchesPolyphonicReadingsAndInitialsWithoutCombinatorialExpansion() {
        var person = new TaskSearchPerson(1L, "重庆", null, null);
        assertTrue(TaskKeywordMatcher.matches(person, "chongqing"));
        assertTrue(TaskKeywordMatcher.matches(person, "zhongqing"));
        assertTrue(TaskKeywordMatcher.matches(person, "cq"));
        assertTrue(TaskKeywordMatcher.matches(new TaskSearchPerson(2L, "吕明", null, null), "lvming"));
        assertFalse(TaskKeywordMatcher.matches(person, "guangzhou"));
    }
}
