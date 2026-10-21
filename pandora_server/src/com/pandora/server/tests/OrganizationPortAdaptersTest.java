package com.pandora.server.tests;

import com.pandora.server.adapters.UserNamesAdapter;
import com.pandora.server.adapters.UserTeamMembershipAdapter;
import com.pandora.server.repositories.UserRepository;
import com.pandora.server.repositories.UserTeamRepository;
import com.pandora.server.schema.Position;
import com.pandora.server.schema.User;
import com.pandora.server.services.TeamService;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.util.Collection;
import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyCollection;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

/**
 * 组织模块对用户姓名与团队成员两条共享端口的真实适配。
 *
 * <p>姓名属于用户领域，适配器保留对用户仓储的读取；团队成员事实跨领域，
 * 团队标识经 {@link TeamService} 的窄事实入口取得，成员关系仍读本领域仓储。
 */
@ExtendWith(MockitoExtension.class)
class OrganizationPortAdaptersTest {

    @Mock
    private UserRepository users;

    @Mock
    private TeamService teams;

    @Mock
    private UserTeamRepository memberships;

    @Test
    @DisplayName("姓名端口只返回有效用户，空集合不查库")
    void namesComeFromEnabledUsers() {
        UserNamesAdapter adapter = new UserNamesAdapter(users);
        User alice = new User("alice", "张三", Position.STAFF);
        EntityIds.assign(alice, "id", 5L);
        User bob = new User("bob", "李四", Position.STAFF);
        EntityIds.assign(bob, "id", 6L);
        when(users.findByIdInAndStatus(anyCollection(), any()))
                .thenAnswer(invocation -> {
                    Collection<Long> ids = invocation.getArgument(0);
                    return List.of(alice, bob).stream()
                            .filter(user -> ids.contains(user.getId()))
                            .toList();
                });

        Map<Long, String> names = adapter.realNamesOf(List.of(5L, 6L));

        assertEquals(Map.of(5L, "张三", 6L, "李四"), names);
        assertEquals(Map.of(), adapter.realNamesOf(List.of()));
        assertEquals(Map.of(), adapter.realNamesOf(null));
    }

    @Test
    @DisplayName("成员端口经团队服务取部门有效团队，再查本领域关系表")
    void membershipUsesTeamServiceFactAndOwnRepository() {
        UserTeamMembershipAdapter adapter = new UserTeamMembershipAdapter(teams, memberships);
        when(teams.enabledTeamIdsOfDepartment(100)).thenReturn(List.of(10, 11));
        when(memberships.existsByUserIdAndTeamIdInAndDisabledFalse(
                5L, List.of(10, 11))).thenReturn(true);

        assertTrue(adapter.memberOfDepartmentTeam(5L, 100));
        assertFalse(adapter.memberOfDepartmentTeam(null, 100));
        assertFalse(adapter.memberOfDepartmentTeam(5L, null));
    }

    @Test
    @DisplayName("部门下没有有效团队时直接返回 false，不查询关系表")
    void emptyDepartmentDoesNotQueryMemberships() {
        when(teams.enabledTeamIdsOfDepartment(100)).thenReturn(List.of());

        assertFalse(new UserTeamMembershipAdapter(teams, memberships)
                .memberOfDepartmentTeam(5L, 100));
        verify(memberships, never()).existsByUserIdAndTeamIdInAndDisabledFalse(any(), any());
    }
}
