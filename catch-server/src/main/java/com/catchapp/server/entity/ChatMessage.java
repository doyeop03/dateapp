package com.catchapp.server.entity;

import jakarta.persistence.*;
import java.time.Instant;

@Entity
@Table(name="messages", indexes=@Index(columnList="room_id,id"),
       uniqueConstraints=@UniqueConstraint(columnNames={"room_id","sender_id","client_message_id"}))
public class ChatMessage {
    @Id @GeneratedValue(strategy=GenerationType.IDENTITY)
    private Long id;
    @ManyToOne(fetch=FetchType.LAZY, optional=false)
    @JoinColumn(name="room_id", nullable=false)
    private ChatRoom room;
    @Column(name="sender_id", nullable=false)
    private long senderId;
    @Column(name="client_message_id", nullable=false, length=100)
    private String clientMessageId;
    @Column(nullable=false, length=2000)
    private String content;
    @Column(nullable=false)
    private Instant createdAt;
    private Instant readAt;

    protected ChatMessage() {}

    public ChatMessage(ChatRoom room, long senderId, String key, String content) {
        this.room = room;
        this.senderId = senderId;
        this.clientMessageId = key;
        this.content = content;
        this.createdAt = Instant.now().truncatedTo(java.time.temporal.ChronoUnit.MICROS);
    }

    public boolean isRead() { return readAt != null; }
    public Long id() { return id; }
    public long senderId() { return senderId; }
    public String content() { return content; }
    public Instant createdAt() { return createdAt; }
}
