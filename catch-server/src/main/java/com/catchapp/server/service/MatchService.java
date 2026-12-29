package com.catchapp.server.service;

import com.catchapp.server.entity.*;
import com.catchapp.server.phone.PhoneTokens;
import com.catchapp.server.repository.RegistrationRepository;
import jakarta.persistence.*;
import java.util.List;
import org.springframework.boot.context.event.ApplicationReadyEvent;
import org.springframework.context.event.EventListener;
import org.springframework.context.annotation.Profile;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
@org.springframework.context.annotation.DependsOn("registrationMigration")
@Profile("mock & !prod")
public class MatchService {
    private final EntityManager em;
    private final RegistrationRepository registrations;
    private final PhoneTokens tokens;
    private final NoticeService notices;

    public MatchService(EntityManager em, RegistrationRepository registrations, PhoneTokens tokens, NoticeService notices) {
        this.notices=notices;
        this.em = em;
        this.registrations = registrations;
        this.tokens = tokens;
    }

    // 등록자와 이번 요청의 상대만 같은 순서로 잠근다.
    List<User> lockContacts(long owner, List<String> phones) {
        return em.createQuery("select u from User u where u.id=:owner or u.phoneNumber in :phones order by u.id", User.class)
                .setParameter("owner", owner).setParameter("phones", phones)
                .setLockMode(LockModeType.PESSIMISTIC_WRITE).getResultList();
    }

    @EventListener(ApplicationReadyEvent.class)
    @Transactional
    public void backfill() {
        notices.importMatches();
        var pairs = em.createQuery("""
            select a.owner.id, b.owner.id from Registration a, Registration b
            where a.owner.id < b.owner.id and a.ownerPhoneToken=b.targetPhoneToken
              and b.ownerPhoneToken=a.targetPhoneToken
            """, Object[].class).getResultList();
        for (var pair : pairs) {
            var a = em.find(User.class, pair[0], LockModeType.PESSIMISTIC_WRITE);
            var b = em.find(User.class, pair[1], LockModeType.PESSIMISTIC_WRITE);
            reconcile(a,b);
        }
    }

    void reconcile(User owner, User partner) {
        if (owner.getId().equals(partner.getId()) || !owner.hasConsent("mock-v1")
                || !partner.hasConsent("mock-v1")) return;
        User a = owner.getId() < partner.getId() ? owner : partner;
        User b = a == owner ? partner : owner;
        var existing = em.createQuery("select m from SignalMatch m where m.lowId=:a and m.highId=:b", SignalMatch.class)
                .setParameter("a", a.getId()).setParameter("b", b.getId()).getResultList();
        boolean mutual = active(a,b) && active(b,a);
        if (!existing.isEmpty()) {
            var match = existing.getFirst();
            if (!mutual) match.restrict();
            else openIfReady(match, a.getId(), b.getId());
        } else if (mutual) {
            var match = new SignalMatch(a.getId(), b.getId());
            em.persist(match);
            notices.matched(a.getId(),match);
            notices.matched(b.getId(),match);
        }
    }

    private boolean active(User from, User to) {
        long blocks = em.createQuery("select count(b) from ContactBlock b where b.ownerId=:id and b.targetToken=:target",Long.class)
                .setParameter("id",from.getId()).setParameter("target",tokens.forPhone(to.getPhoneNumber())).getSingleResult();
        if (blocks > 0) return false;
        return registrations.findByOwnerIdAndTargetPhoneToken(from.getId(),tokens.forPhone(to.getPhoneNumber()))
                .filter(r -> r.hasOwnerToken(tokens.forPhone(from.getPhoneNumber()))).isPresent();
    }

    // 공개 여부와 무관하게 최초 매칭 이후에는 등록을 취소할 수 없다.
    java.util.Set<String> matchedTargets(long ownerId) {
        var phones = em.createQuery("""
                select u.phoneNumber from User u, SignalMatch m
                where (m.lowId = :owner and m.highId = u.id)
                   or (m.highId = :owner and m.lowId = u.id)
                """, String.class).setParameter("owner", ownerId).getResultList();
        return phones.stream().map(tokens::forPhone).collect(java.util.stream.Collectors.toSet());
    }

