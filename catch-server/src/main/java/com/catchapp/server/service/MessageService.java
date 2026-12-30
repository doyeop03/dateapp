package com.catchapp.server.service;

import com.catchapp.server.entity.*;
import com.catchapp.server.controller.ChatEvents.Change;
import org.springframework.context.ApplicationEventPublisher;
import jakarta.persistence.*;
import java.time.Instant;
import java.util.List;
import org.springframework.context.annotation.Profile;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;
import static org.springframework.http.HttpStatus.*;

@Service
@Profile("mock & !prod")
public class MessageService {
    private final EntityManager em;
    private final ApplicationEventPublisher events;
    private final NoticeService notices;
    public MessageService(EntityManager em, ApplicationEventPublisher events, NoticeService notices) {
        this.notices=notices;
        this.em = em;
        this.events = events;
    }

    public record Item(long messageId, String roomId, boolean isMine, String content, Instant createdAt, boolean readByOther) {}
    public record Page(List<Item> items, Long nextCursor) {}

    private Item item(ChatMessage m, String roomId, long viewer) {
        return new Item(m.id(), roomId, m.senderId()==viewer, m.content(), m.createdAt(), m.senderId()==viewer && m.isRead());
    }

    private ChatRoom authorize(String id, long viewer, boolean sending) {
        var query = em.createQuery("""
            select r from ChatRoom r join r.match m
            where r.id=:room and m.restrictedAt is null
              and (m.lowId=:viewer or m.highId=:viewer)
            """, ChatRoom.class).setParameter("room",id).setParameter("viewer",viewer);
        // 같은 방의 동시 전송을 순서대로 처리한다.
        if (sending) query.setLockMode(LockModeType.PESSIMISTIC_WRITE);
        return query.getResultList().stream().findFirst()
                .orElseThrow(() -> new ResponseStatusException(NOT_FOUND));
    }

    @Transactional
    public Item send(String roomId, long viewer, String key, String content) {
        var room = authorize(roomId,viewer,true);
        var prior = em.createQuery("""
            select m from ChatMessage m where m.room=:room and m.senderId=:sender and m.clientMessageId=:key
            """,ChatMessage.class).setParameter("room",room).setParameter("sender",viewer)
                .setParameter("key",key).getResultList();
        if (!prior.isEmpty()) {
            var message = prior.getFirst();
            if (!message.content().equals(content)) throw new ResponseStatusException(CONFLICT);
            return item(message,roomId,viewer);
        }
        var message = new ChatMessage(room,viewer,key,content);
        em.persist(message);
        notices.message(room.partnerOf(viewer),room,message);
        events.publishEvent(new Change(room.partnerOf(viewer),"message:"+roomId));
        events.publishEvent(new Change(viewer,"sent:"+roomId));
        return item(message,roomId,viewer);
    }

    @Transactional(readOnly=true)
    public java.util.Map<String,Long> unread(long viewer) {
        var counts = new java.util.HashMap<String,Long>();
        var rows = em.createQuery("""
            select r.id, count(msg) from ChatMessage msg join msg.room r join r.match m
            where (m.lowId=:viewer or m.highId=:viewer) and m.restrictedAt is null
              and msg.senderId<>:viewer and msg.readAt is null group by r.id
            """,Object[].class).setParameter("viewer",viewer).getResultList();
        for (var row : rows) counts.put((String)row[0],(Long)row[1]);
        return counts;
    }

    public record Summary(String roomId, String matchId, String partnerContactLabel,
                          String lastMessage, Instant lastMessageAt, long unreadCount) {}

    @Transactional(readOnly=true)
    public List<Summary> rooms(long viewer) {
        var counts = unread(viewer);
        var rows = em.createQuery("""
            select r.id, m.id, reg.contactLabel, msg.content, msg.createdAt
            from ChatRoom r join r.match m
            join Registration reg on reg.revealedMatchId=m.id and reg.owner.id=:viewer
            left join ChatMessage msg on msg.room=r
            where (m.lowId=:viewer or m.highId=:viewer) and m.restrictedAt is null
              and (msg.id is null or msg.id=(select max(lastMsg.id) from ChatMessage lastMsg where lastMsg.room=r))
            order by coalesce(msg.createdAt,r.createdAt) desc, r.id
            """, Object[].class).setParameter("viewer",viewer).getResultList();
        return rows.stream().map(row -> new Summary((String)row[0],(String)row[1],(String)row[2],
                (String)row[3],(Instant)row[4],counts.getOrDefault(row[0],0L))).toList();
    }

    @Transactional
    public void read(String roomId, long viewer, long through) {
        var room = authorize(roomId,viewer,true);
        var exists = em.createQuery("select count(m) from ChatMessage m where m.room=:room and m.id=:id",Long.class)
                .setParameter("room",room).setParameter("id",through).getSingleResult();
        if (exists==0) throw new ResponseStatusException(BAD_REQUEST);
        int updated = em.createQuery("""
            update ChatMessage m set m.readAt=:now where m.room=:room and m.senderId<>:viewer
            and m.readAt is null and m.id<=:through
            """).setParameter("now",Instant.now()).setParameter("room",room)
                .setParameter("viewer",viewer).setParameter("through",through).executeUpdate();
        if (updated > 0) {
            events.publishEvent(new Change(viewer,"read:"+roomId));
            events.publishEvent(new Change(room.partnerOf(viewer),"receipt:"+roomId));
        }
    }

    @Transactional(readOnly=true)
    public Page list(String roomId, long viewer, Long cursor, int limit) {
        if (limit < 1 || limit > 100 || (cursor != null && cursor < 1))
            throw new ResponseStatusException(BAD_REQUEST);
        var room = authorize(roomId,viewer,false);
        var rows = em.createQuery("""
            select m from ChatMessage m where m.room=:room and m.id<:cursor order by m.id desc
            """,ChatMessage.class).setParameter("room",room)
                .setParameter("cursor",cursor==null ? Long.MAX_VALUE : cursor)
                .setMaxResults(limit+1).getResultList();
        var items = rows.stream().limit(limit).map(m -> item(m,roomId,viewer)).toList();
        return new Page(items, rows.size()>limit ? items.getLast().messageId() : null);
    }
}
