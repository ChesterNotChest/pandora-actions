package com.pandora.server.tests.CustomerImportTest;

import com.pandora.server.schema.Role;
import com.pandora.server.tests.shared.ModuleTestConfiguration;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Import;
import org.springframework.http.MediaType;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;

import java.util.UUID;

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

    @Test
    void 非创始人预览与提交403() throws Exception {
        String token = users.authorization(users.create(Role.EMPLOYEE));
        for (String path : new String[]{"/api/customers/import/preview", "/api/customers/import"}) {
            mvc.perform(post(path).header("Authorization", token)
                            .contentType(MediaType.APPLICATION_JSON).content("{}"))
                    .andExpect(status().isForbidden());
        }
    }

    @Test
    void founderPreviewsAndCommitsThroughHttp() throws Exception {
        String token = users.authorization(users.create(Role.FOUNDER));
        String name = "import-http-" + UUID.randomUUID();
        String payload = """
                {"rows":[{"row":2,"sourceOrderAt":1790814600000,
                "customer":{"name":"%s","membershipExpiresOn":"2027-12-01",
                "benefitsReturnedAmount":"99.10","activityParticipationCount":7,"noWinCount":2}}]}
                """.formatted(name);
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
        mvc.perform(post("/api/customers").header("Authorization", token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"name":"普通写不得携带源时间","customerType":"ORDINARY","sourceOrderAt":0}
                                """))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.fields.sourceOrderAt").exists());
    }
}
