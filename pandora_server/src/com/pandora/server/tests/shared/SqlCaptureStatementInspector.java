package com.pandora.server.tests.shared;

import com.pandora.server.tests.*;

import org.hibernate.resource.jdbc.spi.StatementInspector;

import java.util.ArrayList;
import java.util.Collections;
import java.util.List;

/**
 * 记录 Hibernate 实际发出的 SQL。
 *
 * <p>只在测试上下文中通过 {@code hibernate.session_factory.statement_inspector} 挂载。
 * 有它，仓储测试才能对着真实执行的语句断言「取了哪些列、排序键是什么」，
 * 而不是对着 mock 的返回值自证。
 */
public class SqlCaptureStatementInspector implements StatementInspector {

    private static final List<String> STATEMENTS = Collections.synchronizedList(new ArrayList<>());

    @Override
    public String inspect(String sql) {
        STATEMENTS.add(sql);
        return sql;
    }

    public static List<String> statements() {
        synchronized (STATEMENTS) {
            return List.copyOf(STATEMENTS);
        }
    }

    public static void clear() {
        STATEMENTS.clear();
    }
}
