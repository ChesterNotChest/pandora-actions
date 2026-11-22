package com.pandora.server.tests;
import com.pandora.server.adapters.UserLifecycleLockAdapter;
import com.pandora.server.ports.OrganizationResourceRepairPort;
import com.pandora.server.repositories.*;
import com.pandora.server.schema.*;
import com.pandora.server.services.*;
import com.pandora.server.services.PermissionEvaluator.UserFact;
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

/** Real independent SQLite transactions, repositories and DB write guard; C is a throwing/capturing port double. */
@DataJpaTest(properties={"spring.config.import=","spring.flyway.enabled=false","spring.jpa.hibernate.ddl-auto=none",
    "spring.jpa.database-platform=org.hibernate.community.dialect.SQLiteDialect","spring.datasource.hikari.maximum-pool-size=3"})
@AutoConfigureTestDatabase(replace=AutoConfigureTestDatabase.Replace.NONE)
@Import({OrganizationPersonnelService.class,OrganizationCommandPermission.class,UserLifecycleLockAdapter.class,
    OrganizationAffiliationFacts.class,OrganizationModuleFacts.class,com.pandora.server.adapters.UserTeamMembershipAdapter.class})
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
                + "phone VARCHAR(32), mbti VARCHAR(4), avatar_path VARCHAR(255), "
                + "status VARCHAR(16) NOT NULL DEFAULT 'ENABLED', "
                + "created_at TIMESTAMP, updated_at TIMESTAMP, "
                + "UNIQUE (username))"
})
class OrganizationPersonnelSqliteTest {
    static final Path FILE=file();static Path file(){try{return Files.createTempFile("organization-personnel-",".sqlite");}catch(Exception e){throw new IllegalStateException(e);}}
    @DynamicPropertySource static void database(DynamicPropertyRegistry r){r.add("spring.datasource.url",()->"jdbc:sqlite:"+FILE.toString().replace('\\','/')+"?busy_timeout=10000");r.add("spring.datasource.driver-class-name",()->"org.sqlite.JDBC");}
    @Autowired UserRepository users;@Autowired DepartmentRepository departments;@Autowired TeamRepository teams;
    @Autowired OrganizationPersonnelService service;@Autowired PlatformTransactionManager manager;@Autowired JdbcTemplate db;
    @MockitoBean OrganizationResourceRepairPort repair;@MockitoBean SessionRevocation sessions;@MockitoBean AdminAuditRecorder audit;
    @MockitoBean UserFacts userFacts;
    @Autowired OrganizationAffiliationFacts affiliations;@Autowired OrganizationModuleFacts facts;
    @Autowired com.pandora.server.adapters.UserTeamMembershipAdapter membership;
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
}
