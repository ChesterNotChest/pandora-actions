package com.pandora.server.tests.UserTest;

import com.pandora.server.repositories.UserRepository.UserRepository.UserTableQuery;
import com.pandora.server.schema.AccountStatus;
import com.pandora.server.schema.Position;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.data.domain.PageRequest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
import java.util.Set;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;

@SpringBootTest
@ActiveProfiles("test")
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
class UserTableQueryMysqlTest {
    @Autowired UserTableQuery query;
    @Autowired JdbcTemplate jdbc;

    @Test
    @Transactional
    void combinesLiteralFiltersAndCountsBeforeStablePagination() {
        String prefix = UUID.randomUUID().toString().replace("-", "");
        for (int i = 0; i < 3; i++) {
            jdbc.update("insert into app_user(username,password_hash,real_name,position_name,phone,status) "
                            + "values (?,'fixture',?,'员工',?,'ENABLED')",
                    prefix + i, "literal_%", i == 2 ? "other" : "13800000000");
        }
        var filter = new UserTableQuery.Filter(prefix, "_%", "", "138", Set.of(Position.STAFF),
                Set.of(AccountStatus.ENABLED), "realName", false, null, null, false);
        var first = query.find(filter, PageRequest.of(0, 1));
        var second = query.find(filter, PageRequest.of(1, 1));
        assertEquals(2, first.getTotalElements());
        assertEquals(2, second.getTotalElements());
        assertEquals(List.of(prefix + "0"), first.getContent().stream().map(row -> row.username()).toList());
        assertEquals(List.of(prefix + "1"), second.getContent().stream().map(row -> row.username()).toList());
        assertTrue(first.getContent().get(0).id() < second.getContent().get(0).id());

        var noWildcard = new UserTableQuery.Filter(prefix, "x%", "", "", Set.of(), Set.of(),
                "userId", false, null, null, false);
        assertEquals(0, query.find(noWildcard, PageRequest.of(0, 20)).getTotalElements());
    }

    @Test
    @Transactional
    void columnSearchTreatsWildcardAndEscapeCharactersLiterally() {
        String prefix = UUID.randomUUID().toString().replace("-", "");
        for (String symbol : List.of("%", "_", "\\", "!")) {
            String login = prefix + symbol.codePointAt(0);
            jdbc.update("insert into app_user(username,password_hash,real_name,position_name,status) "
                            + "values (?,'fixture',?,'员工','ENABLED')", login, "value" + symbol);
            var filter = new UserTableQuery.Filter(prefix, symbol, "", "", Set.of(Position.STAFF),
                    Set.of(AccountStatus.ENABLED), "userId", false, null, null, false);
            var result = query.find(filter, PageRequest.of(0, 20));
            assertEquals(List.of(login), result.getContent().stream().map(row -> row.username()).toList(), symbol);
            assertEquals(1, result.getTotalElements(), symbol);
        }
    }

    @Test
    @Transactional
    void enumSelectionsAreOrWithinColumnAndAndAcrossColumns() {
        String prefix = UUID.randomUUID().toString().replace("-", "");
        jdbc.update("insert into app_user(username,password_hash,real_name,position_name,status) values (?,'fixture','同名','团队长','ENABLED')", prefix + "lead");
        jdbc.update("insert into app_user(username,password_hash,real_name,position_name,status) values (?,'fixture','同名','员工','DISABLED')", prefix + "staff");
        jdbc.update("insert into app_user(username,password_hash,real_name,position_name,status) values (?,'fixture','同名','部门老总','ENABLED')", prefix + "head");
        var filter = new UserTableQuery.Filter(prefix, "同名", "", "", Set.of(Position.STAFF, Position.TEAM_LEAD),
                Set.of(AccountStatus.ENABLED, AccountStatus.DISABLED), "position", false, null, null, false);
        var rows = query.find(filter, PageRequest.of(0, 20));
        assertEquals(2, rows.getTotalElements());
        assertEquals(List.of(prefix + "staff", prefix + "lead"), rows.getContent().stream().map(row -> row.username()).toList());
        var descending = new UserTableQuery.Filter(prefix, "同名", "", "", filter.positions(), filter.statuses(),
                "position", true, null, null, false);
        assertEquals(List.of(prefix + "lead", prefix + "staff"), query.find(descending, PageRequest.of(0, 20))
                .getContent().stream().map(row -> row.username()).toList());
    }

    @Test
    @Transactional
    void everyWhitelistedColumnSortsBothDirections() {
        String prefix = UUID.randomUUID().toString().replace("-", "");
        jdbc.update("insert into app_user(username,password_hash,real_name,position_name,phone,status) values (?,'fixture','甲','员工','111','ENABLED')", prefix + "a");
        jdbc.update("insert into app_user(username,password_hash,real_name,position_name,phone,status) values (?,'fixture','乙','团队长','222','DISABLED')", prefix + "b");
        for (String column : List.of("realName", "position", "username", "phone", "status", "userId")) {
            var asc = new UserTableQuery.Filter(prefix, "", "", "", Set.of(), Set.of(), column, false, null, null, false);
            var desc = new UserTableQuery.Filter(prefix, "", "", "", Set.of(), Set.of(), column, true, null, null, false);
            var ascending = query.find(asc, PageRequest.of(0, 20));
            var descending = query.find(desc, PageRequest.of(0, 20));
            assertEquals(2, ascending.getTotalElements(), column);
            assertEquals(2, descending.getTotalElements(), column);
            assertEquals(ascending.getContent().get(0).id(), descending.getContent().get(1).id(), column);
            assertEquals(ascending.getContent().get(1).id(), descending.getContent().get(0).id(), column);
        }
    }
}
