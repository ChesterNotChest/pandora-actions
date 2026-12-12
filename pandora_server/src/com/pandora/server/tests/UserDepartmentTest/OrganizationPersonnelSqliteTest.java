package com.pandora.server.tests.UserDepartmentTest;
import com.pandora.server.repositories.DepartmentRepository.DepartmentRepository;
import com.pandora.server.repositories.TeamRepository.TeamRepository;
import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.services.AdminAuditLogModule.AdminAuditRecorder;
import com.pandora.server.services.RolePermissionModule.OrganizationCommandPermission;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.services.UserDepartmentModule.OrganizationAffiliationFacts;
import com.pandora.server.services.UserModule.SessionRevocation;
import com.pandora.server.services.UserModule.UserFacts;
import com.pandora.server.services.shared.organization.OrganizationModuleFacts;
import com.pandora.server.repositories.UserRepository.UserLifecycleLockAdapter;

import com.pandora.server.services.NotificationModule.OrganizationResourceRepairPort;

import com.pandora.server.schema.*;
import com.pandora.server.services.*;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import org.junit.jupiter.api.*;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.data.jpa.test.autoconfigure.DataJpaTest;
import org.springframework.boot.jdbc.test.autoconfigure.AutoConfigureTestDatabase;
import org.springframework.context.annotation.Import;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.context.jdbc.Sql;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.annotation.*;
import org.springframework.transaction.support.TransactionTemplate;
import org.springframework.jdbc.core.JdbcTemplate;
import java.nio.file.*;
import java.util.*;
import java.util.concurrent.*;
import java.util.concurrent.atomic.AtomicInteger;
import static org.assertj.core.api.Assertions.*;
import static org.mockito.Mockito.*;
import static org.mockito.ArgumentMatchers.*;
import com.pandora.server.requests.TeamSummary;
import com.pandora.server.requests.UserListRow;
import com.pandora.server.repositories.UserTeamRepository.UserTeamMembershipAdapter;

/** Real independent SQLite transactions, repositories and DB write guard; C is a throwing/capturing port double. */
@DataJpaTest(properties={"spring.config.import=","spring.flyway.enabled=false","spring.jpa.hibernate.ddl-auto=none",
    "spring.jpa.database-platform=org.hibernate.community.dialect.SQLiteDialect","spring.datasource.hikari.maximum-pool-size=3"})
@AutoConfigureTestDatabase(replace=AutoConfigureTestDatabase.Replace.NONE)
@Import({com.pandora.server.services.UserDepartmentModule.OrganizationPersonnelOperations.class, com.pandora.server.repositories.shared.PersistenceContextRepository.class, OrganizationPersonnelService.class,OrganizationCommandPermission.class,UserLifecycleLockAdapter.class,
    OrganizationAffiliationFacts.class,OrganizationModuleFacts.class,com.pandora.server.repositories.UserTeamRepository.UserTeamMembershipAdapter.class,
    TaskTopOrderService.class})
@Transactional(propagation=Propagation.NOT_SUPPORTED)
@Sql(statements = {
        "DROP TABLE IF EXISTS organization_write_guard", "DROP TABLE IF EXISTS team", "DROP TABLE IF EXISTS department",
        "CREATE TABLE organization_write_guard(id INTEGER PRIMARY KEY)","INSERT INTO organization_write_guard VALUES(1)",
        "CREATE TABLE department(dept_id INTEGER PRIMARY KEY AUTOINCREMENT,dept_name VARCHAR(64),leader_id BIGINT,status VARCHAR(16),created_at TIMESTAMP,updated_at TIMESTAMP)",
        "CREATE TABLE team(team_id INTEGER PRIMARY KEY AUTOINCREMENT,team_name VARCHAR(64),dept_id INTEGER,leader_id BIGINT,status VARCHAR(16),created_at TIMESTAMP,updated_at TIMESTAMP)",
        "DROP TABLE IF EXISTS app_user",
        "CREATE TABLE app_user ("
                + "user_id INTEGER PRIMARY KEY AUTOINCREMENT, "
                + "username VARCHAR(64) NOT NULL, "
                + "password_hash VARCHAR(100) NOT NULL, "
                + "real_name VARCHAR(64) NOT NULL, "
                + "id_card VARCHAR(18), email VARCHAR(128), birthday DATE, "
                + "position_name VARCHAR(16) NOT NULL, department_id INTEGER, team_id INTEGER, "
                + "phone VARCHAR(32), mbti VARCHAR(4), avatar_object_key VARCHAR(255), "
                + "status VARCHAR(16) NOT NULL DEFAULT 'ENABLED', "
                + "created_at TIMESTAMP, updated_at TIMESTAMP, "
                + "UNIQUE (username))",
        "DROP TABLE IF EXISTS task_user", "DROP TABLE IF EXISTS task",
        "CREATE TABLE task(id INTEGER PRIMARY KEY AUTOINCREMENT, department_id INTEGER NOT NULL, "
                + "responsible_user_id BIGINT, status VARCHAR(16) NOT NULL DEFAULT 'PENDING_REVIEW')",
        "CREATE TABLE task_user(id INTEGER PRIMARY KEY AUTOINCREMENT, task_id BIGINT NOT NULL, "
                + "user_id BIGINT NOT NULL, display_order INTEGER, disabled BOOLEAN NOT NULL DEFAULT 0)"
})
public class OrganizationPersonnelSqliteTest {
    @org.springframework.test.context.bean.override.mockito.MockitoBean
    com.pandora.server.services.shared.ConditionalReadRevisions revisions;

