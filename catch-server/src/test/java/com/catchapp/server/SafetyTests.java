package com.catchapp.server;

import com.catchapp.server.repository.UserRepository;
import com.catchapp.server.service.*;
import java.util.List;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.web.server.ResponseStatusException;
import static org.junit.jupiter.api.Assertions.*;

@SpringBootTest(properties={"spring.datasource.url=jdbc:h2:mem:safety;MODE=MySQL",
        "spring.datasource.username=sa","spring.datasource.password="})
@ActiveProfiles("mock")
class SafetyTests {
    @Autowired SafetyService safety;
    @Autowired MatchService matches;
    @Autowired MessageService messages;
    @Autowired RegistrationService registrations;
    @Autowired UserRepository users;
    @Autowired NoticeService notices;

    @Test void blockAndReport() {
        var a=ChatDemo.account(users,"상우","01000000002");
        var b=ChatDemo.account(users,"시은","01000000003");
        long x=a.getId(), y=b.getId();
        safety.blockNumber(x,"010-0000-0001","before");
        var c=ChatDemo.account(users,"C","01000000001");
        registrations.register(x,ChatDemo.request("C",c));
        registrations.register(c.getId(),ChatDemo.request("A",a));
        assertTrue(matches.cards(x).isEmpty());
        assertThrows(ResponseStatusException.class,()->safety.blockNumber(x,a.getPhoneNumber(),"self"));
        registrations.register(x,new com.catchapp.server.dto.RegisterContacts("second",ChatDemo.request("시은",b).contacts()));
        registrations.register(y,ChatDemo.request("상우",a));
        var id=matches.cards(x).getFirst().matchId();
        matches.reveal(x,id,"open");
        var room=matches.reveal(y,id,"open").roomId();
        var msg=messages.send(room,y,"a","test");
        assertThrows(ResponseStatusException.class,()->safety.blockMatch(c.getId(),id,"a"));
        assertThrows(ResponseStatusException.class,()->safety.report(c.getId(),id,"b","OTHER",null,null));
        assertThrows(ResponseStatusException.class,()->safety.report(y,id,"own","SPAM",null,List.of(msg.messageId())));
        String report=safety.report(x,id,"r","SPAM",null,List.of(msg.messageId()));
        assertEquals(report,safety.report(x,id,"r","SPAM",null,List.of(msg.messageId())));
        assertThrows(ResponseStatusException.class,()->safety.report(x,id,"r","OTHER",null,null));
        messages.send(room,x,"b","ok");
        String block=safety.blockMatch(x,id,"block");
        assertEquals(block,safety.blockMatch(x,id,"block"));
        assertTrue(safety.list(y,null,20).items().isEmpty());
        assertEquals(2,safety.list(x,null,20).items().size());
        assertThrows(ResponseStatusException.class,()->messages.list(room,x,null,20));
        assertThrows(ResponseStatusException.class,()->messages.send(room,y,"c","no"));
        assertTrue(notices.list(y,20,null,false).items().isEmpty());
        assertThrows(ResponseStatusException.class,()->safety.unblock(y,Long.parseLong(block),"u"));
        safety.unblock(x,Long.parseLong(block),"u");
        safety.unblock(x,Long.parseLong(block),"u");
        matches.backfill();
        assertEquals("RESTRICTED",matches.cards(x).getFirst().state());
        assertThrows(ResponseStatusException.class,()->messages.send(room,x,"d","no"));
        assertNotNull(safety.report(y,id,"after","OTHER","test",null));
    }
}
