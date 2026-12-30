package com.catchapp.server.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Table;
import jakarta.persistence.Id;

@Entity
@Table(name = "users")
public class User {
    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(nullable = false, length = 30)
    private String name;

    @Column(name = "phone_number", nullable = false, unique = true, length = 20)
    private String phoneNumber;

    private String termsVersion;
    private String privacyVersion;
    private java.time.Instant consentedAt;
    private java.time.Instant joinedAt;

    public java.time.Instant getJoinedAt() { return joinedAt; }
    public java.time.Instant getConsentedAt() { return consentedAt; }

    public boolean hasConsent(String version) {
        return consentedAt != null && version.equals(termsVersion) && version.equals(privacyVersion);
    }

    public void acceptTerms(String version) {
        termsVersion = version;
        privacyVersion = version;
        var now = java.time.Instant.now();
        if (consentedAt == null && joinedAt == null) joinedAt = now;
        consentedAt = now;
    }

    protected User() {

    }

    public User(String name, String phoneNumber) {
        this.name = name;
        this.phoneNumber = phoneNumber;
    }

    public Long getId() {
        return id;
    }

    public String getName() {
        return name;
    }

    public String getPhoneNumber() {
        return phoneNumber;
    }

    public void changeName(String name) {
        this.name = name;
    }
}