    static final Path FILE=file();static Path file(){try{return Files.createTempFile("organization-personnel-",".sqlite");}catch(Exception e){throw new IllegalStateException(e);}}
    @DynamicPropertySource static void database(DynamicPropertyRegistry r){r.add("spring.datasource.url",()->"jdbc:sqlite:"+FILE.toString().replace('\\','/')+"?busy_timeout=10000");r.add("spring.datasource.driver-class-name",()->"org.sqlite.JDBC");}
    @Autowired UserRepository users;@Autowired DepartmentRepository departments;@Autowired TeamRepository teams;
    @Autowired OrganizationPersonnelService service;@Autowired PlatformTransactionManager manager;@Autowired JdbcTemplate db;
    @MockitoBean OrganizationResourceRepairPort repair;@MockitoBean SessionRevocation sessions;@MockitoBean AdminAuditRecorder audit;
    @MockitoBean UserFacts userFacts;
    @Autowired OrganizationAffiliationFacts affiliations;@Autowired OrganizationModuleFacts facts;
    @Autowired com.pandora.server.repositories.UserTeamRepository.UserTeamMembershipAdapter membership;
    long admin,staff;int dep,team;UserFact actor;TransactionTemplate tx;
    @BeforeEach void seed(){
        tx=new TransactionTemplate(manager);
        tx.executeWithoutResult(status->{
            User a=new User("admin","管理员",Position.ADMIN);a.setPasswordHash("unused");admin=users.save(a).getId();
            User u=new User("staff","员工",Position.STAFF);u.setPasswordHash("unused");staff=users.save(u).getId();
            dep=departments.save(new Department("部门",null)).getDeptId();team=teams.save(new Team("团队",dep,null)).getTeamId();
        });actor=new UserFact(admin,Role.ADMIN);
    }
    void run(Runnable action){tx.executeWithoutResult(s->action.run());}
    @Test void repairFailureRollsBackAffiliationAndSlot(){
        run(()->service.appointTeamLeader(actor,team,staff));
        doThrow(new IllegalStateException("repair failed")).when(repair).repair(any());
        assertThatThrownBy(()->run(()->service.clearDepartment(actor,staff))).isInstanceOf(IllegalStateException.class);
        assertThat(db.queryForObject("SELECT team_id FROM app_user WHERE user_id=?",Integer.class,staff)).isEqualTo(team);
        assertThat(db.queryForObject("SELECT position_name FROM app_user WHERE user_id=?",String.class,staff)).isEqualTo("团队长");
        assertThat(db.queryForObject("SELECT leader_id FROM team WHERE team_id=?",Long.class,team)).isEqualTo(staff);
    }
    @Test void disableFailureRollsBackStatusAndLeader(){
        run(()->service.appointTeamLeader(actor,team,staff));doThrow(new IllegalStateException("repair failed")).when(repair).repair(any());
        assertThatThrownBy(()->run(()->service.disable(actor,staff))).isInstanceOf(IllegalStateException.class);
        assertThat(db.queryForObject("SELECT status FROM app_user WHERE user_id=?",String.class,staff)).isEqualTo("ENABLED");
        assertThat(db.queryForObject("SELECT leader_id FROM team WHERE team_id=?",Long.class,team)).isEqualTo(staff);
    }
    @Test void archiveFailureRollsBackRecursiveChanges(){
        run(()->service.appointTeamLeader(actor,team,staff));doThrow(new IllegalStateException("repair failed")).when(repair).repair(any());
        assertThatThrownBy(()->run(()->service.archiveDepartment(actor,dep))).isInstanceOf(IllegalStateException.class);
        assertThat(db.queryForObject("SELECT status FROM department WHERE dept_id=?",String.class,dep)).isEqualTo("ENABLED");
        assertThat(db.queryForObject("SELECT status FROM team WHERE team_id=?",String.class,team)).isEqualTo("ENABLED");
        assertThat(db.queryForObject("SELECT team_id FROM app_user WHERE user_id=?",Integer.class,staff)).isEqualTo(team);
    }
    @Test void sessionFailureRollsBackDeparture(){
        run(()->service.appointTeamLeader(actor,team,staff));doThrow(new IllegalStateException("session failed")).when(sessions).revokeAllOf(staff);
        assertThatThrownBy(()->run(()->service.disable(actor,staff))).isInstanceOf(IllegalStateException.class);
        assertThat(db.queryForObject("SELECT status FROM app_user WHERE user_id=?",String.class,staff)).isEqualTo("ENABLED");
        assertThat(db.queryForObject("SELECT leader_id FROM team WHERE team_id=?",Long.class,team)).isEqualTo(staff);
    }
    @Test void databaseFailureRollsBackArchiveAndLeaderSlots(){
        run(()->service.appointTeamLeader(actor,team,staff));
        db.execute("CREATE TRIGGER fail_team_archive BEFORE UPDATE OF status ON team WHEN NEW.status='DISABLED' BEGIN SELECT RAISE(ABORT,'injected persistence failure'); END");
        try {
            assertThatThrownBy(()->run(()->service.archiveDepartment(actor,dep))).isInstanceOf(RuntimeException.class);
            assertThat(db.queryForObject("SELECT status FROM department WHERE dept_id=?",String.class,dep)).isEqualTo("ENABLED");
            assertThat(db.queryForObject("SELECT team_id FROM app_user WHERE user_id=?",Integer.class,staff)).isEqualTo(team);
            assertThat(db.queryForObject("SELECT leader_id FROM team WHERE team_id=?",Long.class,team)).isEqualTo(staff);
        } finally {db.execute("DROP TRIGGER IF EXISTS fail_team_archive");}
    }
    @Test void restoreFailureRollsBackStatusAndHistoricalFields(){
        run(()->service.assignTeam(actor,staff,team));run(()->service.disable(actor,staff));
        doThrow(new IllegalStateException("C failed")).when(repair).repair(any());
        assertThatThrownBy(()->run(()->service.restore(actor,staff))).isInstanceOf(IllegalStateException.class);
        assertThat(db.queryForObject("SELECT status FROM app_user WHERE user_id=?",String.class,staff)).isEqualTo("DISABLED");
        assertThat(db.queryForObject("SELECT team_id FROM app_user WHERE user_id=?",Integer.class,staff)).isEqualTo(team);
    }
    @Test void effectiveFactsRequireCurrentRoleSlotAffiliationAndStatus(){
        run(()->service.appointTeamLeader(actor,team,staff));
        assertThat((Boolean)tx.execute(s->facts.ownsTeam(team,staff))).isTrue();
        assertThat((Boolean)tx.execute(s->membership.memberOfDepartmentTeam(staff,dep))).isTrue();
        assertThat((Integer)tx.execute(s->affiliations.find(staff).teams().size())).isEqualTo(1);
        db.update("UPDATE app_user SET status='DISABLED' WHERE user_id=?",staff);
        assertThat((Boolean)tx.execute(s->facts.ownsTeam(team,staff))).isFalse();
        assertThat((Boolean)tx.execute(s->membership.memberOfDepartmentTeam(staff,dep))).isFalse();
        assertThat((java.util.List<com.pandora.server.requests.TeamSummary>)tx.execute(s->affiliations.find(staff).teams())).isEmpty();
        db.update("UPDATE app_user SET status='ENABLED',position_name='员工',team_id=NULL WHERE user_id=?",staff);
        assertThat((Boolean)tx.execute(s->facts.ownsTeam(team,staff))).isFalse();
    }
    @Test void membershipLockUsesScalarFactsDespitePrimedUserCache(){
        run(()->service.assignTeam(actor,staff,team));
        tx.executeWithoutResult(s->{
            assertThat(users.findById(staff).orElseThrow().getTeamId()).isEqualTo(team);
            db.update("UPDATE app_user SET team_id=NULL WHERE user_id=?",staff);
            assertThat(membership.lockMemberOfDepartmentTeam(staff,dep)).isZero();
        });
    }
    @Test void realMemberQueryFiltersDepartedAndArchive(){
        run(()->service.assignTeam(actor,staff,team));
        assertThat((Long)tx.execute(s->users.findOrganizationMembers(dep,team,false,"",org.springframework.data.domain.PageRequest.of(0,20)).getTotalElements())).isEqualTo(1L);
        run(()->service.disable(actor,staff));
        assertThat((Long)tx.execute(s->users.findOrganizationMembers(dep,team,false,"",org.springframework.data.domain.PageRequest.of(0,20)).getTotalElements())).isZero();
        assertThat(db.queryForObject("SELECT department_id FROM app_user WHERE user_id=?",Integer.class,staff)).isEqualTo(dep);
    }
    @Test void writeGuardSerializesTwoAssignments() throws Exception {
        int other=tx.execute(s->departments.save(new Department("另一个部门",null)).getDeptId());
        CountDownLatch first=new CountDownLatch(1),release=new CountDownLatch(1);AtomicInteger calls=new AtomicInteger();
        doAnswer(a->{if(calls.incrementAndGet()==1){first.countDown();if(!release.await(5,TimeUnit.SECONDS))throw new IllegalStateException("timeout");}return null;}).when(repair).repair(any());
        var pool=Executors.newFixedThreadPool(2);
        try{
            var one=pool.submit(()->run(()->service.assignDepartment(actor,staff,dep)));
            assertThat(first.await(5,TimeUnit.SECONDS)).isTrue();
            var two=pool.submit(()->run(()->service.assignDepartment(actor,staff,other)));
            assertThat(two.isDone()).isFalse();release.countDown();one.get(10,TimeUnit.SECONDS);two.get(10,TimeUnit.SECONDS);
            assertThat(db.queryForObject("SELECT department_id FROM app_user WHERE user_id=?",Integer.class,staff)).isEqualTo(other);
            assertThat(calls.get()).isEqualTo(2);
        }finally{release.countDown();pool.shutdownNow();}
    }
    @Test void candidatePoolProjectsMissingAndInactiveDepartment(){
        for(Integer source:Arrays.asList(null,999999,dep)) {
            db.update("UPDATE department SET status='DISABLED' WHERE dept_id=?",dep);
            db.update("UPDATE app_user SET department_id=?,team_id=? WHERE user_id=?",
                    new Object[]{source,team,staff},new int[]{java.sql.Types.INTEGER,java.sql.Types.INTEGER,java.sql.Types.BIGINT});
            var page=tx.execute(t->users.findOrganizationMembers(null,null,true,"staff",org.springframework.data.domain.PageRequest.of(0,20)));
            assertThat(page.getTotalElements()).isEqualTo(1);
            assertThat(page.getContent().get(0).departmentId()).isNull();
            assertThat(page.getContent().get(0).teamId()).isNull();
            assertThat((Long)tx.execute(t->users.findOrganizationMembers(dep,null,false,"staff",org.springframework.data.domain.PageRequest.of(0,20)).getTotalElements())).isZero();
        }
        db.update("UPDATE app_user SET status='DISABLED' WHERE user_id=?",staff);
        assertThat((Long)tx.execute(t->users.findOrganizationMembers(null,null,true,"staff",org.springframework.data.domain.PageRequest.of(0,20)).getTotalElements())).isZero();
        db.update("UPDATE app_user SET status='ENABLED',position_name='创始人' WHERE user_id=?",staff);
        assertThat((Long)tx.execute(t->users.findOrganizationMembers(null,null,true,"staff",org.springframework.data.domain.PageRequest.of(0,20)).getTotalElements())).isZero();
    }
    @Test void departmentStackRetainsInvalidTeamMembers(){
        int other=tx.execute(t->departments.save(new Department("其他部门",null)).getDeptId());
        int foreign=tx.execute(t->teams.save(new Team("其他团队",other,null)).getTeamId());
        db.update("UPDATE team SET status='DISABLED' WHERE team_id=?",team);
        for(int stale:List.of(999999,team,foreign)) {
            db.update("UPDATE app_user SET department_id=?,team_id=? WHERE user_id=?",dep,stale,staff);
            var page=tx.execute(t->users.findOrganizationMembers(dep,null,false,"staff",org.springframework.data.domain.PageRequest.of(0,20)));
            assertThat(page.getTotalElements()).isEqualTo(1);
            assertThat(page.getContent().get(0).departmentId()).isEqualTo(dep);
            assertThat(page.getContent().get(0).teamId()).isNull();
            assertThat((Long)tx.execute(t->users.findOrganizationMembers(null,stale,false,"staff",org.springframework.data.domain.PageRequest.of(0,20)).getTotalElements())).isZero();
            assertThat((Long)tx.execute(t->users.findOrganizationMembers(null,null,true,"staff",org.springframework.data.domain.PageRequest.of(0,20)).getTotalElements())).isZero();
        }
    }
    @Test void candidatePoolReadsArePureAndPaged(){
        db.update("UPDATE app_user SET username='pool-match-a',department_id=999999,team_id=?,position_name='团队长' WHERE user_id=?",team,staff);
        db.update("UPDATE team SET leader_id=? WHERE team_id=?",staff,team);
        long second=tx.execute(t->{User u=new User("pool-match-b","池中人员",Position.STAFF);u.setPasswordHash("unused");return users.save(u).getId();});
        var pageable=org.springframework.data.domain.PageRequest.of(0,1,org.springframework.data.domain.Sort.by("id"));
        var first=tx.execute(t->users.findOrganizationMembers(null,null,true,"pool-match",pageable));
        var next=tx.execute(t->users.findOrganizationMembers(null,null,true,"pool-match",pageable.next()));
        assertThat(first.getTotalElements()).isEqualTo(2);assertThat(next.getTotalElements()).isEqualTo(2);
        assertThat(first.getContent()).extracting(com.pandora.server.requests.UserListRow::id).containsExactly(staff);
        assertThat(next.getContent()).extracting(com.pandora.server.requests.UserListRow::id).containsExactly(second);
        assertThat(db.queryForObject("SELECT department_id FROM app_user WHERE user_id=?",Integer.class,staff)).isEqualTo(999999);
        assertThat(db.queryForObject("SELECT team_id FROM app_user WHERE user_id=?",Integer.class,staff)).isEqualTo(team);
        assertThat(db.queryForObject("SELECT position_name FROM app_user WHERE user_id=?",String.class,staff)).isEqualTo("团队长");
        assertThat(db.queryForObject("SELECT leader_id FROM team WHERE team_id=?",Long.class,team)).isEqualTo(staff);
        verifyNoInteractions(repair);
    }
    @Test void repairFailureRollsBackStaleAffiliation(){
        db.update("UPDATE app_user SET department_id=999999,team_id=?,position_name='团队长' WHERE user_id=?",team,staff);
        db.update("UPDATE team SET leader_id=? WHERE team_id=?",staff,team);
        doThrow(new IllegalStateException("C failed")).when(repair).repair(any());
        assertThatThrownBy(()->run(()->service.assignDepartment(actor,staff,dep))).isInstanceOf(IllegalStateException.class);
        assertThat(db.queryForObject("SELECT department_id FROM app_user WHERE user_id=?",Integer.class,staff)).isEqualTo(999999);
        assertThat(db.queryForObject("SELECT team_id FROM app_user WHERE user_id=?",Integer.class,staff)).isEqualTo(team);
        assertThat(db.queryForObject("SELECT position_name FROM app_user WHERE user_id=?",String.class,staff)).isEqualTo("团队长");
        assertThat(db.queryForObject("SELECT leader_id FROM team WHERE team_id=?",Long.class,team)).isEqualTo(staff);
    }

}
