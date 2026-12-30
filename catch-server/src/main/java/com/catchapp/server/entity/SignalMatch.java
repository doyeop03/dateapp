package com.catchapp.server.entity;

import jakarta.persistence.*;
import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name="signal_matches", uniqueConstraints=@UniqueConstraint(columnNames={"low_id","high_id"}))
public class SignalMatch {
    @Id private String id;
    @Column(name="low_id", nullable=false) private Long lowId;
    @Column(name="high_id", nullable=false) private Long highId;
    private Instant matchedAt;
    private Instant restrictedAt;

    protected SignalMatch() {}

    public SignalMatch(long low, long high) {
        if (low >= high) throw new IllegalArgumentException();
        id = UUID.randomUUID().toString();
        lowId = low;
        highId = high;
        matchedAt = Instant.now();
    }

    public Instant matchedAt() { return matchedAt; }
    public boolean restricted() { return restrictedAt != null; }
    public Long partnerOf(long viewer) {
        if (viewer == lowId) return highId;
        if (viewer == highId) return lowId;
        throw new IllegalArgumentException();
    }

    public String id() { return id; }
    public String state() { return restrictedAt == null ? "HIDDEN" : "RESTRICTED"; }
    public void restrict() {
        if (restrictedAt == null) restrictedAt = Instant.now();
    }
}
