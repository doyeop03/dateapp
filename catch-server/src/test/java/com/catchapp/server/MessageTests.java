package com.catchapp.server;

import com.catchapp.server.service.*;
import com.catchapp.server.repository.UserRepository;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.web.server.ResponseStatusException;
import static org.junit.jupiter.api.Assertions.*;

@SpringBootTest(properties={"spring.datasource.url=jdbc:h2:mem:messages;MODE=MySQL",
        "spring.datasource.username=sa","spring.datasource.password="})
@ActiveProfiles("mock")
class MessageTests {
    @Autowired NoticeService notices;
    @Autowired UserRepository users;
    @Autowired MatchService matches;
    @Autowired RegistrationService registrations;
    @Autowired MessageService messages;
    @Autowired com.catchapp.server.service.SafetyService safety;

    @Test void exchange() throws Exception {
        var a=ChatDemo.account(users,"상우","01000000042");
        var b=ChatDemo.account(users,"시은","01000000043");
        var c=ChatDemo.account(users,"다른 회원","01000000001");
        try (var pool = java.util.concurrent.Executors.newFixedThreadPool(2)) {
            var first = pool.submit(() -> registrations.register(a.getId(),ChatDemo.request("시은이",b)));
            var second = pool.submit(() -> registrations.register(b.getId(),ChatDemo.request("상우",a)));
            first.get();
            second.get();
        }
        assertEquals(1, matches.cards(a.getId()).size());
        var id=matches.cards(a.getId()).getFirst().matchId();
        matches.reveal(a.getId(),id,"open");
        String room=matches.reveal(b.getId(),id,"open").roomId();
        assertNull(messages.rooms(a.getId()).getFirst().lastMessage());
        assertTrue(messages.rooms(c.getId()).isEmpty());
        try(var pool=java.util.concurrent.Executors.newFixedThreadPool(2)) {
            var x=pool.submit(()->messages.send(room,a.getId(),"key","안녕"));
            var y=pool.submit(()->messages.send(room,a.getId(),"key","안녕"));
            assertEquals(x.get(),y.get());
        }
        assertEquals(409,assertThrows(ResponseStatusException.class,
                ()->messages.send(room,a.getId(),"key","다른 내용")).getStatusCode().value());
        messages.send(room,b.getId(),"key","반가워");
        var alerts=notices.list(b.getId(),2,null,false);
        assertEquals(3,alerts.unreadCount());
        assertEquals("NEW_MESSAGE",alerts.items().getFirst().type().name());
        assertEquals(room,alerts.items().getFirst().roomId());
        assertEquals("CHAT_READY",alerts.items().getLast().type().name());
        assertEquals("MATCH_CREATED",notices.list(b.getId(),2,Long.valueOf(alerts.nextCursor()),true)
                .items().getFirst().type().name());
        var ids=java.util.List.of(Long.valueOf(alerts.items().getFirst().notificationId()));
        assertEquals(0,notices.read(c.getId(),ids));
        assertEquals(1,notices.read(b.getId(),ids));
        assertEquals(0,notices.read(b.getId(),ids));
        assertEquals(2,notices.list(b.getId(),20,null,true).items().size());
        assertTrue(notices.list(c.getId(),20,null,false).items().isEmpty());
        var latest=messages.list(room,b.getId(),null,1);
        assertTrue(latest.items().getFirst().isMine());
        var old=messages.list(room,b.getId(),latest.nextCursor(),1);
        assertFalse(old.items().getFirst().isMine());
        assertEquals("안녕",old.items().getFirst().content());
        assertNull(old.nextCursor());
        assertEquals(1L,messages.unread(b.getId()).get(room));
        assertTrue(messages.unread(c.getId()).isEmpty());
        assertThrows(ResponseStatusException.class,()->messages.read(room,c.getId(),old.items().getFirst().messageId()));
        messages.send(room,a.getId(),"next","새 메시지");
        messages.read(room,b.getId(),old.items().getFirst().messageId());
        assertEquals(1L,messages.unread(b.getId()).get(room));
        messages.read(room,b.getId(),messages.list(room,b.getId(),null,1).items().getFirst().messageId());
        assertTrue(messages.unread(b.getId()).isEmpty());
        assertEquals(1L,messages.unread(a.getId()).get(room));
        assertThrows(ResponseStatusException.class,()->messages.list(room,c.getId(),null,50));
        assertThrows(ResponseStatusException.class,()->messages.send(room,c.getId(),"x","x"));
        var summary=messages.rooms(b.getId()).getFirst();
        assertEquals("새 메시지",summary.lastMessage());
        assertNotNull(summary.lastMessageAt());
        assertEquals("상우",summary.partnerContactLabel());
        assertTrue(messages.list(room,a.getId(),null,1).items().getFirst().readByOther());
        assertThrows(ResponseStatusException.class,()->safety.leave(c.getId(),room,"leave"));
        safety.leave(a.getId(),room,"leave");
        safety.leave(a.getId(),room,"leave");
        matches.backfill();
        assertTrue(messages.rooms(b.getId()).isEmpty());
        assertTrue(safety.list(a.getId(),null,20).items().isEmpty());
        assertTrue(notices.list(a.getId(),20,null,false).items().isEmpty());
        assertTrue(messages.unread(a.getId()).isEmpty());
        assertThrows(ResponseStatusException.class,()->messages.list(room,a.getId(),null,50));
        assertThrows(ResponseStatusException.class,()->messages.send(room,b.getId(),"x","x"));
    }
}
