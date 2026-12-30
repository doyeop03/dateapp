package com.catchapp.server.entity;

import jakarta.persistence.*;
import java.time.Instant;

@Entity
@Table(name="notifications", indexes=@Index(columnList="recipient_id,created_at,id"),
       uniqueConstraints=@UniqueConstraint(columnNames={"recipient_id","event_key"}))
public class AppNotice {
    public enum Kind {
        MATCH_CREATED("새로운 시그널","새로운 시그널이 도착했어요."),
        CHAT_READY("채팅방 생성","이제 대화를 시작할 수 있어요."),
        NEW_MESSAGE("새 메시지","새로운 메시지가 도착했어요.");
        public final String title, body;
        Kind(String title,String body) { this.title=title; this.body=body; }
    }

    @Id @GeneratedValue(strategy=GenerationType.IDENTITY) private Long id;
    @Column(name="recipient_id",nullable=false) private long recipientId;
    @Column(name="event_key",nullable=false,length=100) private String eventKey;
    @Enumerated(EnumType.STRING) @Column(nullable=false) private Kind kind;
    @Column(nullable=false) private String matchId;
    private String roomId;
    @Column(name="created_at",nullable=false) private Instant createdAt;
    private Instant readAt;

    protected AppNotice() {}
    public AppNotice(long viewer,Kind kind,String matchId,String roomId,String source,Instant createdAt,Instant readAt) {
        this.recipientId=viewer;
        this.kind=kind;
        this.matchId=matchId;
        this.roomId=roomId;
        this.eventKey=kind.name()+":"+source;
        this.createdAt=createdAt;
        this.readAt=readAt;
    }
    public long id(){return id;}
    public Kind kind(){return kind;}
    public String matchId(){return matchId;}
    public String roomId(){return roomId;}
    public Instant createdAt(){return createdAt;}
    public boolean isRead(){return readAt!=null;}
}
