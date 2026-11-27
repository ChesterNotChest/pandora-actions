package com.pandora.server.tests.UserDepartmentTest;
import com.pandora.server.controller.*;
import com.pandora.server.requests.*;
import org.junit.jupiter.api.Test;
import tools.jackson.databind.json.JsonMapper;
import tools.jackson.core.JacksonException;
import java.util.*;
import static org.assertj.core.api.Assertions.*;
public class OrganizationPersonnelJsonTest {
    JsonMapper mapper(){var b=JsonMapper.builder().findAndAddModules();UserRequestJsonStrictness.configure(b);return b.build();}
    @Test void forbiddenFieldsIncludingNullAreRejected(){
        var json=mapper();
        for(var type:List.of(UserDtos.CreateRequest.class,UserDtos.UpdateRequest.class,UserDtos.SelfUpdateRequest.class))
            for(var field:List.of("position","role","departmentId","teamId","department_id","team_id"))
                assertThatThrownBy(()->json.readValue("{\""+field+"\":null}",type)).as(type+" "+field).isInstanceOf(JacksonException.class);
        for(var type:List.of(CreateDepartmentRequest.class,UpdateDepartmentRequest.class,CreateTeamRequest.class,UpdateTeamRequest.class))
            assertThatThrownBy(()->json.readValue("{\"leaderId\":null}",type)).isInstanceOf(JacksonException.class);
        assertThatThrownBy(()->json.readValue("{\"deptId\":null}",UpdateTeamRequest.class)).isInstanceOf(JacksonException.class);
    }
    @Test void newOrganizationRequestsDeserialize(){
        assertThat(mapper().readValue("{\"deptName\":\"部门\"}",CreateDepartmentRequest.class).deptName()).isEqualTo("部门");
        assertThat(mapper().readValue("{\"teamName\":\"团队\",\"deptId\":10}",CreateTeamRequest.class).deptId()).isEqualTo(10);
        assertThat(mapper().readValue("{\"userId\":3}",OrganizationPersonnelController.LeaderAppointment.class).userId()).isEqualTo(3L);
    }
}
