package com.catchapp.server.service;

import com.catchapp.server.entity.*;
import com.catchapp.server.controller.ChatEvents.Change;
import jakarta.persistence.EntityManager;
import java.time.Instant;
import java.util.List;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.context.annotation.Profile;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;
import static org.springframework.http.HttpStatus.BAD_REQUEST;
import static com.catchapp.server.entity.AppNotice.Kind.*;

@Service
@Profile("mock & !prod")
public class NoticeService {
    private final EntityManager em;
    private final ApplicationEventPublisher events;
    public NoticeService(EntityManager em, ApplicationEventPublisher events) {
        this.em=em;
        this.events=events;
    }

    void importMatches() {
        var legacy=em.createQuery("""
            select old from MatchNotice old where not exists (
                select n.id from AppNotice n where n.recipientId=old.recipientId
                and n.matchId=old.matchId and n.kind=:kind)
            order by old.createdAt
            """,MatchNotice.class).setParameter("kind",MATCH_CREATED).getResultList();
        for(var old:legacy) em.persist(old.toNotice());
    }

    void matched(long viewer, SignalMatch match) {
        em.persist(new AppNotice(viewer,MATCH_CREATED,match.id(),null,match.id(),match.matchedAt(),null));
        events.publishEvent(new Change(viewer,"match"));
    }

    void ready(long viewer, ChatRoom room) {
        em.persist(new AppNotice(viewer,CHAT_READY,room.matchId(),room.id(),room.id(),Instant.now(),null));
        events.publishEvent(new Change(viewer,"room"));
    }

    void message(long viewer, ChatRoom room, ChatMessage message) {
        em.persist(new AppNotice(viewer,NEW_MESSAGE,room.matchId(),room.id(),message.id().toString(),message.createdAt(),null));
    }

    public record Item(String notificationId,AppNotice.Kind type,String title,String body,
                       String matchId,String roomId,Instant createdAt,boolean isRead) {}
    public record Page(List<Item> items,String nextCursor,long unreadCount) {}

    private static final String VISIBLE = """
        n.recipientId=:viewer and exists (select m.id from SignalMatch m
          where m.id=n.matchId and m.restrictedAt is null and (m.lowId=:viewer or m.highId=:viewer))
        """;

    @Transactional(readOnly=true)
    public Page list(long viewer,int limit,Long cursor,boolean unreadOnly) {
        if(limit<1 || limit>50 || cursor!=null && cursor<=0) throw new ResponseStatusException(BAD_REQUEST);
        var count=em.createQuery("select count(n) from AppNotice n where "+VISIBLE+" and n.readAt is null",Long.class)
                .setParameter("viewer",viewer).getSingleResult();
        var query=em.createQuery("select n from AppNotice n where "+VISIBLE
                +(unreadOnly?" and n.readAt is null":"")
                +" and n.id<:cursor order by n.id desc",AppNotice.class);
        var rows=query.setParameter("viewer",viewer).setParameter("cursor",cursor==null?Long.MAX_VALUE:cursor)
                .setMaxResults(limit+1).getResultList();
        var items=rows.stream().limit(limit).map(n->new Item(Long.toString(n.id()),n.kind(),
                n.kind().title,n.kind().body,n.matchId(),n.roomId(),n.createdAt(),n.isRead())).toList();
        return new Page(items,rows.size()>limit?items.getLast().notificationId():null,count);
    }

    @Transactional
    public int read(long viewer,List<Long> ids) {
        int updated=em.createQuery("update AppNotice n set n.readAt=:now where "+VISIBLE
                +" and n.id in :ids and n.readAt is null")
                .setParameter("viewer",viewer).setParameter("ids",ids).setParameter("now",Instant.now()).executeUpdate();
        if(updated>0) events.publishEvent(new Change(viewer,"notices"));
        return updated;
    }
}
