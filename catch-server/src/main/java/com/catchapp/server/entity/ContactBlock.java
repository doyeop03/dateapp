package com.catchapp.server.entity;

import jakarta.persistence.*;
import java.time.Instant;

@Entity
@Table(name="contact_blocks",uniqueConstraints=@UniqueConstraint(columnNames={"owner_id","target_token"}))
public class ContactBlock {
    @Id @GeneratedValue(strategy=GenerationType.IDENTITY) private Long id;
    @Column(name="owner_id",nullable=false) private long ownerId;
    @Column(name="target_token",nullable=false,length=64) private String targetToken;
    @Column(nullable=false) private String label;
    @Column(nullable=false) private Instant createdAt;

    protected ContactBlock() {}
    public ContactBlock(long ownerId,String targetToken,String label) {
        this.ownerId=ownerId;
        this.targetToken=targetToken;
        this.label=label;
        createdAt=Instant.now();
    }
    public Long id(){return id;}
    public String label(){return label;}
    public Instant createdAt(){return createdAt;}
}
