package com.catchapp.server.dto;

import java.time.Instant;
import java.util.List;
import com.catchapp.server.entity.Registration;

public record RegistrationPage(List<RegistrationItem> items, String nextCursor) {
    public record RegistrationItem(Long registrationId, String contactLabel, String maskedPhone, Instant createdAt, boolean canCancel) {
        public static RegistrationItem from(Registration registration, java.util.Set<String> matchedTargets) {
            return new RegistrationItem(registration.getId(), registration.getContactLabel(),
                    registration.getMaskedPhone(), registration.getCreatedAt(), registration.canCancel(matchedTargets));
        }
    }
}
