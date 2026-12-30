package com.catchapp.server.entity;

import jakarta.persistence.*;

@Entity
@Table(name = "registration_receipts")
public class RegistrationReceipt {
    @Id
    @Column(length = 64)
    private String id;

    @Column(nullable = false, length = 64)
    private String fingerprint;

    @Column(nullable = false, columnDefinition = "TEXT")
    private String response;

    protected RegistrationReceipt() {}

    public RegistrationReceipt(String id, String fingerprint, String response) {
        this.id = id;
        this.fingerprint = fingerprint;
        this.response = response;
    }

    public boolean matches(String value) { return fingerprint.equals(value); }
    public String response() { return response; }
}
