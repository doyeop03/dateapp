package com.catchapp.server.service;

import com.catchapp.server.controller.ChatEvents.Change;
import com.catchapp.server.entity.*;
import com.catchapp.server.phone.*;
import jakarta.persistence.EntityManager;
import java.time.Instant;
import java.util.*;
import java.util.function.Supplier;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.context.annotation.Profile;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;
import tools.jackson.databind.ObjectMapper;
import static org.springframework.http.HttpStatus.*;

@Service
@Profile("mock & !prod")
@Transactional
public class SafetyService {
    private final EntityManager em;
    private final PhoneTokens tokens;
    private final ApplicationEventPublisher events;
    private final ObjectMapper json;

    public SafetyService(EntityManager em,PhoneTokens tokens,
                         ApplicationEventPublisher events,ObjectMapper json) {
        this.em=em; this.tokens=tokens; this.events=events; this.json=json;
    }

    public record Item(String blockId,String label,Instant createdAt) {}
    public record Page(List<Item> items,String nextCursor) {}

    @Transactional(readOnly=true)
    public Page list(long viewer,Long cursor,int limit) {
        if(limit<1 || limit>50 || (cursor!=null && cursor<=0)) throw new ResponseStatusException(BAD_REQUEST);
        var rows=em.createQuery("select b from ContactBlock b where b.ownerId=:v and b.id<:id order by b.id desc",ContactBlock.class)
                .setParameter("v",viewer).setParameter("id",cursor==null?Long.MAX_VALUE:cursor)
                .setMaxResults(limit+1).getResultList();
        var items=rows.stream().limit(limit).map(b -> new Item(b.id().toString(),b.label(),b.createdAt())).toList();
        return new Page(items,rows.size()>limit?items.getLast().blockId():null);
    }

    private String once(long viewer,String request,String input,Supplier<String> action) {
        var account = em.find(User.class, viewer, jakarta.persistence.LockModeType.PESSIMISTIC_WRITE);
        if(account == null || !account.hasConsent("mock-v1"))
            throw new ResponseStatusException(FORBIDDEN);
        String key=tokens.sign("request:"+viewer+":"+request);
        String signature=tokens.sign("safety:"+input);
        var previous=em.find(RegistrationReceipt.class,key);
        if(previous!=null) {
            if(!previous.matches(signature)) throw new ResponseStatusException(CONFLICT);
            return json.readValue(previous.response(),String.class);
        }
        var result=action.get();
        em.persist(new RegistrationReceipt(key,signature,json.writeValueAsString(result)));
        return result;
    }

    private SignalMatch participant(long viewer,String id) {
        return em.createQuery("select m from SignalMatch m where m.id=:id and (m.lowId=:v or m.highId=:v)",SignalMatch.class)
                .setParameter("v",viewer).setParameter("id",id).getResultList().stream().findFirst()
                .orElseThrow(()->new ResponseStatusException(NOT_FOUND));
    }

    public void leave(long viewer, String roomId, String request) {
        once(viewer,request,"leave:"+roomId,()->{
            var match = em.createQuery("""
                    select m from ChatRoom r join r.match m where r.id=:room
                    and (m.lowId=:viewer or m.highId=:viewer)
                    """, SignalMatch.class)
                    .setParameter("room",roomId).setParameter("viewer",viewer)
                    .setLockMode(jakarta.persistence.LockModeType.PESSIMISTIC_WRITE)
                    .getResultList().stream().findFirst()
                    .orElseThrow(() -> new ResponseStatusException(NOT_FOUND));
            if (!match.restricted()) restrict(match,viewer);
            return "ok";
        });
    }

    private void restrict(SignalMatch match, long viewer) {
        match.restrict();
        events.publishEvent(new Change(viewer,"access"));
        events.publishEvent(new Change(match.partnerOf(viewer),"access"));
    }

    public String blockNumber(long viewer,String phone,String request) {
        String number=PhoneNumberNormalizer.normalize(phone);
        if(number==null || !number.matches("010[0-9]{8}")) throw new ResponseStatusException(BAD_REQUEST);
        return once(viewer,request,"phone:"+number,()->{
            if(em.find(User.class,viewer).getPhoneNumber().equals(number)) throw new ResponseStatusException(BAD_REQUEST);
            return block(viewer,number,"010-****-"+number.substring(7));
        });
    }

    public String blockMatch(long viewer,String id,String request) {
        return once(viewer,request,"match:"+id,()->{
            var match=participant(viewer,id);
            String number=em.find(User.class,match.partnerOf(viewer)).getPhoneNumber();
            var label=em.createQuery("select r.contactLabel from Registration r where r.owner.id=:v and r.revealedMatchId=:id",String.class)
                    .setParameter("v",viewer).setParameter("id",id).getResultList().stream().findFirst().orElse("비공개 매칭");
            return block(viewer,number,label);
        });
    }

    private String block(long viewer,String phone,String label) {
        String token=tokens.forPhone(phone);
        var rows=em.createQuery("select b from ContactBlock b where b.ownerId=:v and b.targetToken=:t",ContactBlock.class)
                .setParameter("v",viewer).setParameter("t",token).getResultList();
        if(!rows.isEmpty()) return rows.getFirst().id().toString();
        var entry=new ContactBlock(viewer,token,label);
        em.persist(entry);
        var pairs=em.createQuery("""
                select m from SignalMatch m, User u where u.phoneNumber=:p and
                  ((m.lowId=:v and m.highId=u.id) or (m.highId=:v and m.lowId=u.id))
                """,SignalMatch.class).setParameter("p",phone).setParameter("v",viewer).getResultList();
        for(var match:pairs) {
            restrict(match,viewer);
        }
        return entry.id().toString();
    }

    public void unblock(long viewer,long id,String request) {
        once(viewer,request,"unblock:"+id,()->{
            int deleted=em.createQuery("delete from ContactBlock b where b.ownerId=:v and b.id=:id")
                    .setParameter("v",viewer).setParameter("id",id).executeUpdate();
            if(deleted==0) throw new ResponseStatusException(NOT_FOUND);
            // 이미 제한된 매칭과 채팅방은 복구하지 않는다.
            return "ok";
        });
    }

    public String report(long viewer,String id,String request,String reason,String details,List<Long> messageIds) {
        if(!Set.of("SPAM","HARASSMENT","IMPERSONATION","OTHER").contains(reason))
            throw new ResponseStatusException(BAD_REQUEST);
        var evidence=messageIds==null?List.<Long>of():messageIds.stream().distinct().sorted().toList();
        String data=json.writeValueAsString(Arrays.asList(id,reason,details,evidence));
        return once(viewer,request,"report:"+data,()->{
            var match=participant(viewer,id);
            if(!evidence.isEmpty()) {
                long count=em.createQuery("""
                    select count(m) from ChatMessage m where m.room.match.id=:id
                      and m.senderId=:partner and m.id in :ids
                    """,Long.class).setParameter("id",id).setParameter("partner",match.partnerOf(viewer))
                        .setParameter("ids",evidence).getSingleResult();
                if(count!=evidence.size()) throw new ResponseStatusException(BAD_REQUEST);
            }
            var report=new MatchReport(viewer,match.partnerOf(viewer),id,reason,details,json.writeValueAsString(evidence));
            em.persist(report);
            return report.id();
        });
    }
}
