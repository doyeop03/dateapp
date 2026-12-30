package com.catchapp.server.dto;

import com.catchapp.server.entity.User;

public record UserResponse(
        Long id,
        String name,
        String phoneNumber, java.time.Instant joinedAt, java.time.Instant consentedAt) {

    public static UserResponse from(User user) {
        return new UserResponse(
                user.getId(),
                user.getName(),
                user.getPhoneNumber(), user.getJoinedAt(), user.getConsentedAt());
    }
}