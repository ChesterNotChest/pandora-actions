package com.pandora.server.tests.JournalTest;
import com.pandora.server.repositories.JournalRepository.JournalRepository;
import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.services.JournalModule.JournalAccess;
import com.pandora.server.services.JournalModule.JournalReader;
import com.pandora.server.services.JournalModule.JournalWriter;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.services.shared.BusinessDate;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.tests.shared.ModuleTestConfiguration;
import com.pandora.server.tests.shared.TestDatabaseFixtures;

import com.pandora.server.services.JournalService;
import com.pandora.server.services.JournalWriteService;





import com.pandora.server.requests.*;
import com.pandora.server.schema.*;
import com.pandora.server.services.*;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;
import java.time.*;
import java.util.*;
import java.util.concurrent.*;
import static org.junit.jupiter.api.Assertions.*;

@SpringBootTest @ActiveProfiles("test")
@EnabledIfEnvironmentVariable(named="PANDORA_MYSQL_TEST", matches="true")
@org.springframework.context.annotation.Import(ModuleTestConfiguration.class)
public class JournalMysqlTest {
    @Autowired JournalWriteService writer;
    @Autowired JournalService reader;
    @Autowired ModuleTestConfiguration.TestUsers users;
    @Autowired BusinessDate dates;
    @Autowired JdbcTemplate jdbc;
    @Autowired PlatformTransactionManager manager;
    @Autowired JournalRepository journals;
    @Autowired JournalAccess access;
    private final Set<Long> fixtureUsers = ConcurrentHashMap.newKeySet();
    private PermissionEvaluator.UserFact user(Role role) {
        PermissionEvaluator.UserFact user = users.create(role);
        fixtureUsers.add(user.id());
        return user;
    }
    @AfterEach void removeOwnedJournalRows() {
        try {
            TestDatabaseFixtures.deleteJournalRowsFor(jdbc, fixtureUsers);
        } finally {
            fixtureUsers.clear();
        }
    }
    private void code(int expected, Runnable work) {
        assertEquals(expected, assertThrows(BusinessException.class, work::run).status());
    }
    private void seed(PermissionEvaluator.UserFact owner, LocalDate date, String content, boolean disabled) {
        jdbc.update("insert into journal(content,creator_id,business_date,disabled) values(?,?,?,?)",
                content, owner.id(), date, disabled);
    }
    @Test void fixtureIdentityDoesNotCollideWithPersistedJournalRows() {
        TestDatabaseFixtures.requireIsolatedDatabase(jdbc);
        long legacyCreator=1L;
        LocalDate residualDate=dates.today().minusDays(400);
        int inserted=0;
        try {
            inserted=jdbc.update("insert ignore into journal(content,creator_id,business_date,disabled) values(?,?,?,false)",
                    "隔离前残留",legacyCreator,residualDate);
            PermissionEvaluator.UserFact owner=user(Role.EMPLOYEE);
            assertTrue(owner.id()>ModuleTestConfiguration.TestUsers.LEGACY_ID_LIMIT,
                    "测试身份必须避开持久化测试库中 1-based 的历史 ID 区间");
            assertNotEquals(legacyCreator,owner.id());
            seed(owner,dates.today(),"本轮新身份",false);
            assertEquals(1,jdbc.queryForObject(
                    "select count(*) from journal where creator_id=? and business_date=?",
                    Integer.class,owner.id(),dates.today()));
        } finally {
            if(inserted==1) jdbc.update(
                    "delete from journal where creator_id=? and business_date=?",legacyCreator,residualDate);
        }
    }
    @Test void rewritePreservesIdentityAndRejectsHistoricalAndUnauthorizedWrites() {
        PermissionEvaluator.UserFact owner=user(Role.EMPLOYEE), peer=user(Role.EMPLOYEE), admin=user(Role.ADMIN);
        LocalDate today=dates.today();
        String original="  @任务 12\n第一项\n第二项  ";
        JournalView first=writer.save(owner,owner.id(),today,original);
        assertNotNull(first.createdAt(),"保存响应必须回传创建时刻");
        JournalView read=reader.get(owner,first.id());
        assertEquals(original,read.content());
        assertNotNull(read.createdAt(),"读取视图必须回传创建时刻");
        assertTrue(Math.abs(Duration.between(first.createdAt(),read.createdAt()).toMillis())<2,
                "读取视图的创建时刻必须与写入时一致");
        JournalView second=writer.save(owner,owner.id(),today,"改写");
        assertEquals(first.id(),second.id()); assertEquals(first.creatorId(),second.creatorId());
        assertEquals(first.date(),second.date());
        assertTrue(Math.abs(Duration.between(first.createdAt(),second.createdAt()).toMillis())<2,
                "改写不改变创建时刻");
        code(403,()->writer.save(peer,owner.id(),today,"不得保存"));
        code(403,()->reader.get(peer,first.id()));
        assertEquals("改写",reader.get(owner,first.id()).content());
        assertEquals(first.id(),writer.save(admin,owner.id(),today,"管理员当天改写").id());
        // 历史行连创建时刻一起前移：可编辑窗口按「新建后 24 小时」判定。
        jdbc.update("insert into journal(content,creator_id,business_date,disabled,created_at) "
                        + "values(?,?,?,false, utc_timestamp(3) - interval 3 day)",
                "历史",owner.id(),today.minusDays(1));
        long historical=jdbc.queryForObject("select id from journal where creator_id=? and business_date=?",
                Long.class,owner.id(),today.minusDays(1));
        code(409,()->writer.rewrite(admin,historical,"历史补写成功后不可再改"));
        code(403,()->writer.rewrite(peer,historical,"无权"));
        seed(owner,today.minusDays(3),"窗口外",false);
        jdbc.update("update journal set created_at=utc_timestamp(3)-interval 3 day where creator_id=? and business_date=?",owner.id(),today.minusDays(3));
        long oldId=jdbc.queryForObject("select id from journal where creator_id=? and business_date=?",Long.class,owner.id(),today.minusDays(3));
        code(409,()->writer.rewrite(owner,oldId,"不得修改"));
        JournalView backfilled=writer.save(admin,owner.id(),today.minusDays(2),"允许补写前天");
        assertEquals(today.minusDays(2),backfilled.date());
        assertEquals("补写后仍可改",writer.rewrite(admin,backfilled.id(),"补写后仍可改").content());
        code(409,()->writer.save(owner,owner.id(),today.plusDays(1),"不允许未来"));
        code(404,()->writer.rewrite(owner,Long.MAX_VALUE,"不存在"));
        code(404,()->writer.save(admin,Long.MAX_VALUE,today,"用户不存在"));
        code(400,()->writer.save(owner,owner.id(),today," \n"));
        assertEquals("历史",reader.get(admin,historical).content());
    }
    @org.junit.jupiter.api.RepeatedTest(5) void concurrentFirstSaveKeepsOneIdentity() throws Exception {
        PermissionEvaluator.UserFact owner=user(Role.EMPLOYEE); LocalDate today=dates.today();
        String username="journal-concurrent-"+owner.id();
        jdbc.update("update app_user set username=?,real_name='并发日志' where user_id=?",username,owner.id());
        ExecutorService pool=Executors.newFixedThreadPool(2);
        CountDownLatch start=new CountDownLatch(1);
        try {
            Future<JournalView> a=pool.submit(()->{start.await();return writer.save(owner,owner.id(),today,"甲");});
            Future<JournalView> b=pool.submit(()->{start.await();return writer.save(owner,owner.id(),today,"乙");});
            start.countDown();
            assertEquals(a.get(15,TimeUnit.SECONDS).id(),b.get(15,TimeUnit.SECONDS).id());
            assertEquals(1,jdbc.queryForObject("select count(*) from journal where creator_id=? and business_date=?",
                    Integer.class,owner.id(),today));
        } finally {
            pool.shutdownNow();
            jdbc.update("delete from app_user where user_id=?",owner.id());
        }
    }
    @Test void queriesUseTenCalendarDaysStablePagesAndHierarchy() {
        PermissionEvaluator.UserFact head=user(Role.DEPARTMENT_HEAD), employee=user(Role.EMPLOYEE), peer=user(Role.DEPARTMENT_HEAD);
        users.manage(head,employee);
        LocalDate today=dates.today();
        for(int days:new int[]{0,2,5,9,10}) seed(employee,today.minusDays(days),"日志"+days,false);
        PageResult<JournalView> first=reader.recent(head,employee.id(),0,2);
        PageResult<JournalView> next=reader.recent(head,employee.id(),1,2);
        assertEquals(4,first.total()); assertFalse(first.last()); assertTrue(next.last());
        assertEquals(List.of(today,today.minusDays(2)),first.items().stream().map(JournalView::date).toList());
        assertEquals(List.of(today.minusDays(5),today.minusDays(9)),next.items().stream().map(JournalView::date).toList());
        assertEquals(first,reader.recent(head,employee.id(),0,2));
        assertTrue(reader.recent(head,employee.id(),Integer.MAX_VALUE,100).items().isEmpty());
        code(403,()->reader.recent(peer,head.id(),0,20));
        code(403,()->reader.recent(employee,head.id(),0,20));
        code(400,()->reader.page(head,employee.id(),today,today.minusDays(1),0,20));
        code(404,()->reader.recent(head,Long.MAX_VALUE,0,20));
    }
    @Test void greenWallCountsVisibleOriginalsOnceWithoutDeletedOrPersonalDetails() {
        PermissionEvaluator.UserFact employee=user(Role.EMPLOYEE), peer=user(Role.EMPLOYEE);
        LocalDate today=dates.today();
        writer.save(employee,employee.id(),today,"第一稿");
        writer.save(employee,employee.id(),today,"第二稿");
        seed(employee,today.minusDays(1),"已删除",true);
        seed(peer,today,"不可见",false);
        assertEquals(List.of(new JournalDayCount(today,1)),reader.greenWall(employee,today.minusDays(1),today));
        assertEquals(List.of("date","count"), Arrays.stream(JournalDayCount.class.getRecordComponents())
                .map(java.lang.reflect.RecordComponent::getName).toList());
        jdbc.update("update journal set disabled=true where creator_id=?",employee.id());
        assertTrue(reader.greenWall(employee,today.minusDays(1),today).isEmpty());
    }
    @Test void businessDateUsesConfiguredFixedOffsetAndRejectsInvalidZone() {
        Clock utc=Clock.fixed(Instant.parse("2026-10-16T16:00:00Z"),ZoneOffset.UTC);
        assertEquals(LocalDate.of(2026,10,17),new BusinessDate(utc,"+08:00").today());
        assertEquals(LocalDate.of(2026,10,16),new BusinessDate(utc,"+00:00").today());
        assertThrows(IllegalArgumentException.class,()->new BusinessDate(utc,"Asia/Shanghai"));
        assertThrows(IllegalArgumentException.class,()->new BusinessDate(utc,"+15:00"));
    }
    @Test void queryScopeUsesCurrentRoleFactsBeforeCountingPagingAndAggregation() {
        PermissionEvaluator.UserFact head=user(Role.DEPARTMENT_HEAD), owner=user(Role.EMPLOYEE);
        users.manage(head,owner);
        LocalDate today=dates.today();
        seed(owner,today,"可见",false);
        seed(owner,today.minusDays(1),"已删除",true);
        assertEquals(1,reader.page(head,owner.id(),today.minusDays(1),today,0,1).total());
        long visible=reader.greenWall(head,today,today).stream().mapToLong(JournalDayCount::count).sum();
        var otherHead=user(Role.DEPARTMENT_HEAD);
        users.manage(otherHead,owner);
        code(403,()->reader.page(head,owner.id(),today.minusDays(1),today,0,1));
        assertEquals(visible-1,reader.greenWall(head,today,today).stream().mapToLong(JournalDayCount::count).sum());
        users.manage(head,owner);
        assertEquals(1,reader.page(head,owner.id(),today.minusDays(1),today,0,1).total());
        // 仓储的空可见集合必须只返回本人，不能意外扩大到全部数据。
        new TransactionTemplate(manager).execute(status -> {
            JournalRepository.Scope empty=new JournalRepository.Scope(head.id(),false,Set.of());
            assertEquals(0,journals.count(empty,owner.id(),today,today));
            assertTrue(journals.page(empty,owner.id(),today,today,0,1).isEmpty());
            assertTrue(journals.greenWall(empty,today,today).isEmpty());
            JournalRepository.Scope all=new JournalRepository.Scope(head.id(),true,Set.of());
            assertEquals(1,journals.count(all,owner.id(),today,today));
            return null;
        });
    }
    @Test void subordinateListExcludesSelfAndHigherPositions() {
        PermissionEvaluator.UserFact lead=user(Role.TEAM_LEAD), member=user(Role.EMPLOYEE),
                boss=user(Role.FOUNDER);
        users.manage(lead,member);
        LocalDate today=dates.today();
        seed(lead,today,"本人日志",false);
        seed(member,today,"下属日志",false);
        seed(boss,today,"上级日志",false);
        jdbc.update("update app_user set username=?,real_name='张三' where user_id=?",
                "journal-subordinate-" + member.id(), member.id());
        try {
            PageResult<JournalScopeView> page=reader.subordinates(lead,null,null,0,20);
            assertEquals(1,page.total(),"只返回职位严格更低者");
            JournalScopeView only=page.items().get(0);
            assertEquals(member.id(),only.creatorId());
            assertEquals("下属日志",only.content());
            assertEquals(today,only.date());
            assertEquals("张三",only.creatorName());
            assertEquals("员工",only.positionName());

            assertEquals(0,reader.subordinates(member,null,null,0,20).total(),"无下属时为空集合");
        } finally {
            jdbc.update("delete from app_user where user_id=?",member.id());
        }
    }
    @Test void subordinatePersonAndDateFiltersKeepScopeSelfExclusionAndCounts() {
        var lead = user(Role.TEAM_LEAD);
        var member = user(Role.EMPLOYEE);
        var boss = user(Role.DEPARTMENT_HEAD);
        users.manage(lead,member);
        LocalDate today = dates.today();
        String name = "筛选" + member.id();
        for (var person : List.of(lead, member, boss)) {
            jdbc.update("update app_user set username=?,real_name=? where user_id=?",
                    "filter"+person.id(), name, person.id());
        }
        try {
            seed(lead,today,"本人不可混入",false);
            seed(boss,today,"上级不可越权",false);
            seed(member,today,"今天",false);
            seed(member,today.minusDays(1),"昨天",false);
            var first = reader.subordinates(lead,today.minusDays(1),today,name,0,1);
            assertEquals(2,first.total()); assertFalse(first.last());
            assertEquals(member.id(),first.items().get(0).creatorId());
            assertEquals(today,first.items().get(0).date());
            var second = reader.subordinates(lead,today.minusDays(1),today,name,1,1);
            assertTrue(second.last()); assertEquals(today.minusDays(1),second.items().get(0).date());
            assertEquals(1,reader.subordinates(lead,today,today,"FILTER"+member.id(),0,20).total());
            assertEquals(0,reader.subordinates(member,today.minusDays(1),today,name,0,20).total());
            assertEquals(0,reader.subordinates(lead,today.minusDays(1),today,"%",0,20).total());
            code(400,()->reader.subordinates(lead,today,today.minusDays(1),name,0,20));
        } finally {
            for (var person : List.of(lead,member,boss)) jdbc.update("delete from app_user where user_id=?",person.id());
        }
    }
    @Test void crossingEditWindowDuringWriteRollsBackOriginal() {
        PermissionEvaluator.UserFact owner=user(Role.EMPLOYEE);
        java.util.concurrent.atomic.AtomicInteger calls=new java.util.concurrent.atomic.AtomicInteger();
        Clock crossing=new Clock() {
            public ZoneId getZone() { return ZoneOffset.ofHours(8); }
            public Clock withZone(ZoneId zone) { return this; }
            public Instant instant() { return Instant.parse(calls.getAndIncrement()==0
                    ? "2026-10-16T15:59:59Z" : "2026-10-16T16:00:00Z"); }
        };
        JournalWriter crossingWriter=new JournalWriter(journals,users,access,new BusinessDate(crossing,"+08:00"));
        seed(owner,LocalDate.of(2026,10,14),"窗口边界原文",false);
        // 创建时刻恰好让这次写入在事务中途满 24 小时。
        jdbc.update("update journal set created_at=? where creator_id=?",
                LocalDateTime.of(2026,10,15,16,0,0),owner.id());
        long firstId=jdbc.queryForObject("select id from journal where creator_id=?",Long.class,owner.id());
        code(409,()->new TransactionTemplate(manager).execute(status -> crossingWriter.rewrite(owner,firstId,
                "超过窗口不能保存")));
        assertEquals("窗口边界原文",jdbc.queryForObject("select content from journal where creator_id=?",String.class,owner.id()));
        PermissionEvaluator.UserFact boundaryOwner=user(Role.EMPLOYEE);
        LocalDate beforeMidnight=LocalDate.of(2026,10,14);
        seed(boundaryOwner,beforeMidnight,"越界前原文",false);
        jdbc.update("update journal set created_at=? where creator_id=?",
                LocalDateTime.of(2026,10,15,16,0,0),boundaryOwner.id());
        calls.set(0);
        Clock crossingAfterRewrite=new Clock() {
            public ZoneId getZone() { return ZoneOffset.ofHours(8); }
            public Clock withZone(ZoneId zone) { return this; }
            public Instant instant() { return Instant.parse(calls.getAndIncrement()<2
                    ? "2026-10-16T15:59:59Z" : "2026-10-16T16:00:00Z"); }
        };
        JournalWriter rewritingWriter=new JournalWriter(journals,users,access,new BusinessDate(crossingAfterRewrite,"+08:00"));
        long boundaryId=jdbc.queryForObject("select id from journal where creator_id=?",Long.class,boundaryOwner.id());
        code(409,()->new TransactionTemplate(manager).execute(status ->
                rewritingWriter.rewrite(boundaryOwner,boundaryId,"不得越界修改")));
        assertEquals(false,jdbc.queryForObject("select disabled from journal where creator_id=?",Boolean.class,boundaryOwner.id()));
        assertEquals("越界前原文",jdbc.queryForObject("select content from journal where creator_id=?",String.class,boundaryOwner.id()));
    }
}
