package com.catchapp.server.entity;

import jakarta.persistence.*;
import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "chat_rooms")
public class ChatRoom {
    @Id
    private String id;

    @OneToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "match_id", nullable = false, unique = true, updatable = false)
    private SignalMatch match;

    @Column(nullable = false, updatable = false)
    private Instant createdAt;

    protected ChatRoom() {}

    public ChatRoom(SignalMatch match) {
        this.id = UUID.randomUUID().toString();
        this.match = match;
        this.createdAt = Instant.now();
    }

    public long partnerOf(long viewer) { return match.partnerOf(viewer); }
    public String matchId() { return match.id(); }
    public String id() { return id; }
}
