package com.catchapp.server.controller;

import com.catchapp.server.service.MessageService;
import jakarta.validation.Valid;
import jakarta.validation.constraints.*;
import org.springframework.context.annotation.Profile;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.*;

@RestController
@Profile("mock & !prod")
@RequestMapping("/api/rooms")
public class MessageController {
    private final MessageService messages;
    public MessageController(MessageService messages) { this.messages = messages; }

    public record Send(@NotBlank @Size(max=100) String clientMessageId,
                       @NotBlank @Size(max=2000) String content) {}

    @GetMapping
    public java.util.Map<String,Object> rooms(Authentication auth) {
        return java.util.Map.of("items", messages.rooms(Long.parseLong(auth.getName())));
    }

    @GetMapping("/unread")
    public java.util.Map<String,Long> unread(Authentication auth) {
        return messages.unread(Long.parseLong(auth.getName()));
    }

    public record Read(@Positive long throughMessageId) {}

    @PostMapping("/{roomId}/read")
    public java.util.Map<String,Boolean> read(Authentication auth, @PathVariable String roomId,
                                               @Valid @RequestBody Read body) {
        messages.read(roomId,Long.parseLong(auth.getName()),body.throughMessageId());
        return java.util.Map.of("success", true);
    }

    @PostMapping("/{roomId}/messages")
    public MessageService.Item send(Authentication auth, @PathVariable String roomId,
                                     @Valid @RequestBody Send body) {
        return messages.send(roomId,Long.parseLong(auth.getName()),body.clientMessageId(),body.content());
    }

    @GetMapping("/{roomId}/messages")
    public MessageService.Page list(Authentication auth, @PathVariable String roomId,
                                    @RequestParam(required=false) Long cursor,
                                    @RequestParam(defaultValue="50") int limit) {
        return messages.list(roomId,Long.parseLong(auth.getName()),cursor,limit);
    }
}
