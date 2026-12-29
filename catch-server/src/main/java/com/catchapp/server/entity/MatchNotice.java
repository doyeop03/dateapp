package com.catchapp.server.entity;

import jakarta.persistence.*;
import java.util.UUID;

@Entity
@Table(name="match_notices", uniqueConstraints=@UniqueConstraint(columnNames={"match_id","recipient_id"}))
public class MatchNotice {
    @Id private String id;
    @Column(name="match_id", nullable=false) private String matchId;
    @Column(name="recipient_id", nullable=false) private Long recipientId;
    private java.time.Instant createdAt;
    private java.time.Instant readAt;

    public AppNotice toNotice() {
        return new AppNotice(recipientId,AppNotice.Kind.MATCH_CREATED,matchId,null,matchId,createdAt,readAt);
    }

    protected MatchNotice() {}
    public MatchNotice(String matchId, long recipientId) {
        id = UUID.randomUUID().toString();
        this.matchId = matchId;
        this.recipientId = recipientId;
        createdAt = java.time.Instant.now();
    }
}
