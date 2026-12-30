package com.catchapp.server.auth;

import com.catchapp.server.entity.*;
import com.catchapp.server.repository.*;
import com.catchapp.server.service.*;
import com.catchapp.server.dto.RegisterContacts;
import com.catchapp.server.phone.PhoneTokens;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.ActiveProfiles;
import java.util.List;
import static org.junit.jupiter.api.Assertions.*;

@ActiveProfiles("mock")
@SpringBootTest(properties={"spring.datasource.url=jdbc:h2:mem:pair;MODE=MySQL","spring.datasource.username=sa","spring.datasource.password="})
class MatchTests {
    @Autowired UserRepository users;
    @Autowired RegistrationRepository rows;
    @Autowired PhoneTokens tokens;
    @Autowired RegistrationService registrations;
    @Autowired MatchService matches;
    @Autowired org.springframework.jdbc.core.JdbcTemplate db;

    User account(String phone) {
        User u = new User("test",phone);
        u.acceptTerms("mock-v1");
        return users.save(u);
    }
    RegisterContacts request(String id,User target) {
        return new RegisterContacts(id,List.of(new RegisterContacts.ContactRequest("a","친구",target.getPhoneNumber())));
    }
    @Test void lifecycle() throws Exception {
        User a=account("01000000001"), b=account("01000000002"), c=account("01000000003");
        registrations.register(a.getId(),request("1",b));
        assertTrue(matches.cards(a.getId()).isEmpty());
        rows.save(new Registration(b,tokens.forPhone(b.getPhoneNumber()),tokens.forPhone(a.getPhoneNumber()),"친구","010-****-0001"));
        matches.backfill();
        matches.backfill();
        assertEquals(1,matches.cards(a.getId()).size());
        assertEquals(matches.cards(a.getId()),matches.cards(b.getId()));
        assertEquals("HIDDEN",matches.cards(a.getId()).getFirst().state());
        assertTrue(matches.cards(c.getId()).isEmpty());
        assertEquals(2,db.queryForObject("select count(*) from notifications where kind='MATCH_CREATED'",Integer.class));
        for (User member : List.of(a,b)) {
            var item = registrations.list(member.getId(),20,null).items().getFirst();
            assertFalse(item.canCancel());
            assertThrows(RegistrationService.CancellationDenied.class,
                    () -> registrations.cancel(member.getId(),item.registrationId(),"2"));
        }
        registrations.register(a.getId(),request("3",b));
        assertEquals("HIDDEN",matches.cards(b.getId()).getFirst().state());
        try(var pool=java.util.concurrent.Executors.newFixedThreadPool(2)){
            var ac=pool.submit(()->registrations.register(a.getId(),request("4",c)));
            var ca=pool.submit(()->registrations.register(c.getId(),request("5",a)));
            ac.get(); ca.get();
        }
        long caResultId = registrations.register(c.getId(),request("5",a)).results().getFirst().registrationId();
        assertEquals(1,matches.cards(c.getId()).size());
        var hidden = matches.cards(c.getId()).getFirst();
        assertNull(hidden.partnerContactLabel());
        assertNull(hidden.matchedAt());
        assertThrows(RegistrationService.RegistrationNotFound.class,
                () -> matches.reveal(b.getId(), hidden.matchId(), "other"));
        assertThrows(RegistrationService.RequestConflict.class,
                () -> matches.reveal(c.getId(), hidden.matchId(), "5"));
        var opened = matches.reveal(c.getId(),hidden.matchId(),"open");
        assertEquals("REVEALED",opened.state());
        assertEquals("친구",opened.partnerContactLabel());
        assertNotNull(opened.matchedAt());
        assertFalse(opened.canChat());
        assertNull(opened.roomId());
        assertEquals(0, db.queryForObject("select count(*) from chat_rooms", Integer.class));
        assertEquals(opened,matches.reveal(c.getId(),hidden.matchId(),"open"));
        assertTrue(registrations.list(c.getId(),20,null).items().isEmpty());
        assertEquals(2,registrations.list(a.getId(),20,null).items().size());
        assertEquals(hidden,matches.cards(a.getId()).stream()
                .filter(card -> card.matchId().equals(hidden.matchId())).findFirst().orElseThrow());
        assertThrows(RegistrationService.CancellationDenied.class,
                () -> registrations.cancel(c.getId(),caResultId,"cancel-open"));
        var second = matches.reveal(a.getId(),hidden.matchId(),"second");
        assertTrue(second.canChat());
        assertNotNull(second.roomId());
        assertEquals(second.roomId(), matches.cards(c.getId()).getFirst().roomId());
        assertEquals(second, matches.reveal(a.getId(),hidden.matchId(),"second"));
        assertTrue(matches.cards(b.getId()).stream().allMatch(card -> card.roomId() == null));
        matches.backfill();
        assertEquals(1, db.queryForObject("select count(*) from chat_rooms", Integer.class));
        var ab = matches.cards(b.getId()).getFirst();
        try (var pool = java.util.concurrent.Executors.newFixedThreadPool(2)) {
            var one = pool.submit(() -> matches.reveal(a.getId(),ab.matchId(),"left"));
            var two = pool.submit(() -> matches.reveal(b.getId(),ab.matchId(),"right"));
            assertNotEquals(one.get().canChat(), two.get().canChat());
        }
        assertEquals(2, db.queryForObject("select count(*) from chat_rooms", Integer.class));
        assertNotEquals(second.roomId(), matches.cards(b.getId()).getFirst().roomId());
        db.update("update signal_matches set restricted_at=current_timestamp where id=?", ab.matchId());
        matches.backfill();
        assertNull(matches.cards(b.getId()).getFirst().roomId());
        assertFalse(matches.cards(b.getId()).getFirst().canChat());
        assertEquals(4,db.queryForObject("select count(*) from notifications where kind='MATCH_CREATED'",Integer.class));
    }
}
