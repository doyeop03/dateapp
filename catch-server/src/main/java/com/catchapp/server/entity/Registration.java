package com.catchapp.server.entity;

import java.time.Instant;
import jakarta.persistence.*;

@Entity
@Table(name = "registrations",
        uniqueConstraints = @UniqueConstraint(name = "uk_registration_owner_target",
                columnNames = {"owner_id", "target_phone_token"}),
        indexes = @Index(name = "idx_registration_reverse",
                columnList = "target_phone_token, owner_phone_token"))
public class Registration {
    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "owner_id", nullable = false, updatable = false)
    private User owner;

    // 등록 시점의 번호 식별값. 상대방은 아직 회원이 아닐 수 있다.
    @Column(name = "owner_phone_token", nullable = false, length = 64, updatable = false)
    private String ownerPhoneToken;

    @Column(name = "target_phone_token", nullable = false, length = 64, updatable = false)
    private String targetPhoneToken;

    @Column(name = "contact_label", nullable = false, length = 50)
    private String contactLabel;

    @Column(name = "masked_phone", nullable = false, length = 24)
    private String maskedPhone;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    // 각 등록자는 자기 방향의 등록만 공개한다. 기존 등록은 NULL로 유지된다.
    @Column(name="revealed_match_id", length=36)
    private String revealedMatchId;

    public boolean canCancel(java.util.Set<String> matchedTargets) {
        return !isRevealed() && !matchedTargets.contains(targetPhoneToken);
    }

    public boolean isRevealed() { return revealedMatchId != null; }

    public void reveal(String matchId) {
        if (isRevealed() && !revealedMatchId.equals(matchId)) {
            throw new IllegalStateException("Invalid registration");
        }
        revealedMatchId = matchId;
    }

    protected Registration() {}

    public Registration(User owner, String ownerPhoneToken, String targetPhoneToken,
                        String contactLabel, String maskedPhone) {
        this.owner = owner;
        this.ownerPhoneToken = ownerPhoneToken;
        this.targetPhoneToken = targetPhoneToken;
        this.contactLabel = contactLabel;
        this.maskedPhone = maskedPhone;
        this.createdAt = Instant.now();
    }

    public Long getId() { return id; }
    public User getOwner() { return owner; }
    public String getContactLabel() { return contactLabel; }
    public String getMaskedPhone() { return maskedPhone; }
    public Instant getCreatedAt() { return createdAt; }
    public boolean hasOwnerToken(String token) { return ownerPhoneToken.equals(token); }
}