    private java.util.Optional<ChatRoom> roomFor(SignalMatch match) {
        return em.createQuery("select r from ChatRoom r where r.match = :match", ChatRoom.class)
                .setParameter("match", match).getResultList().stream().findFirst();
    }

    // 호출자는 두 계정을 잠근 상태이며 두 등록의 유효성을 검사한 뒤에만 호출한다.
    private void openIfReady(SignalMatch match, long first, long second) {
        if (match.restricted() || roomFor(match).isPresent()) return;
        if (registrations.findByOwnerIdAndRevealedMatchId(first, match.id()).isEmpty()) return;
        if (registrations.findByOwnerIdAndRevealedMatchId(second, match.id()).isEmpty()) return;
        var room = new ChatRoom(match);
        em.persist(room);
        notices.ready(first,room);
        notices.ready(second,room);
    }

    public record Card(String matchId, String state, boolean canChat,
                       String partnerContactLabel, java.time.Instant matchedAt, String roomId) {}

    private Card card(SignalMatch match, long viewer) {
        var revealed = registrations.findByOwnerIdAndRevealedMatchId(viewer, match.id());
        if (match.restricted() || revealed.isEmpty()) {
            return new Card(match.id(), match.state(), false, null, null, null);
        }
        String roomId = roomFor(match).map(ChatRoom::id).orElse(null);
        return new Card(match.id(), "REVEALED", roomId != null,
                revealed.get().getContactLabel(), match.matchedAt(), roomId);
    }

    @Transactional
    public Card reveal(long viewer, String matchId, String requestId) {
        var accounts = em.createQuery("""
                select u from User u, SignalMatch m where m.id=:id
                and (m.lowId=:viewer or m.highId=:viewer)
                and (u.id=m.lowId or u.id=m.highId) order by u.id
                """, User.class).setParameter("id",matchId).setParameter("viewer",viewer)
                .setLockMode(LockModeType.PESSIMISTIC_WRITE).getResultList();
        var match = em.createQuery("""
                select m from SignalMatch m where m.id=:matchId
                and (m.lowId=:viewer or m.highId=:viewer)
                """, SignalMatch.class)
                .setParameter("matchId", matchId).setParameter("viewer", viewer)
                .getResultStream().findFirst().orElseThrow(RegistrationService.RegistrationNotFound::new);
        var owner = eligible(accounts,viewer);
        var partner = eligible(accounts,match.partnerOf(viewer));
        if (match.restricted() || !active(owner,partner) || !active(partner,owner)) {
            throw new RegistrationService.RegistrationNotFound();
        }
        String key = tokens.sign("request:" + viewer + ":" + requestId);
        String fingerprint = tokens.sign("reveal:" + matchId);
        var receipt = em.find(RegistrationReceipt.class,key);
        if (receipt != null) {
            if (!receipt.matches(fingerprint)) throw new RegistrationService.RequestConflict();
            return card(match,viewer);
        }

        var registration = registrations.findByOwnerIdAndTargetPhoneToken(viewer,
                tokens.forPhone(partner.getPhoneNumber())).orElseThrow();
        registration.reveal(matchId);
        openIfReady(match, viewer, partner.getId());
        // 재시도에도 현재 접근 권한을 확인한 뒤 카드 상태를 다시 조회한다.
        em.persist(new RegistrationReceipt(key,fingerprint,"{}"));
        return card(match,viewer);
    }

    private User eligible(List<User> accounts, long id) {
        return accounts.stream().filter(u -> u.getId() == id && u.hasConsent("mock-v1"))
                .findFirst().orElseThrow(RegistrationService.RegistrationNotFound::new);
    }

    @Transactional(readOnly=true)
    public List<Card> cards(long viewer) {
        return em.createQuery("select m from SignalMatch m where m.lowId=:id or m.highId=:id",SignalMatch.class)
                .setParameter("id",viewer).getResultList().stream()
                .map(m -> card(m,viewer)).toList();
    }
}
