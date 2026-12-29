package com.catchapp.server.entity;

import jakarta.persistence.*;
import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name="match_reports")
public class MatchReport {
    @Id private String id;
    private long reporterId;
    private long targetId;
    private String matchId;
    private String reasonCode;
    @Column(length=1000) private String details;
    @Column(length=500) private String messageIds;
    private Instant createdAt;

    protected MatchReport() {}
    public MatchReport(long reporter,long target,String match,String reason,String details,String evidence) {
        id=UUID.randomUUID().toString();
        reporterId=reporter;
        targetId=target;
        matchId=match;
        reasonCode=reason;
        this.details=details;
        messageIds=evidence;
        createdAt=Instant.now();
    }
    public String id(){return id;}
}
