package com.pandora.server.tests;

import com.pandora.server.ports.*;
import com.pandora.server.schema.Role;
import com.pandora.server.services.BusinessException;
import com.pandora.server.services.PermissionEvaluator.UserFact;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.jdbc.core.JdbcTemplate;
import java.util.*;
import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

/** Real HTTP dispatch, services, permission matrix, transactions and MySQL; only external facts are doubles. */
@SpringBootTest
@org.springframework.test.context.ActiveProfiles("test")
@AutoConfigureMockMvc
class OrganizationBusinessIntegrationTest {
    private static final String DATABASE_NAME = resolveTestDatabaseName();

    @org.springframework.test.context.DynamicPropertySource
    static void testDatabase(org.springframework.test.context.DynamicPropertyRegistry registry) {
        String host = System.getenv().getOrDefault("DB_HOST", "127.0.0.1");
        String port = System.getenv().getOrDefault("DB_PORT", "3306");
        registry.add("spring.datasource.url", () -> "jdbc:mysql://" + host + ":" + port + "/" + DATABASE_NAME
                + "?characterEncoding=UTF-8&connectionTimeZone=UTC&forceConnectionTimeZoneToSession=true"
                + "&sslMode=DISABLED&allowPublicKeyRetrieval=true");
    }

    /**
     * 测试只允许落在专用测试库上。
     *
     * <p>把库名钉死并做一次名字检查，避免本机 {@code .env} 里的 {@code DB_NAME} 让测试
     * 连上开发库 —— 测试库复用开发库会写坏别人的数据，也会让结论不可信。
     */
    private static String resolveTestDatabaseName() {
        String name = System.getenv().getOrDefault("TEST_DB_NAME", "pandora_test");
        if (!name.contains("test") && !name.startsWith("pandora_ci")) {
            throw new IllegalStateException("测试库名必须是专用测试库，实际为：" + name);
        }
        return name;
    }


    @Autowired MockMvc mvc;
    @Autowired JdbcTemplate db;
    @MockitoBean CurrentActorPort actors;
    @MockitoBean UserFactsPort users;
    @MockitoBean UserNamesPort names;
    @MockitoBean TeamMembershipPort membership;

