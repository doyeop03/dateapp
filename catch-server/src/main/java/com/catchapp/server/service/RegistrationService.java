package com.catchapp.server.service;

import com.catchapp.server.dto.RegisterContacts;
import com.catchapp.server.dto.CancelRegistration.CancellationResult;
import com.catchapp.server.dto.RegistrationPage;
import com.catchapp.server.dto.RegistrationPage.RegistrationItem;
import java.nio.ByteBuffer;
import java.util.Base64;
import org.springframework.data.domain.PageRequest;
import com.catchapp.server.dto.RegisterContacts.*;
import com.catchapp.server.entity.*;
import com.catchapp.server.exception.UserNotFoundException;
import com.catchapp.server.phone.PhoneNumberNormalizer;
import com.catchapp.server.phone.PhoneTokens;
import com.catchapp.server.repository.RegistrationRepository;
import jakarta.persistence.EntityManager;
import jakarta.persistence.LockModeType;
import org.springframework.context.annotation.Profile;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import tools.jackson.databind.ObjectMapper;

@Service
@Profile("mock & !prod")
public class RegistrationService {
    private final RegistrationRepository registrations;
    private final EntityManager em;
    private final PhoneTokens tokens;
    private final ObjectMapper json;
    private final MatchService matches;

    public RegistrationService(RegistrationRepository registrations, EntityManager em,
                               PhoneTokens tokens, ObjectMapper json, MatchService matches) {
        this.matches = matches;
        this.registrations = registrations;
        this.em = em;
        this.tokens = tokens;
        this.json = json;
    }

    public static class RequestConflict extends RuntimeException {}

    public static class CancellationDenied extends RuntimeException {}
    public static class InvalidPage extends RuntimeException {}
    public static class RegistrationNotFound extends RuntimeException {}

    @Transactional(readOnly = true)
    public RegistrationPage list(Long ownerId, int limit, String cursor) {
        if (limit < 1 || limit > 50) throw new InvalidPage();
        long before = cursor == null ? Long.MAX_VALUE : decodeCursor(cursor);
        var rows = registrations.findByOwnerIdAndRevealedMatchIdIsNullAndIdLessThanOrderByIdDesc(
                ownerId, before, PageRequest.of(0, limit + 1));
        var matchedTargets = matches.matchedTargets(ownerId);
        var items = rows.stream().limit(limit).map(r -> RegistrationItem.from(r, matchedTargets)).toList();
        String next = rows.size() > limit ? encodeCursor(items.getLast().registrationId()) : null;
        return new RegistrationPage(items, next);
    }

    private String encodeCursor(long id) {
        return Base64.getUrlEncoder().withoutPadding().encodeToString(ByteBuffer.allocate(8).putLong(id).array());
    }

    private long decodeCursor(String cursor) {
        if (cursor.length() != 11) throw new InvalidPage();
        try {
            byte[] bytes = Base64.getUrlDecoder().decode(cursor);
            if (bytes.length != Long.BYTES) throw new InvalidPage();
            long id = ByteBuffer.wrap(bytes).getLong();
            if (id <= 0 || !cursor.equals(encodeCursor(id))) throw new InvalidPage();
            return id;
        } catch (IllegalArgumentException e) {
            throw new InvalidPage();
        }
    }

    @Transactional
    public CancellationResult cancel(Long ownerId, Long registrationId, String requestId) {
        lockOwner(ownerId);
        String key = tokens.sign("request:" + ownerId + ":" + requestId);
        String fingerprint = tokens.sign("cancel:" + registrationId);
        RegistrationReceipt receipt = em.find(RegistrationReceipt.class, key);
        if (receipt != null) {
            if (!receipt.matches(fingerprint)) throw new RequestConflict();
            return json.readValue(receipt.response(), CancellationResult.class);
        }

        Registration registration = registrations.findByIdAndOwnerId(registrationId, ownerId)
                .orElseThrow(RegistrationNotFound::new);
        if (!registration.canCancel(matches.matchedTargets(ownerId))) {
            throw new CancellationDenied();
        }
        registrations.delete(registration);
        var result = new CancellationResult(true);
        em.persist(new RegistrationReceipt(key, fingerprint, json.writeValueAsString(result)));
        return result;
    }

    private User lockOwner(Long ownerId) {
        User owner = em.find(User.class, ownerId, LockModeType.PESSIMISTIC_WRITE);
        if (owner == null) throw new UserNotFoundException(ownerId);
        return owner;
    }

    @Transactional
    public RegisterContactsResponse register(Long ownerId, RegisterContacts request) {
        // 같은 회원의 동시 요청을 순서대로 처리한다.
        var accounts = matches.lockContacts(ownerId, request.contacts().stream()
                .map(c -> PhoneNumberNormalizer.normalize(c.phone())).distinct().toList());
        User owner = lockOwner(ownerId);

        String key = tokens.sign("request:" + ownerId + ":" + request.requestId());
        String fingerprint = tokens.sign("contacts:" + json.writeValueAsString(request.contacts()));
        RegistrationReceipt receipt = em.find(RegistrationReceipt.class, key);
        if (receipt != null) {
            if (!receipt.matches(fingerprint)) throw new RequestConflict();
            return json.readValue(receipt.response(), RegisterContactsResponse.class);
        }

        String source = tokens.forPhone(PhoneNumberNormalizer.normalize(owner.getPhoneNumber()));
        var results = request.contacts().stream().map(c -> registerOne(owner, source, c)).toList();
        for (User target : accounts) matches.reconcile(owner, target);
        RegisterContactsResponse response = new RegisterContactsResponse(results);
        em.persist(new RegistrationReceipt(key, fingerprint, json.writeValueAsString(response)));
        return response;
    }

    private RegistrationResult registerOne(User owner, String source, ContactRequest contact) {
        String phone = PhoneNumberNormalizer.normalize(contact.phone());
        String id = contact.clientItemId();
        if (!phone.matches("010[0-9]{8}")) return new RegistrationResult(id, RegistrationOutcome.INVALID_PHONE, null);

        String target = tokens.forPhone(phone);
        if (source.equals(target)) return new RegistrationResult(id, RegistrationOutcome.SELF_REGISTRATION, null);
        var previous = registrations.findByOwnerIdAndTargetPhoneToken(owner.getId(), target);
        if (previous.isPresent()) {
            return new RegistrationResult(id, RegistrationOutcome.DUPLICATE, null);
        }

        String masked = "010-****-" + phone.substring(7);
        Registration saved = registrations.save(new Registration(
                owner, source, target, contact.contactLabel().strip(), masked));
        return new RegistrationResult(id, RegistrationOutcome.ACCEPTED, saved.getId());
    }
}
