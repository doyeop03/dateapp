package com.catchapp.server.controller;

import java.io.IOException;
import java.time.Instant;
import java.util.Set;
import java.util.concurrent.ConcurrentHashMap;
import org.springframework.context.annotation.Profile;
import org.springframework.scheduling.annotation.EnableScheduling;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationToken;
import org.springframework.transaction.event.TransactionalEventListener;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.servlet.mvc.method.annotation.SseEmitter;

@RestController
@Profile("mock & !prod")
@EnableScheduling
public class ChatEvents {
    public record Change(long viewer, String signal) {}
    private record Connection(long viewer, Instant expires, SseEmitter stream) {}
    private final Set<Connection> connections = ConcurrentHashMap.newKeySet();

    @GetMapping(value="/api/chat/events", produces="text/event-stream")
    public SseEmitter subscribe(JwtAuthenticationToken auth) {
        var stream = new SseEmitter(900_000L);
        var connection = new Connection(Long.parseLong(auth.getName()),auth.getToken().getExpiresAt(),stream);
        Runnable remove = () -> connections.remove(connection);
        stream.onCompletion(remove);
        stream.onError(e -> remove.run());
        stream.onTimeout(remove);
        connections.add(connection);
        send(connection,"sync");
        return stream;
    }

    // 커밋된 뒤에만 알림을 전송한다. 메시지 본문은 전송하지 않는다.
    @TransactionalEventListener
    public void changed(Change change) {
        for (var c : connections) if (c.viewer()==change.viewer()) send(c,change.signal());
    }

    @Scheduled(fixedDelay=15000)
    public void heartbeat() {
        for (var c : connections) send(c,"ping");
    }

    private void send(Connection c, String signal) {
        try {
            if (c.expires()==null || !Instant.now().isBefore(c.expires())) {
                connections.remove(c);
                c.stream().complete();
                return;
            }
            c.stream().send(SseEmitter.event().data(signal));
        } catch (IOException | IllegalStateException disconnected) {
            connections.remove(c);
        }
    }
}