    @BeforeEach void prepare() {
        TestDatabaseFixtures.upsertUser(db, 1L, "ci-org-1", "组织管理员", "管理员");
        TestDatabaseFixtures.upsertUser(db, 2L, "ci-org-2", "组织创始人", "创始人");
        TestDatabaseFixtures.upsertUser(db, 3L, "ci-org-3", "组织老总", "部门老总");
        TestDatabaseFixtures.upsertUser(db, 4L, "ci-org-4", "组织队长", "团队长");
        TestDatabaseFixtures.upsertUser(db, 5L, "ci-org-5", "组织员工五", "员工");
        TestDatabaseFixtures.upsertUser(db, 6L, "ci-org-6", "组织员工六", "员工");
        TestDatabaseFixtures.upsertUser(db, 7L, "ci-org-7", "组织老总七", "部门老总");
        db.update("DELETE FROM user_department");
        db.update("DELETE FROM team");
        db.update("DELETE FROM department");
        when(actors.authenticatedId(any())).thenAnswer(i -> {
            String token=i.getArgument(0);
            if (token==null) throw new BusinessException("UNAUTHENTICATED",401,"missing");
            return Long.parseLong(token.replace("Bearer ",""));
        });
        when(users.find(anyLong())).thenAnswer(i -> {
            long id=i.getArgument(0);
            Role role;
            if (id == 1L) {
                role = Role.ADMIN;
            } else if (id == 2L) {
                role = Role.FOUNDER;
            } else if (id == 3L || id == 7L) {
                role = Role.DEPARTMENT_HEAD;
            } else if (id == 4L) {
                role = Role.TEAM_LEAD;
            // 64 位标识也要按真实职位返回：部门负责人只能是部门老总，团队负责人只能是团队长。
            } else if (id == 4_294_967_296L) {
                role = Role.DEPARTMENT_HEAD;
            } else if (id == 4_294_967_297L) {
                role = Role.TEAM_LEAD;
            } else {
                role = Role.EMPLOYEE;
            }
            return id==999L ? Optional.empty() : Optional.of(new UserFact(id,role));
        });
        when(names.realNamesOf(anyCollection())).thenAnswer(i -> {
            Map<Long,String> result=new HashMap<>();
            for(Long id : (Collection<Long>)i.getArgument(0)) result.put(id,"User"+id);
            return result;
        });
        when(membership.memberOfDepartmentTeam(any(),any())).thenReturn(false);
        when(membership.lockMemberOfDepartmentTeam(any(),any())).thenReturn(0);
    }
    @org.junit.jupiter.api.AfterEach void cleanTestRows() {
        db.update("DELETE FROM user_department");db.update("DELETE FROM team");db.update("DELETE FROM department");
    }
    int department(String name, Long leader) throws Exception {
        String response=mvc.perform(post("/api/departments").header("Authorization","Bearer 1").contentType("application/json")
            .content("{\"deptName\":\""+name+"\",\"leaderId\":"+leader+"}"))
            .andExpect(status().isCreated()).andReturn().getResponse().getContentAsString();
        return db.queryForObject("SELECT dept_id FROM department WHERE dept_name=? ORDER BY dept_id DESC LIMIT 1",Integer.class,name);
    }
    int team(int dept, Long leader) throws Exception {
        mvc.perform(post("/api/teams").header("Authorization","Bearer 1").contentType("application/json")
            .content("{\"teamName\":\"Team\",\"deptId\":"+dept+",\"leaderId\":"+leader+"}"))
            .andExpect(status().isCreated());
        return db.queryForObject("SELECT MAX(team_id) FROM team",Integer.class);
    }
    void relation(int dept,long user) throws Exception {
        mvc.perform(post("/api/user-departments").header("Authorization","Bearer 1").contentType("application/json")
            .content("{\"userId\":"+user+",\"deptId\":"+dept+"}" )).andExpect(status().isCreated());
    }
    @Test void sharedLongUserIdentitySurvivesRequestsAndPersistence() throws Exception {
        long departmentHead = 4_294_967_296L;
        long teamLead = 4_294_967_297L;
        int dept = department("LongIdentity", departmentHead);
        relation(dept, departmentHead);
        relation(dept, teamLead);
        int child = team(dept, teamLead);
        mvc.perform(get("/api/departments/" + dept).header("Authorization", "Bearer 1"))
            .andExpect(status().isOk()).andExpect(jsonPath("$.data.leaderId").value(departmentHead));
        mvc.perform(get("/api/user-departments").header("Authorization", "Bearer 1").param("userId", "" + departmentHead))
            .andExpect(status().isOk()).andExpect(jsonPath("$.data[0].userId").value(departmentHead));
        assertThat(db.queryForObject("SELECT leader_id FROM team WHERE team_id=?", Long.class, child)).isEqualTo(teamLead);
        mvc.perform(put("/api/teams/" + child).header("Authorization", "Bearer 1").contentType("application/json")
            .content("{\"teamName\":\"Cleared\",\"leaderId\":null}"))
            .andExpect(status().isOk()).andExpect(jsonPath("$.data.leaderId").isEmpty());
        assertThat(db.queryForObject("SELECT leader_id FROM department WHERE dept_id=?", Long.class, dept)).isEqualTo(departmentHead);
        assertThat(db.queryForObject("SELECT leader_id FROM team WHERE team_id=?", Long.class, child)).isNull();
        assertThat(db.queryForObject("SELECT user_id FROM user_department WHERE dept_id=? AND user_id=?", Long.class, dept, departmentHead)).isEqualTo(departmentHead);
    }
    @Test void paginationBoundariesAndStableTraversal() throws Exception {
        department("Same",null);department("Same",null);department("Zulu",null);
        mvc.perform(get("/api/departments").header("Authorization","Bearer 1"))
            .andExpect(status().isOk()).andExpect(jsonPath("$.data.page").value(0)).andExpect(jsonPath("$.data.size").value(20));
        List<Integer> ids=new ArrayList<>();
        for(int page=0;page<3;page++) {
            var result=mvc.perform(get("/api/departments").header("Authorization","Bearer 1").param("page",""+page).param("size","1"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.data.page").value(page)).andExpect(jsonPath("$.data.total").value(3))
                .andExpect(jsonPath("$.data.last").value(page==2)).andReturn();
            String body=result.getResponse().getContentAsString();
            var matcher=java.util.regex.Pattern.compile("deptId[^0-9]+(\\d+)").matcher(body);
            assertThat(matcher.find()).isTrue(); ids.add(Integer.parseInt(matcher.group(1)));
        }
        assertThat(ids).doesNotHaveDuplicates();
        for(String endpoint:List.of("departments","teams")) {
            for(String[] invalid:List.of(new String[]{"page","-1"},new String[]{"size","0"},new String[]{"size","101"},new String[]{"page","abc"}))
                mvc.perform(get("/api/"+endpoint).header("Authorization","Bearer 1").param(invalid[0],invalid[1]))
                    .andExpect(status().isBadRequest()).andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"));
            mvc.perform(get("/api/"+endpoint).header("Authorization","Bearer 1").param("page","999").param("size","100"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.data.items").isEmpty()).andExpect(jsonPath("$.data.last").value(true));
        }
        mvc.perform(get("/api/departments").header("Authorization","Bearer 1").param("name","Same"))
            .andExpect(jsonPath("$.data.total").value(2));
    }
    @Test void authorizationAndUnknownLeaderNeverWrite() throws Exception {
        for(int actor:List.of(3,4,5)) mvc.perform(post("/api/departments").header("Authorization","Bearer "+actor)
            .contentType("application/json").content("{\"deptName\":\"Denied\"}" )).andExpect(status().isForbidden());
        mvc.perform(post("/api/departments").header("Authorization","Bearer 1").contentType("application/json")
            .content("{\"deptName\":\"Missing\",\"leaderId\":999}" )).andExpect(status().isNotFound());
        assertThat(db.queryForObject("SELECT COUNT(*) FROM department",Integer.class)).isZero();
        mvc.perform(get("/api/departments").header("X-Pandora-User-Id","1")).andExpect(status().isUnauthorized());
    }
    @Test void cascadeSoftDeletePreservesRelationsAndOtherDepartment() throws Exception {
        int first=department("First",3L),other=department("Other",null);
        relation(first,4);int child=team(first,4L);int untouched=team(other,null);
        mvc.perform(delete("/api/departments/"+first).header("Authorization","Bearer 1")).andExpect(status().isOk());
        assertThat(db.queryForObject("SELECT status FROM department WHERE dept_id=?",String.class,first)).isEqualTo("DISABLED");
        assertThat(db.queryForObject("SELECT status FROM team WHERE team_id=?",String.class,child)).isEqualTo("DISABLED");
        assertThat(db.queryForObject("SELECT status FROM team WHERE team_id=?",String.class,untouched)).isEqualTo("ENABLED");
        assertThat(db.queryForObject("SELECT COUNT(*) FROM user_department WHERE dept_id=?",Integer.class,first)).isEqualTo(1);
        mvc.perform(get("/api/departments/count").header("Authorization","Bearer 1")).andExpect(jsonPath("$.data.count").value(1));
        mvc.perform(get("/api/teams/count").header("Authorization","Bearer 1")).andExpect(jsonPath("$.data.count").value(1));
    }
    @Test void idempotentRelationsAndTeamConsistency() throws Exception {
        int dept=department("Relations",null);relation(dept,4);relation(dept,4);
        assertThat(db.queryForObject("SELECT COUNT(*) FROM user_department",Integer.class)).isEqualTo(1);
        int team=team(dept,4L);
        mvc.perform(delete("/api/user-departments").header("Authorization","Bearer 1").param("userId","4").param("deptId",""+dept))
            .andExpect(status().isBadRequest());
        mvc.perform(delete("/api/teams/"+team).header("Authorization","Bearer 1")).andExpect(status().isOk());
        for(int n=0;n<2;n++) mvc.perform(delete("/api/user-departments").header("Authorization","Bearer 1").param("userId","4").param("deptId",""+dept)).andExpect(status().isOk());
        relation(dept,4);
        assertThat(db.queryForObject("SELECT COUNT(*) FROM user_department",Integer.class)).isEqualTo(1);
        mvc.perform(get("/api/user-departments").header("Authorization","Bearer 1").param("userId","4"))
            .andExpect(jsonPath("$.data.length()").value(1));
    }
    @Test void departmentHeadAndTeamAssignmentBoundaries() throws Exception {
        int own=department("Own",3L),foreign=department("Foreign",7L);
        mvc.perform(put("/api/departments/"+foreign).header("Authorization","Bearer 3").contentType("application/json")
            .content("{\"deptName\":\"Forbidden\",\"leaderId\":1}" )).andExpect(status().isForbidden());
        mvc.perform(put("/api/departments/"+own).header("Authorization","Bearer 3").contentType("application/json")
            .content("{\"deptName\":\"Renamed\",\"leaderId\":3}" )).andExpect(status().isOk());
        mvc.perform(post("/api/teams").header("Authorization","Bearer 1").contentType("application/json")
            .content("{\"teamName\":\"NoRelation\",\"deptId\":"+own+",\"leaderId\":4}" )).andExpect(status().isBadRequest());
        relation(own,4);int t=team(own,4L);
        mvc.perform(put("/api/teams/"+t).header("Authorization","Bearer 1").contentType("application/json")
            .content("{\"teamName\":\"Moved\",\"deptId\":"+foreign+"}" )).andExpect(status().isForbidden());
        assertThat(db.queryForObject("SELECT dept_id FROM team WHERE team_id=?",Integer.class,t)).isEqualTo(own);
    }
    @Test void externalNameFailureRollsBackCreate() throws Exception {
        when(names.realNamesOf(anyCollection())).thenThrow(new BusinessException("INTERNAL_ERROR",500,"unavailable"));
        mvc.perform(post("/api/departments").header("Authorization","Bearer 1").contentType("application/json")
            .content("{\"deptName\":\"Rollback\",\"leaderId\":3}" )).andExpect(status().isInternalServerError());
        assertThat(db.queryForObject("SELECT COUNT(*) FROM department",Integer.class)).isZero();
    }
    @Test void membershipFailureNeverDeletesRelation() throws Exception {
        int dept=department("Dependency",null);relation(dept,5);
        when(membership.lockMemberOfDepartmentTeam(any(),any())).thenThrow(
            new BusinessException("INTERNAL_ERROR",500,"团队成员事实接口不可用"));
        mvc.perform(delete("/api/user-departments").header("Authorization","Bearer 1").param("userId","5").param("deptId",""+dept))
            .andExpect(status().isInternalServerError()).andExpect(jsonPath("$.error.code").value("INTERNAL_ERROR"));
        assertThat(db.queryForObject("SELECT status FROM user_department WHERE user_id=5",String.class)).isEqualTo("ENABLED");
    }
    @Test void cascadeDatabaseFailureRollsBackDepartmentAndTeam() throws Exception {
        int dept=department("Atomic",null);relation(dept,4);int child=team(dept,4L);
        db.execute("CREATE TRIGGER dept_validation_failure BEFORE UPDATE ON team FOR EACH ROW SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='injected validation failure'");
        try {
            mvc.perform(delete("/api/departments/"+dept).header("Authorization","Bearer 1"))
                .andExpect(status().isInternalServerError()).andExpect(jsonPath("$.error.code").value("INTERNAL_ERROR"))
                .andExpect(content().string(org.hamcrest.Matchers.not(org.hamcrest.Matchers.containsString("injected validation failure"))));
            assertThat(db.queryForObject("SELECT status FROM department WHERE dept_id=?",String.class,dept)).isEqualTo("ENABLED");
            assertThat(db.queryForObject("SELECT status FROM team WHERE team_id=?",String.class,child)).isEqualTo("ENABLED");
        } finally {db.execute("DROP TRIGGER dept_validation_failure");}
    }
    @Test void specRequiresRejectingExplicitNullDepartmentField() throws Exception {
        int dept=department("NullField",null);relation(dept,4);int child=team(dept,4L);
        mvc.perform(put("/api/teams/"+child).header("Authorization","Bearer 1").contentType("application/json")
            .content("{\"teamName\":\"Changed\",\"deptId\":null}"))
            .andExpect(status().isForbidden()).andExpect(jsonPath("$.error.code").value("FORBIDDEN"));
        assertThat(db.queryForObject("SELECT team_name FROM team WHERE team_id=?",String.class,child)).isEqualTo("Team");
        assertThat(db.queryForObject("SELECT dept_id FROM team WHERE team_id=?",Integer.class,child)).isEqualTo(dept);
        mvc.perform(put("/api/teams/"+child).header("Authorization","Bearer 1").contentType("application/json")
            .content("{\"teamName\":\"Changed\"}"))
            .andExpect(status().isOk());
        assertThat(db.queryForObject("SELECT team_name FROM team WHERE team_id=?",String.class,child)).isEqualTo("Changed");
    }
    @Test void specRequiresUnknownUserOnRemoveToReturnNotFound() throws Exception {
        int dept=department("MissingUser",null);
        mvc.perform(delete("/api/user-departments").header("Authorization","Bearer 1").param("userId","999").param("deptId",""+dept))
            .andExpect(status().isNotFound());
    }

    @Test void highLevelTargetsReturn400AndDepartmentHeadKeepsOwnScope() throws Exception {
        mvc.perform(post("/api/departments").header("Authorization","Bearer 1").contentType("application/json")
            .content("{\"deptName\":\"HighLeader\",\"leaderId\":1}"))
            .andExpect(status().isBadRequest()).andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
            .andExpect(jsonPath("$.error.fields.leaderId").exists());
        int own=department("OwnScope",3L),other=department("OtherScope",7L);
        mvc.perform(post("/api/teams").header("Authorization","Bearer 1").contentType("application/json")
            .content("{\"teamName\":\"HighLeaderTeam\",\"deptId\":"+own+",\"leaderId\":3}"))
            .andExpect(status().isBadRequest()).andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"));
        mvc.perform(post("/api/user-departments").header("Authorization","Bearer 3").contentType("application/json")
            .content("{\"userId\":5,\"deptId\":"+own+"}")).andExpect(status().isCreated());
        mvc.perform(post("/api/user-departments").header("Authorization","Bearer 3").contentType("application/json")
            .content("{\"userId\":5,\"deptId\":"+other+"}")).andExpect(status().isForbidden());
        assertThat(db.queryForObject("SELECT COUNT(*) FROM user_department WHERE user_id=5",Integer.class)).isEqualTo(1);
    }

    @Test void defaultAuthenticationAdapterRejectsAllIdentities() throws Exception {
        org.mockito.Mockito.doAnswer(i -> new com.pandora.server.adapters.UnavailableCurrentActor().authenticatedId(i.getArgument(0))).when(actors).authenticatedId(any());
        mvc.perform(get("/api/departments").header("Authorization","Bearer 1"))
            .andExpect(status().isUnauthorized()).andExpect(jsonPath("$.error.code").value("UNAUTHENTICATED"));
    }
    @Test void memberFactBlocksRemovalAndRelationsAreBidirectional() throws Exception {
        int first=department("MemberFirst",null),second=department("MemberSecond",null);
        relation(first,5);relation(second,5);relation(first,6);
        mvc.perform(get("/api/user-departments").header("Authorization","Bearer 1").param("userId","5")).andExpect(jsonPath("$.data.length()").value(2));
        mvc.perform(get("/api/user-departments").header("Authorization","Bearer 1").param("deptId",""+first)).andExpect(jsonPath("$.data.length()").value(2));
        when(membership.lockMemberOfDepartmentTeam(5L,first)).thenReturn(1);
        mvc.perform(delete("/api/user-departments").header("Authorization","Bearer 1").param("userId","5").param("deptId",""+first))
            .andExpect(status().isBadRequest()).andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"));
        assertThat(db.queryForObject("SELECT COUNT(*) FROM user_department WHERE status='ENABLED'",Integer.class)).isEqualTo(3);
        relation(first,4);relation(second,4);
        team(first,4L);team(first,4L);team(second,4L);
        for(int page=0;page<2;page++) mvc.perform(get("/api/teams").header("Authorization","Bearer 1").param("page",""+page).param("size","2"))
            .andExpect(status().isOk()).andExpect(jsonPath("$.data.total").value(3)).andExpect(jsonPath("$.data.last").value(page==1))
            .andExpect(jsonPath("$.data.items.length()").value(page==0?2:1));
    }

}
