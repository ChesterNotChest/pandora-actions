package com.pandora.server.tests.CustomerImportTest;

import com.pandora.server.requests.CustomerDtos;
import com.pandora.server.schema.Role;
import com.pandora.server.services.CustomerService;
import com.pandora.server.services.CustomerUserService;
import com.pandora.server.tests.shared.ModuleTestConfiguration;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Import;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;
import tools.jackson.databind.ObjectMapper;

import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@SpringBootTest(properties = "spring.config.import=")
@ActiveProfiles("test")
@AutoConfigureMockMvc
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
@Import(ModuleTestConfiguration.class)
class CustomerImportHttpTest {
    @Autowired MockMvc mvc;
    @Autowired ModuleTestConfiguration.TestUsers users;

    @Autowired JdbcTemplate jdbc;
    @Autowired ObjectMapper json;
    @Autowired CustomerService customers;
    @Autowired CustomerUserService customerUsers;

    private static String payload(String name) {
        return """
                {"rows":[{"row":2,"sourceOrderAt":1790814600000,
                "customer":{"name":"%s","notes":"memo","membershipExpiresOn":"2027-12-01",
                "benefitsReturnedAmount":"99.10","activityParticipationCount":7,"noWinCount":2}}]}
                """.formatted(name);
    }

    private Map<String, Object> counts() {
        return jdbc.queryForMap("""
                select (select count(*) from customer) customers, (select count(*) from customer_user) grants_count,
                       (select count(*) from liaison) liaisons, (select count(*) from task) tasks
                """);
    }

    @Test
    void 非管理员预览与提交403() throws Exception {
        var founder = users.create(Role.FOUNDER);
        var viewer = users.create(Role.EMPLOYEE);
        String name = "denied-" + UUID.randomUUID();
        var customer = customers.create(founder, new CustomerDtos.CreateRequest(
                name, "PERSONAL", null, null, null, null));
        customerUsers.create(founder, ((Number) customer.get("id")).longValue(),
                new CustomerDtos.CustomerUserCreateRequest(viewer.id(), true, false, false, false, null));
        var before = counts();
        for (var actor : List.of(founder, viewer, users.create(Role.EMPLOYEE),
                users.create(Role.DEPARTMENT_HEAD), users.create(Role.TEAM_LEAD))) {
            for (String path : new String[]{"/api/customers/import/preview", "/api/customers/import"}) {
                var result = mvc.perform(post(path).header("Authorization", users.authorization(actor))
                                .contentType(MediaType.APPLICATION_JSON).content(payload(name)))
                        .andExpect(status().isForbidden())
                        .andExpect(jsonPath("$.error.code").value("FORBIDDEN"))
                        .andExpect(jsonPath("$.data").doesNotExist()).andReturn();
                String body = result.getResponse().getContentAsString();
                for (String secret : Set.of(name, "matchedCustomerId", "summary", "99.10", "existing", "rows")) {
                    assertFalse(body.contains(secret));
                }
            }
        }
        assertEquals(before, counts());
        assertEquals(0, jdbc.queryForObject("select count(*) from customer where name=? and source_order_at is not null",
                Integer.class, name));
    }

    @Test
    void 预览只返回导入白名单字段且不扩大读取() throws Exception {
        String token = users.authorization(users.create(Role.ADMIN));
        String name = "projection-" + UUID.randomUUID();
        String path = "/api/customers/import/preview";
        mvc.perform(post("/api/customers/import").header("Authorization", token)
                        .contentType(MediaType.APPLICATION_JSON).content(payload(name)))
                .andExpect(status().isOk());
        var before = counts();
        var result = mvc.perform(post(path).header("Authorization", token)
                        .contentType(MediaType.APPLICATION_JSON).content(payload(name)))
                .andExpect(status().isOk()).andReturn();
        var data = json.readTree(result.getResponse().getContentAsByteArray()).path("data");
        assertEquals(Set.of("rows", "summary"), Set.copyOf(data.propertyNames()));
        assertEquals(Set.of("create", "update", "skip", "conflict"), Set.copyOf(data.path("summary").propertyNames()));
        var row = data.path("rows").get(0);
        assertEquals(Set.of("row", "status", "matchedCustomerId", "existing", "errors"), Set.copyOf(row.propertyNames()));
        assertEquals(Set.of("customerType", "notes", "membershipExpiresOn", "sourceOrderAt", "updatedAt"),
                Set.copyOf(row.path("existing").propertyNames()));
        assertEquals("memo", row.path("existing").path("notes").asString());
        mvc.perform(post(path).header("Authorization", token).contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"rows":[{"row":2,"customer":{"name":"%s"}}]}
                                """.formatted(name)))
                .andExpect(status().isOk()).andExpect(jsonPath("$.data.rows[0].status").value("CONFLICT"))
                .andExpect(jsonPath("$.data.rows[0].existing").doesNotExist())
                .andExpect(jsonPath("$.data.rows[0].matchedCustomerId").doesNotExist());
        mvc.perform(get("/api/customers").param("keyword", name).header("Authorization", token))
                .andExpect(status().isOk()).andExpect(jsonPath("$.data.total").value(0));
        mvc.perform(get("/api/customers/" + row.path("matchedCustomerId").asLong()).header("Authorization", token))
                .andExpect(status().isForbidden());
        assertEquals(before, counts());
    }

    @Test
    void rejectsOrdinaryAtExistingDtoBinding() throws Exception {
        String token = users.authorization(users.create(Role.ADMIN));
        String name = "legacy-import-" + UUID.randomUUID();
        String payload = """
                {"rows":[{"row":2,"sourceOrderAt":1790814600000,
                "customer":{"name":"%s","customerType":"ORDINARY","notes":"memo",
                "membershipExpiresOn":"2027-12-01","benefitsReturnedAmount":"99.10",
                "activityParticipationCount":7,"noWinCount":2}}]}
                """.formatted(name);
        var before = counts();
        for (String path : new String[]{"/api/customers/import/preview", "/api/customers/import"}) {
            mvc.perform(post(path).header("Authorization", token)
                            .contentType(MediaType.APPLICATION_JSON).content(payload))
                    .andExpect(status().isBadRequest())
                    .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                    .andExpect(jsonPath("$.error.fields.body").exists())
                    .andExpect(jsonPath("$.error.fields['rows.2.customerType']").doesNotExist())
                    .andExpect(jsonPath("$.data").doesNotExist());
        }
        assertEquals(before, counts());
        assertEquals(0, jdbc.queryForObject(
                "select count(*) from customer where name=?", Integer.class, name));
    }

    @Test
    void 管理员预览与提交通过() throws Exception {
        String token = users.authorization(users.create(Role.ADMIN));
        String payload = payload("import-http-" + UUID.randomUUID());
        mvc.perform(post("/api/customers/import/preview").header("Authorization", token)
                        .contentType(MediaType.APPLICATION_JSON).content(payload))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.rows[0].status").value("CREATE"));
        mvc.perform(post("/api/customers/import").header("Authorization", token)
                        .contentType(MediaType.APPLICATION_JSON).content(payload))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.created").value(1));
        mvc.perform(post("/api/customers/import").header("Authorization", token)
                        .contentType(MediaType.APPLICATION_JSON).content(payload))
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.error.code").value("IMPORT_PREVIEW_STALE"))
                .andExpect(jsonPath("$.error.fields['rows.2.name']").exists());
        mvc.perform(post("/api/customers").header("Authorization", users.authorization(users.create(Role.FOUNDER)))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"name":"普通写不得携带源时间","customerType":"PERSONAL","sourceOrderAt":0}
                                """))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.fields.sourceOrderAt").exists());
    }
}
