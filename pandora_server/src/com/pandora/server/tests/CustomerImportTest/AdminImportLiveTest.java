package com.pandora.server.tests.CustomerImportTest;

import com.pandora.server.schema.Role;
import com.pandora.server.tests.shared.ModuleTestConfiguration;
import java.io.File;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.context.annotation.Import;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import static org.junit.jupiter.api.Assertions.assertEquals;

@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT,
        properties = {"spring.config.import=", "server.address=127.0.0.1"})
@ActiveProfiles("test")
@EnabledIfEnvironmentVariable(named = "PANDORA_IMPORT_LIVE", matches = "true")
@Import(ModuleTestConfiguration.class)
class AdminImportLiveTest {
    @Autowired ModuleTestConfiguration.TestUsers users;
    @Autowired JdbcTemplate jdbc;
    @LocalServerPort int port;

    @Test
    void exerciseDartAdapters() throws Exception {
        String prefix = "live-" + UUID.randomUUID();
        var admin = users.create(Role.ADMIN);
        var former = users.create(Role.EMPLOYEE);
        jdbc.update("update app_user set status='DISABLED' where user_id=?", former.id());
        users.create(Role.DEPARTMENT_HEAD);
        jdbc.update("insert into department(dept_name,status,created_at,updated_at) values(?,'DISABLED',now(),now())",prefix);
        int dept = jdbc.queryForObject("select min(dept_id) from department where status='ENABLED'", Integer.class);
        for (String status : new String[]{"ENABLED","DISABLED"}) {
            jdbc.update("insert into team(team_name,dept_id,status,created_at,updated_at) values(?,?,?,now(),now())",
                    prefix + status, dept, status);
        }
        for (boolean disabled : new boolean[]{true,false}) {
            jdbc.update("insert into goal(content,creator_id,edited_at,state,disabled) values(?,?,now(),'ARCHIVED',?)",
                    prefix, admin.id(), disabled);
        }
        String counts = jdbc.queryForObject("""
                select concat_ws(',', (select count(*) from app_user where status='ENABLED'),
                (select count(*) from department where status='ENABLED'),
                (select count(*) from team where status='ENABLED'),
                (select count(*) from goal where disabled=false))
                """, String.class);
        var builder = new ProcessBuilder(System.getProperty("os.name").startsWith("Windows") ? "flutter.bat" : "flutter",
                "test","--no-pub","-r","expanded","test/admin/customers/customer_import_live_test.dart")
                .directory(new File("../pandora_actions")).redirectErrorStream(true);
        var env = builder.environment();
        env.put("IMPORT_TEST_PORT", String.valueOf(port));
        env.put("IMPORT_TEST_TOKEN", users.authorization(admin).substring(7));
        env.put("IMPORT_TEST_COUNTS", counts);
        env.put("IMPORT_TEST_PREFIX", prefix);
        Process process = builder.start();
        String output = new String(process.getInputStream().readAllBytes(), java.nio.charset.StandardCharsets.UTF_8);
        assertEquals(0, process.waitFor(), output);
        assertEquals(0, jdbc.queryForObject("select count(*) from customer where name=?",Integer.class,prefix+"A"));
        assertEquals(1, jdbc.queryForObject("select count(*) from customer where name=?",Integer.class,prefix+"Z"));
    }
}
