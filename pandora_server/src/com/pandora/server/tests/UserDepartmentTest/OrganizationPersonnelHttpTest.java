package com.pandora.server.tests.UserDepartmentTest;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.controller.*;
import com.pandora.server.services.*;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import com.pandora.server.schema.Role;
import org.junit.jupiter.api.*;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.setup.MockMvcBuilders;
import org.springframework.http.converter.json.JacksonJsonHttpMessageConverter;
import tools.jackson.databind.json.JsonMapper;
import java.util.*;
import static org.mockito.Mockito.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;
/** HTTP dispatch/strict shape contracts; business rules and real transactions are tested in the command/SQLite suites. */
public class OrganizationPersonnelHttpTest {
    OrganizationPersonnelService commands;PermissionService permissions;DepartmentService departments;TeamService teams;MockMvc mvc;
    UserFact admin=new UserFact(1L,Role.ADMIN);
    @BeforeEach void setup(){
        commands=mock(OrganizationPersonnelService.class);permissions=mock(PermissionService.class);departments=mock(DepartmentService.class);teams=mock(TeamService.class);
        when(permissions.currentActor("Bearer 1")).thenReturn(admin);
        var mapper=JsonMapper.builder().findAndAddModules();UserRequestJsonStrictness.configure(mapper);
        mvc=MockMvcBuilders.standaloneSetup(new OrganizationPersonnelController(commands,permissions,departments,teams),new DepartmentController(departments),new TeamController(teams))
            .setMessageConverters(new JacksonJsonHttpMessageConverter(mapper.build())).setControllerAdvice(new GlobalExceptionHandler()).build();
    }
    @Test void retiredRoutesAre404()throws Exception{
        for(String path:List.of("/api/user-departments","/api/teams/11/members","/api/users/3/teams")){
            mvc.perform(get(path).header("Authorization","Bearer 1")).andExpect(status().isNotFound());
            mvc.perform(post(path).header("Authorization","Bearer 1").contentType("application/json").content("{}")).andExpect(status().isNotFound());
            mvc.perform(delete(path).header("Authorization","Bearer 1")).andExpect(status().isNotFound());
        }
        verifyNoInteractions(commands,departments,teams);
    }
    @Test void commandsDispatchOnlyDeclaredFacts()throws Exception{
        mvc.perform(put("/api/users/3/department").header("Authorization","Bearer 1").contentType("application/json").content("{\"departmentId\":10}")).andExpect(status().isOk());
        verify(commands).assignDepartment(admin,3L,10);
        mvc.perform(put("/api/users/3/team").header("Authorization","Bearer 1").contentType("application/json").content("{\"teamId\":11}")).andExpect(status().isOk());
        verify(commands).assignTeam(admin,3L,11);
        mvc.perform(delete("/api/users/3/team").header("Authorization","Bearer 1")).andExpect(status().isOk());verify(commands).clearTeam(admin,3L);
        mvc.perform(delete("/api/users/3/department").header("Authorization","Bearer 1")).andExpect(status().isOk());verify(commands).clearDepartment(admin,3L);
        mvc.perform(post("/api/users/3/restore").header("Authorization","Bearer 1")).andExpect(status().isOk());verify(commands).restore(admin,3L);
    }
    @Test void leaderCommandsAreSeparateFromRename()throws Exception{
        mvc.perform(put("/api/departments/10/leader").header("Authorization","Bearer 1").contentType("application/json").content("{\"userId\":3}")).andExpect(status().isOk());verify(departments).appointLeader(10,3L);
        mvc.perform(delete("/api/departments/10/leader").header("Authorization","Bearer 1")).andExpect(status().isOk());verify(departments).clearLeader(10);
        mvc.perform(put("/api/teams/11/leader").header("Authorization","Bearer 1").contentType("application/json").content("{\"userId\":3}")).andExpect(status().isOk());verify(teams).appointLeader(11,3L);
        mvc.perform(delete("/api/teams/11/leader").header("Authorization","Bearer 1")).andExpect(status().isOk());verify(teams).clearLeader(11);
    }
    @Test void unknownAndRetiredFieldsFailBeforeServices()throws Exception{
        for(String field:List.of("teamId","position","role","leaderId","extra"))mvc.perform(put("/api/users/3/department").header("Authorization","Bearer 1").contentType("application/json").content("{\"departmentId\":10,\""+field+"\":null}")).andExpect(status().isBadRequest()).andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED")).andExpect(jsonPath("$.error.fields."+field).exists());
        mvc.perform(put("/api/departments/10").header("Authorization","Bearer 1").contentType("application/json").content("{\"deptName\":\"名称\",\"leaderId\":null}")).andExpect(status().isBadRequest());
        mvc.perform(put("/api/teams/11").header("Authorization","Bearer 1").contentType("application/json").content("{\"teamName\":\"名称\",\"deptId\":null}")).andExpect(status().isForbidden());
        verifyNoInteractions(commands,departments,teams);
    }
    @Test void teamDepartmentChangeIsForbiddenBeforeServices()throws Exception{
        for(String value:List.of("null","20")) {
            mvc.perform(put("/api/teams/11").header("Authorization","Bearer 1")
                    .contentType("application/json").content("{\"teamName\":\"名称\",\"deptId\":"+value+"}"))
                    .andExpect(status().isForbidden()).andExpect(jsonPath("$.error.code").value("FORBIDDEN"));
        }
        verifyNoInteractions(commands,departments,teams);
    }

}
