package com.pandora.server.tests;

import com.pandora.server.repositories.*;
import com.pandora.server.requests.*;
import com.pandora.server.schema.*;
import com.pandora.server.services.*;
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
class JournalMysqlTest {
    @Autowired JournalWriter writer;
    @Autowired JournalReader reader;
    @Autowired UserRepository users;
    @Autowired BusinessDate dates;
    @Autowired JdbcTemplate jdbc;
    @Autowired PlatformTransactionManager manager;
    @Autowired JournalRepository journals;
    @Autowired JournalAccess access;
    private User user(Role role) {
        return new TransactionTemplate(manager).execute(status -> users.create(
                new User("日志测试", 28, role, null, "INTJ"), "journal-test".toCharArray()));
    }
    private void code(int expected, Runnable work) {
        assertEquals(expected, assertThrows(BusinessException.class, work::run).status());
    }
    private void seed(User owner, LocalDate date, String content, boolean disabled) {
        jdbc.update("insert into journal(content,creator_id,business_date,disabled) values(?,?,?,?)",
                content, owner.getId(), date, disabled);
    }
    @Test void rewritePreservesIdentityAndRejectsHistoricalAndUnauthorizedWrites() {
        User owner=user(Role.EMPLOYEE), peer=user(Role.EMPLOYEE), admin=user(Role.ADMIN);
        LocalDate today=dates.today();
        String original="  @任务 12\n第一项\n第二项  ";
        JournalView first=writer.save(owner,owner.getId(),today,original);
        assertEquals(original,reader.get(owner,first.id()).content());
        JournalView second=writer.save(owner,owner.getId(),today,"改写");
        assertEquals(first.id(),second.id()); assertEquals(first.creatorId(),second.creatorId());
        assertEquals(first.date(),second.date());
        code(403,()->writer.save(peer,owner.getId(),today,"不得保存"));
        code(403,()->reader.get(peer,first.id()));
        assertEquals("改写",reader.get(owner,first.id()).content());
        assertEquals(first.id(),writer.save(admin,owner.getId(),today,"管理员当天改写").id());
        seed(owner,today.minusDays(1),"历史",false);
        long historical=jdbc.queryForObject("select id from journal where creator_id=? and business_date=?",
                Long.class,owner.getId(),today.minusDays(1));
        code(409,()->writer.rewrite(admin,historical,"不允许"));
        code(409,()->writer.save(admin,owner.getId(),today.minusDays(2),"不允许新建过去"));
        code(409,()->writer.save(owner,owner.getId(),today.plusDays(1),"不允许未来"));
        code(404,()->writer.rewrite(owner,Long.MAX_VALUE,"不存在"));
        code(404,()->writer.save(admin,Long.MAX_VALUE,today,"用户不存在"));
        code(400,()->writer.save(owner,owner.getId(),today," \n"));
        assertEquals("历史",reader.get(admin,historical).content());
    }
    @Test void concurrentFirstSaveKeepsOneIdentity() throws Exception {
        User owner=user(Role.EMPLOYEE); LocalDate today=dates.today();
        ExecutorService pool=Executors.newFixedThreadPool(2);
        CountDownLatch start=new CountDownLatch(1);
        try {
            Future<JournalView> a=pool.submit(()->{start.await();return writer.save(owner,owner.getId(),today,"甲");});
            Future<JournalView> b=pool.submit(()->{start.await();return writer.save(owner,owner.getId(),today,"乙");});
            start.countDown();
            assertEquals(a.get(15,TimeUnit.SECONDS).id(),b.get(15,TimeUnit.SECONDS).id());
            assertEquals(1,jdbc.queryForObject("select count(*) from journal where creator_id=? and business_date=?",
                    Integer.class,owner.getId(),today));
        } finally { pool.shutdownNow(); }
    }
    @Test void queriesUseTenCalendarDaysStablePagesAndHierarchy() {
        User head=user(Role.DEPARTMENT_HEAD), employee=user(Role.EMPLOYEE), peer=user(Role.DEPARTMENT_HEAD);
        LocalDate today=dates.today();
        for(int days:new int[]{0,2,5,9,10}) seed(employee,today.minusDays(days),"日志"+days,false);
        PageResult<JournalView> first=reader.recent(head,employee.getId(),0,2);
        PageResult<JournalView> next=reader.recent(head,employee.getId(),1,2);
        assertEquals(4,first.total()); assertFalse(first.last()); assertTrue(next.last());
        assertEquals(List.of(today,today.minusDays(2)),first.items().stream().map(JournalView::date).toList());
        assertEquals(List.of(today.minusDays(5),today.minusDays(9)),next.items().stream().map(JournalView::date).toList());
        assertEquals(first,reader.recent(head,employee.getId(),0,2));
        assertTrue(reader.recent(head,employee.getId(),Integer.MAX_VALUE,100).items().isEmpty());
        code(403,()->reader.recent(peer,head.getId(),0,20));
        code(403,()->reader.recent(employee,head.getId(),0,20));
        code(400,()->reader.page(head,employee.getId(),today,today.minusDays(1),0,20));
        code(404,()->reader.recent(head,Long.MAX_VALUE,0,20));
    }
    @Test void greenWallCountsVisibleOriginalsOnceWithoutDeletedOrPersonalDetails() {
        User employee=user(Role.EMPLOYEE), peer=user(Role.EMPLOYEE);
        LocalDate today=dates.today();
        writer.save(employee,employee.getId(),today,"第一稿");
        writer.save(employee,employee.getId(),today,"第二稿");
        seed(employee,today.minusDays(1),"已删除",true);
        seed(peer,today,"不可见",false);
        assertEquals(List.of(new JournalDayCount(today,1)),reader.greenWall(employee,today.minusDays(1),today));
        assertEquals(List.of("date","count"), Arrays.stream(JournalDayCount.class.getRecordComponents())
                .map(java.lang.reflect.RecordComponent::getName).toList());
        jdbc.update("update journal set disabled=true where creator_id=?",employee.getId());
        assertTrue(reader.greenWall(employee,today.minusDays(1),today).isEmpty());
    }
    @Test void businessDateIsUtcPlusEightAndRejectsOtherConfiguration() {
        Clock utc=Clock.fixed(Instant.parse("2026-10-16T16:00:00Z"),ZoneOffset.UTC);
        assertEquals(LocalDate.of(2026,10,17),new BusinessDate(utc,"+08:00").today());
        assertThrows(IllegalArgumentException.class,()->new BusinessDate(utc,"+00:00"));
    }
    @Test void crossingMidnightDuringWriteRollsBackOriginal() {
        User owner=user(Role.EMPLOYEE);
        java.util.concurrent.atomic.AtomicInteger calls=new java.util.concurrent.atomic.AtomicInteger();
        Clock crossing=new Clock() {
            public ZoneId getZone() { return ZoneOffset.ofHours(8); }
            public Clock withZone(ZoneId zone) { return this; }
            public Instant instant() { return Instant.parse(calls.getAndIncrement()==0
                    ? "2026-10-16T15:59:59Z" : "2026-10-16T16:00:00Z"); }
        };
        JournalWriter crossingWriter=new JournalWriter(journals,users,access,new BusinessDate(crossing,"+08:00"));
        code(409,()->new TransactionTemplate(manager).execute(status -> crossingWriter.save(owner,owner.getId(),
                LocalDate.of(2026,10,16),"跨日不能保存")));
        assertEquals(0,jdbc.queryForObject("select count(*) from journal where creator_id=?",Integer.class,owner.getId()));
    }
}
